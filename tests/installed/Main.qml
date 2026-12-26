// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import InterActive
import InterActive.Components
import InterActive.Foundation as IA

Window {
    id: root
    visible: true
    width: 420
    height: 320
    color: IA.Appearance.colors.canvas

    property string savedName: ""

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: IA.Appearance.metrics.spacingL
        spacing: IA.Appearance.metrics.spacingM

        IAFieldRow {
            objectName: "nameRow"
            Layout.fillWidth: true
            label: "Display name"
            validation: nameField.text.length === 0 ? IA.Presentation.Invalid : IA.Presentation.None
            message: nameField.text.length === 0 ? "Enter a display name." : ""

            IATextField {
                id: nameField
                objectName: "nameField"
                Layout.fillWidth: true
                Accessible.name: "Display name"
            }
        }
        IAButton {
            objectName: "saveButton"
            text: "Save"
            tone: IA.Presentation.Primary
            enabled: nameField.text.length > 0
            onClicked: root.savedName = nameField.text
        }
        IAStatusBanner {
            objectName: "statusBanner"
            Layout.fillWidth: true
            validation: root.savedName.length > 0 ? IA.Presentation.Valid : IA.Presentation.Warning
            message: root.savedName.length > 0 ? "Saved " + root.savedName : "Not saved"
        }
        Item { Layout.fillHeight: true }
    }
}
