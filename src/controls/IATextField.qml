// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import InterActive.Foundation as IA

T.TextField {
    id: control
    property int validation: IA.Presentation.None
    property url iconSource
    property bool showClear: false
    property string clearText: qsTr("Clear")
    property alias trailingContent: actions.data
    property alias backgroundColor: appearance.backgroundColor
    property alias foregroundColor: appearance.foregroundColor
    property alias disabledBackgroundColor: appearance.disabledBackgroundColor
    property alias disabledForegroundColor: appearance.disabledForegroundColor
    property alias borderColor: appearance.borderColor
    property alias disabledBorderColor: appearance.disabledBorderColor
    property alias focusColor: appearance.focusColor
    property alias controlRadius: appearance.controlRadius
    property alias fontFamily: appearance.fontFamily
    property alias fontPixelSize: appearance.fontPixelSize
    property alias fontWeight: appearance.fontWeight
    property alias minimumHeight: appearance.minimumHeight
    readonly property alias appearanceDiagnostics: appearance.diagnostics
    // One finished user edit. Assigning text is a replacement, not an edit.
    signal editCommitted(string value)

    function resetAppearance(): void { appearance.resetOverrides(); }
    // Publishes a pending edit and returns whether nothing is left unpublished.
    // Every editor takes endGesture; typing has no gesture to end.
    function commitEdit(endGesture: bool): bool {
        // inputMethodComposing can stay true after a Wayland commit, so ask for the text.
        if (edit.pending && preeditText.length === 0 && acceptableInput) {
            // Settle first: a handler may start another edit, which stays pending.
            edit.pending = false;
            editCommitted(text);
        }
        return !edit.pending && preeditText.length === 0;
    }

    readonly property bool _mirrored: LayoutMirroring.enabled
    readonly property real _leadingPadding: appearance.horizontalPadding
        + (icon.active ? icon.implicitWidth + appearance.spacing : 0)
    readonly property real _trailingPadding: trailing.implicitWidth > 0
        ? trailing.implicitWidth : appearance.horizontalPadding

    // Qt emits textEdited before textChanged for user edits, and textChanged alone
    // for text set from code. A mask change is the exception: see edit.record().
    onTextEdited: edit.record()
    onTextChanged: edit.follow()
    // A mask that fits the text emits no textEdited. Any of these can be its first
    // sign, so note it here before a consumer's handler edits the text. The cursor
    // rectangle comes before the position, but not until the field is complete.
    onSelectedTextChanged: edit.noteMask()
    onCanUndoChanged: edit.noteMask()
    onCanRedoChanged: edit.noteMask()
    onCursorRectangleChanged: edit.noteMask()
    onCursorPositionChanged: edit.noteMask()
    onInputMaskChanged: edit.noteMask()
    // Enter emits this before accepted, and focus loss emits it alone. Listening to
    // accepted as well would publish an edit made by the commit handler.
    onEditingFinished: commitEdit(true)

    QtObject {
        id: edit
        property bool pending: false
        property string value: ""
        property string mask: ""
        // Counts text changes, so a draft replaced and put back is still a new one.
        property int revision: 0
        property bool clearing: false
        property string uncleared: ""
        readonly property bool clearable: control.text.length > 0 && control.enabled && !control.readOnly

        // Returns whether the mask is new since the last signal.
        function noteMask(): bool {
            const changed = control.inputMask !== mask;
            mask = control.inputMask;
            return changed;
        }
        function record(): void {
            clearing = false;
            // Qt reports text rewritten by a new or removed mask as an edit, ahead of
            // the signals above.
            if (noteMask()) {
                dropIfReplaced();
                return;
            }
            value = control.text;
            pending = true;
        }
        function dropIfReplaced(): void {
            if (control.text !== value)
                pending = false;
        }
        function follow(): void {
            ++revision;
            // Native clear() reports textChanged only. Announce the edit here, ahead of
            // the consumer's handler, which may already replace or commit the text.
            if (clearing) {
                clearing = false;
                if (control.text !== uncleared)
                    control.textEdited();
            }
            dropIfReplaced();
        }
        function canStillClear(draft: int, focused: bool): bool {
            if (revision !== draft || !clearable)
                return false;
            // An inactive window has no active focus item, but remembers which item
            // gets focus back. Clear works there, for example for a screen reader.
            return focused ? control.activeFocus
                : control.focus && control.Window.activeFocusItem === null;
        }
        function clearByUser(): void {
            if (!clearable)
                return;
            // Every step before clear() can run the application's handlers. They may
            // replace the draft, lock the field or move focus, and Clear then stops.
            const draft = revision;
            if (!control.activeFocus)
                control.forceActiveFocus(Qt.OtherFocusReason);
            const focused = control.activeFocus;
            if (!canStillClear(draft, focused))
                return;
            if (control.preeditText.length > 0) {
                InputComposition.cancel(control);
                if (!canStillClear(draft, focused)) {
                    // Focus lost while the text was still composing could not publish
                    // the draft. A later edit is not this draft and waits its turn.
                    if (focused && !control.activeFocus && revision === draft)
                        control.commitEdit(true);
                    return;
                }
            }
            // Removing a selection is its own undo step. Without one, undo would
            // also take back the typing before it.
            control.selectAll();
            if (!canStillClear(draft, focused))
                return;
            uncleared = control.text;
            clearing = true;
            control.clear();
            // Still set if the text was left alone.
            clearing = false;
        }
    }
    IA.ControlAppearance {
        id: appearance
        source: IA.Appearance
        family: "field"
        validation: control.validation
        readonly property IA.stateColors colors: stateTable.colors(
            IA.ControlState.of(control.enabled, false, false, false, true, false))
    }
    implicitWidth: Math.max(contentWidth, placeholder.implicitWidth, IA.Appearance.metrics.fieldWidth)
                   + leftPadding + rightPadding
    implicitHeight: Math.max(contentHeight + topPadding + bottomPadding, minimumHeight,
                             trailing.implicitHeight)
    leftPadding: _mirrored ? _trailingPadding : _leadingPadding
    rightPadding: _mirrored ? _leadingPadding : _trailingPadding
    topPadding: appearance.verticalPadding
    bottomPadding: appearance.verticalPadding
    font: appearance.resolvedFont
    color: appearance.colors.foregroundColor
    placeholderTextColor: appearance.colors.placeholderTextColor
    selectionColor: appearance.stateTable.selectionColor
    selectedTextColor: appearance.stateTable.selectedTextColor
    verticalAlignment: TextInput.AlignVCenter
    selectByMouse: true
    Text {
        id: placeholder
        objectName: "iaPlaceholder"
        // Paddings are physical, while mirroring would swap anchor margins.
        x: control.leftPadding
        y: control.topPadding
        width: Math.max(0, control.width - control.leftPadding - control.rightPadding)
        height: Math.max(0, control.height - control.topPadding - control.bottomPadding)
        visible: control.length === 0 && control.preeditText.length === 0
        text: control.placeholderText
        font: control.font
        color: control.placeholderTextColor
        textFormat: Text.PlainText
        elide: Text.ElideRight
        horizontalAlignment: control.horizontalAlignment
        verticalAlignment: control.verticalAlignment
    }
    Loader {
        id: icon
        objectName: "iaFieldIcon"
        active: control.iconSource.toString().length > 0
        LayoutMirroring.enabled: control._mirrored
        anchors.left: parent.left
        anchors.leftMargin: appearance.horizontalPadding
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: IA.Icon {
            source: IA.IconSource.resolve(control, control.iconSource)
            color: control.color
        }
    }
    RowLayout {
        id: trailing
        LayoutMirroring.enabled: control._mirrored
        LayoutMirroring.childrenInherit: true
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        spacing: 0
        Loader {
            // Keeps its width while the action comes and goes, so text never shifts.
            objectName: "iaFieldClearLane"
            active: control.showClear
            visible: active
            Layout.fillHeight: true
            sourceComponent: Item {
                implicitWidth: clear.implicitWidth
                IAToolButton {
                    id: clear
                    objectName: "iaFieldClear"
                    anchors.fill: parent
                    // The whole lane is the target; its fill stays inside the outline.
                    topInset: IA.Appearance.metrics.focusWidth
                    bottomInset: IA.Appearance.metrics.focusWidth
                    leftInset: IA.Appearance.metrics.focusWidth
                    rightInset: IA.Appearance.metrics.focusWidth
                    visible: edit.clearable
                    // Taking focus would finish the edit before it is cleared.
                    focusPolicy: Qt.NoFocus
                    display: T.AbstractButton.IconOnly
                    text: control.clearText
                    icon.source: IA.Appearance.icons.close
                    Accessible.name: control.clearText
                    onClicked: edit.clearByUser()
                    HoverHandler { cursorShape: Qt.ArrowCursor }
                }
            }
        }
        RowLayout {
            id: actions
            objectName: "iaFieldActions"
            visible: children.length > 0
            Layout.fillHeight: true
            spacing: 0
            HoverHandler { cursorShape: Qt.ArrowCursor }
        }
    }
    background: IA.ControlBackground {
        resolvedAppearance: appearance
        controlEnabled: control.enabled
        focused: control.activeFocus
    }
}
