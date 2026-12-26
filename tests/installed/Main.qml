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
    width: 640
    height: 720
    color: IA.Appearance.colors.canvas

    property string savedName: ""
    property string publishedName: ""
    property int publications: 0
    property bool alerts: true

    // These settings change only when the application allows it.
    property bool changesAllowed: false
    property bool alwaysOnTop: false
    property bool previews: false
    property string delivery: "daily"
    property string position: "bottom-right"
    property int hideDelay: 2000
    property int requests: 0
    property string lastRequest: ""

    function allows(request: string): bool {
        ++requests;
        lastRequest = request;
        return changesAllowed;
    }
    function requestHideDelay(value: int): void {
        if (allows("hideDelay=" + value))
            hideDelay = value;
    }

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
                showClear: true
                onEditCommitted: value => {
                    ++root.publications;
                    root.publishedName = value;
                }
            }
        }
        IAButton {
            objectName: "saveButton"
            text: "Save"
            tone: IA.Presentation.Primary
            enabled: nameField.text.length > 0
            onClicked: {
                if (nameField.commitEdit(true))
                    root.savedName = root.publishedName;
            }
        }
        IAStatusBanner {
            objectName: "statusBanner"
            Layout.fillWidth: true
            validation: root.savedName.length > 0 ? IA.Presentation.Valid : IA.Presentation.Warning
            message: root.savedName.length > 0 ? "Saved " + root.savedName : "Not saved"
        }
        IASettingsRow {
            objectName: "alertsRow"
            Layout.fillWidth: true
            label: "Alerts"
            modified: !root.alerts
            showReset: true
            defaultText: "Default: on"
            focusTarget: alertsSwitch
            onResetRequested: root.alerts = true

            IASwitch {
                id: alertsSwitch
                objectName: "alertsSwitch"
                Accessible.name: "Alerts"
                checked: root.alerts
                onClicked: root.alerts = checked
            }
        }
        IACheckBox {
            objectName: "allowChanges"
            text: "Allow changes"
            checked: root.changesAllowed
            onClicked: root.changesAllowed = checked
        }
        IASwitch {
            objectName: "onTopSwitch"
            text: "Always on top"
            controlled: true
            checked: root.alwaysOnTop
            onCheckedRequested: value => {
                if (root.allows("alwaysOnTop=" + value))
                    root.alwaysOnTop = value;
            }
        }
        IACheckBox {
            objectName: "previewsCheck"
            text: "Show previews"
            controlled: true
            checked: root.previews
            onCheckedRequested: value => {
                if (root.allows("previews=" + value))
                    root.previews = value;
            }
        }
        RowLayout {
            objectName: "deliveryChoices"
            spacing: IA.Appearance.metrics.spacingM

            IARadioButton {
                objectName: "dailyRadio"
                text: "Daily"
                controlled: true
                checked: root.delivery === "daily"
                onCheckedRequested: {
                    if (root.allows("delivery=daily"))
                        root.delivery = "daily";
                }
            }
            IARadioButton {
                objectName: "weeklyRadio"
                text: "Weekly"
                controlled: true
                checked: root.delivery === "weekly"
                onCheckedRequested: {
                    if (root.allows("delivery=weekly"))
                        root.delivery = "weekly";
                }
            }
        }
        IASettingsRow {
            Layout.fillWidth: true
            label: "Position"
            focusTarget: positionCombo

            IAComboBox {
                id: positionCombo
                objectName: "positionCombo"
                Accessible.name: "Position"
                model: [
                    { label: "Top right", key: "top-right" },
                    { label: "Bottom right", key: "bottom-right" }
                ]
                textRole: "label"
                valueRole: "key"
                keyed: true
                selectedKey: root.position
                onKeyRequested: key => {
                    if (root.allows("position=" + key))
                        root.position = key;
                }
            }
        }
        IAValueSlider {
            objectName: "hideDelayRow"
            Layout.fillWidth: true
            label: "Auto-hide after"
            from: 500
            to: 5000
            stepSize: 100
            live: false
            value: root.hideDelay
            valueText: (previewValue / 1000).toFixed(1) + " s"
            modified: root.hideDelay !== 2000
            showReset: true
            defaultText: "Default: 2.0 s"
            onValueRequested: value => root.requestHideDelay(Math.round(value))
            onResetRequested: root.requestHideDelay(2000)
        }
        Item { Layout.fillHeight: true }
    }
}
