// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import InterActive
import InterActive.Foundation as IA

// The one layout behind IASettingsRow and IAFieldRow. A settings row keeps its
// help under the label; a field keeps help, then validation, under the editor.
GridLayout {
    id: root
    property alias content: editorLane.data
    property alias trailing: trailingLane.data
    property alias helpContent: help.content

    property bool field: false
    property bool stacked: field
    property string label: ""
    property string description: ""
    property string message: ""
    property int validation: IA.Presentation.None
    property url iconSource
    property bool modified: false
    property bool showReset: false
    property string defaultText: ""
    property string resetText: ""
    property Item focusTarget: null
    signal resetRequested()

    readonly property string accessibleDescription: joinText([description, defaultText, message])
    // Item.visible also follows hidden ancestors, so lay out by content instead.
    readonly property bool _hasIcon: iconSource.toString().length > 0
    readonly property bool _hasTitle: _hasIcon || label.length > 0
    readonly property bool _hasHeader: _hasTitle || (!field && help.hasContent)
    // Inline needs the editor's natural width and up to half the row for the label.
    readonly property bool crowded: _hasHeader && lane.implicitWidth + columnSpacing
        + Math.min(header.implicitWidth, width / 2) > width
    // The lane spans the row, so its actions sit at the trailing edge.
    readonly property bool _spanning: stacked || !_hasHeader
    readonly property bool _resetOffered: showReset && modified
    readonly property string _tip: defaultText.length > 0 ? defaultText : reset.engaged ? resetText : ""

    function joinText(parts: list<string>): string {
        return parts.filter(part => part.length > 0).join("\n");
    }
    // Items have no common focusReason type: controls and text inputs each add one.
    function keyboardFocused(item: var): bool {
        return item !== null && item.activeFocus
            && [Qt.TabFocusReason, Qt.BacktabFocusReason, Qt.ShortcutFocusReason].includes(item.focusReason);
    }
    function validationColor(state: int): color {
        const colors = IA.Appearance.colors;
        return state === IA.Presentation.Invalid ? colors.errorText
            : state === IA.Presentation.Warning ? colors.warningText
            : state === IA.Presentation.Valid ? colors.successText
            : colors.secondaryText;
    }

    columns: stacked ? 1 : 2
    columnSpacing: IA.Appearance.metrics.spacingL
    rowSpacing: IA.Appearance.metrics.spacingXS

    ColumnLayout {
        id: header
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        // Take the free width even when the label alone does not need it.
        Layout.maximumWidth: Number.POSITIVE_INFINITY
        visible: root._hasHeader
        spacing: IA.Appearance.metrics.spacingXS

        RowLayout {
            id: title
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            visible: root._hasTitle
            spacing: IA.Appearance.metrics.spacingS

            HoverHandler { id: titleHover }
            IA.Icon {
                objectName: "iaRowIcon"
                visible: root._hasIcon
                Layout.preferredWidth: IA.Appearance.metrics.iconSize
                Layout.preferredHeight: IA.Appearance.metrics.iconSize
                source: root.iconSource
                color: labelText.color
            }
            IALabel {
                id: labelText
                objectName: "iaRowLabel"
                visible: text.length > 0
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                // Whole pixels, so a label with enough room never wraps.
                Layout.preferredWidth: Math.ceil(implicitWidth)
                Layout.maximumWidth: Math.ceil(implicitWidth)
                text: root.label
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignLeft
                wrapMode: Text.Wrap
                fontPixelSize: root.field ? IA.Appearance.typography.labelSize
                    : IA.Appearance.typography.controlSize
                fontWeight: root.field ? IA.Appearance.typography.emphasisWeight
                    : IA.Appearance.typography.controlWeight
            }
            Rectangle {
                objectName: "iaRowMarker"
                // Resettable rows keep its place, so a change never rewraps the label.
                visible: root.label.length > 0 && (root.showReset || root.modified)
                opacity: root.modified ? 1 : 0
                implicitWidth: Math.round(IA.Appearance.metrics.indicatorSize / 3)
                implicitHeight: implicitWidth
                radius: width / 2
                color: IA.Appearance.colors.accentText
            }
        }
        RowHelp {
            id: help
            // One help item per row; its host decides the reading order.
            parent: root.field ? fieldHelp : header
            Layout.fillWidth: true
            text: root.description
        }
    }

    RowLayout {
        id: lane
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        // Long help wraps before it squeezes an inline editor.
        Layout.minimumWidth: root.stacked ? 0 : Math.min(Math.ceil(implicitWidth), root.width)
        visible: editorLane.children.length > 0 || trailingLane.children.length > 0 || root.showReset
        spacing: IA.Appearance.metrics.spacingS

        HoverHandler {
            id: laneHover
            enabled: root.label.length === 0 && !root.showReset
        }
        ColumnLayout {
            id: editorCell
            Layout.fillWidth: true
            Layout.maximumWidth: root._spanning ? Number.POSITIVE_INFINITY : editorLane.Layout.maximumWidth
            spacing: 0
            RowLayout {
                id: editorLane
                spacing: IA.Appearance.metrics.spacingS
            }
        }
        RowLayout {
            id: trailingLane
            visible: children.length > 0
            spacing: IA.Appearance.metrics.spacingS
        }
        RowReset {
            id: reset
            objectName: "iaRowResetLane"
            visible: root.showReset
            available: root._resetOffered
            name: root.resetText
            description: root.defaultText
            focusTarget: root.focusTarget
            onRequested: root.resetRequested()

            IAToolTip {
                id: tip
                objectName: "iaRowDefaultTip"
                // The label explains the default while there is no action to point at.
                parent: reset.engaged || root.label.length === 0 ? (root.showReset ? reset : lane) : labelText
                // Above a stacked settings lane is the row's own help, so open below
                // it there, level with the trailing edge.
                readonly property bool below: root.stacked && !root.field && parent === reset
                x: !parent ? 0 : !below ? Math.round((parent.width - width) / 2)
                    : reset.LayoutMirroring.enabled ? 0 : Math.round(parent.width - width)
                Binding on y {
                    when: tip.below
                    value: reset.height + IA.Appearance.metrics.spacingXS
                }
                text: root._tip
                visible: text.length > 0 && (reset.engaged || reset.hovered || titleHover.hovered || laneHover.hovered
                    || (!root._resetOffered && root.keyboardFocused(root.focusTarget)))
            }
        }
    }

    ColumnLayout {
        id: fieldHelp
        Layout.fillWidth: true
        visible: root.field && help.hasContent
        spacing: 0
    }
    IALabel {
        objectName: "iaRowMessage"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        visible: text.length > 0
        text: root.message
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignLeft
        fontPixelSize: IA.Appearance.typography.supportingSize
        foregroundColor: root.validationColor(root.validation)
        wrapMode: Text.Wrap
    }
}
