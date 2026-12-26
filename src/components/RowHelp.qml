// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import InterActive
import InterActive.Foundation as IA

// Supporting text for a row, or the application's own content in its place.
ColumnLayout {
    id: root
    property alias content: slot.data
    property string text: ""
    readonly property bool custom: slot.children.length > 0
    // Item.visible also follows hidden ancestors; the row lays out by content.
    readonly property bool hasContent: custom || text.length > 0

    visible: hasContent
    spacing: 0

    IALabel {
        objectName: "iaRowHelp"
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        visible: !root.custom && text.length > 0
        text: root.text
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignLeft
        fontPixelSize: IA.Appearance.typography.supportingSize
        foregroundColor: IA.Appearance.colors.secondaryText
        wrapMode: Text.Wrap
    }
    ColumnLayout {
        id: slot
        Layout.fillWidth: true
        visible: root.custom
        spacing: IA.Appearance.metrics.spacingXS
    }
}
