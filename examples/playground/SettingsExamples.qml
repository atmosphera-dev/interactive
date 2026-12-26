// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import InterActive
import InterActive.Components
import InterActive.Foundation as IA

// Settings rows with a small owner that can accept or decline each request.
GridLayout {
    id: root
    objectName: "settingsExamples"
    property bool windowPopups: false
    readonly property Item openPopupContent: positionCombo.popup.opened ? positionCombo.popup.contentItem : null

    // The owner: only answer() writes a setting.
    property bool acceptChanges: true
    property bool declineResets: false
    property string refusal: ""

    property string committedEmail: ""
    property string applyStatus: ""
    readonly property string emailDomain: "@example.test"

    component Setting: QtObject {
        required property string name
        required property var defaultValue
        property var value
        readonly property bool modified: value !== defaultValue
    }
    Setting { id: positionSetting; name: "Position"; defaultValue: "top_right"; value: "bottom_right" }
    Setting { id: shownSetting; name: "Enable on-screen display"; defaultValue: true; value: true }
    Setting { id: onTopSetting; name: "Always on top"; defaultValue: true; value: false }
    Setting { id: backgroundOpacitySetting; name: "Background opacity"; defaultValue: 100; value: 68 }
    Setting { id: hideDelaySetting; name: "Auto-hide after"; defaultValue: 2000; value: 2000 }

    function answer(setting: Setting, value: var, accepted: bool, action: string): void {
        refusal = accepted ? "" : setting.name + " was not " + action + ".";
        if (accepted)
            setting.value = value;
    }
    function requestChange(setting: Setting, value: var): void {
        answer(setting, value, acceptChanges, "changed");
    }
    function requestReset(setting: Setting): void {
        answer(setting, setting.defaultValue, !declineResets, "reset");
    }
    function setAcceptChanges(accept: bool): void {
        refusal = "";
        acceptChanges = accept;
    }
    function setDeclineResets(decline: bool): void {
        refusal = "";
        declineResets = decline;
    }
    function percentText(percent: real): string {
        return percent.toLocaleString(Qt.locale(), "f", 0) + "%";
    }
    function secondsText(milliseconds: real): string {
        const tenths = Math.round(milliseconds / 100);
        return (tenths / 10).toLocaleString(Qt.locale(), "f", tenths % 10 === 0 ? 0 : 1) + "s";
    }
    // What is left to type of the domain. The validator admits only its beginning.
    function missingDomain(address: string): string {
        const at = address.indexOf("@");
        return at < 0 ? emailDomain : emailDomain.slice(address.length - at);
    }
    function completeDomain(): void {
        const rest = missingDomain(email.text);
        email.forceActiveFocus(Qt.OtherFocusReason);
        // Moving the cursor starts a new undo step, so undo keeps the typed name.
        email.cursorPosition = 0;
        email.insert(email.length, rest);
        email.cursorPosition = email.length;
    }
    // An unfinished address must not be applied, even if nobody edited it.
    function applyEmail(): void {
        applyStatus = email.commitEdit(true) && email.acceptableInput
            ? "Applied" : "Not applied: finish the address first";
    }

    uniformCellWidths: true
    rowSpacing: IA.Appearance.metrics.spacingXL

    Specimen {
        objectName: "osdExamples"
        Layout.alignment: Qt.AlignTop
        title: "On-Screen Display"
        ColumnLayout {
            Layout.fillWidth: true
            spacing: IA.Appearance.metrics.spacingL
            IASettingsRow {
                id: positionRow
                objectName: "osdPosition"
                Layout.fillWidth: true
                label: positionSetting.name
                description: "Where on-screen displays appear."
                modified: positionSetting.modified
                showReset: true
                defaultText: "Default: Top right"
                focusTarget: positionCombo
                onResetRequested: root.requestReset(positionSetting)
                IAComboBox {
                    id: positionCombo
                    objectName: "osdPositionCombo"
                    Layout.fillWidth: true
                    Accessible.name: positionRow.label
                    Accessible.description: positionRow.accessibleDescription
                    model: [
                        {text: "Top left", key: "top_left"},
                        {text: "Top right", key: "top_right"},
                        {text: "Bottom left", key: "bottom_left"},
                        {text: "Bottom right", key: "bottom_right"}
                    ]
                    textRole: "text"
                    valueRole: "key"
                    keyed: true
                    selectedKey: positionSetting.value
                    placeholderText: "Choose a position"
                    popup.popupType: root.windowPopups ? T.Popup.Window : T.Popup.Item
                    onKeyRequested: key => root.requestChange(positionSetting, key)
                }
            }
            IASettingsRow {
                id: shownRow
                objectName: "osdEnabled"
                Layout.fillWidth: true
                stacked: false
                label: shownSetting.name
                description: "Show volume and brightness changes in real-time."
                modified: shownSetting.modified
                showReset: true
                defaultText: "Default: on"
                focusTarget: shownSwitch
                onResetRequested: root.requestReset(shownSetting)
                IASwitch {
                    id: shownSwitch
                    objectName: "osdEnabledSwitch"
                    Accessible.name: shownRow.label
                    Accessible.description: shownRow.accessibleDescription
                    controlled: true
                    checked: shownSetting.value
                    onCheckedRequested: value => root.requestChange(shownSetting, value)
                }
            }
            IASettingsRow {
                id: onTopRow
                objectName: "osdOnTop"
                Layout.fillWidth: true
                stacked: false
                label: onTopSetting.name
                description: "Display OSD above fullscreen windows and other layers."
                modified: onTopSetting.modified
                showReset: true
                defaultText: "Default: on"
                focusTarget: onTopSwitch
                onResetRequested: root.requestReset(onTopSetting)
                IASwitch {
                    id: onTopSwitch
                    objectName: "osdOnTopSwitch"
                    Accessible.name: onTopRow.label
                    Accessible.description: onTopRow.accessibleDescription
                    controlled: true
                    checked: onTopSetting.value
                    onCheckedRequested: value => root.requestChange(onTopSetting, value)
                }
            }
            IAValueSlider {
                id: opacityRow
                objectName: "osdOpacity"
                Layout.fillWidth: true
                label: backgroundOpacitySetting.name
                description: "Controls the transparency of the OSD background."
                from: 0
                to: 100
                stepSize: 1
                value: backgroundOpacitySetting.value
                valueText: root.percentText(opacityRow.previewValue)
                modified: backgroundOpacitySetting.modified
                showReset: true
                defaultText: "Default: " + root.percentText(backgroundOpacitySetting.defaultValue)
                // Steps can carry a rounding error, which would never equal the default.
                onValueRequested: value => root.requestChange(backgroundOpacitySetting, Math.round(value))
                onResetRequested: root.requestReset(backgroundOpacitySetting)
            }
            IAValueSlider {
                id: hideDelayRow
                objectName: "osdHideDelay"
                Layout.fillWidth: true
                label: hideDelaySetting.name
                description: "Adjust the time before OSD disappears."
                from: 500
                to: 5000
                stepSize: 100
                live: false
                value: hideDelaySetting.value
                valueText: root.secondsText(hideDelayRow.previewValue)
                modified: hideDelaySetting.modified
                showReset: true
                defaultText: "Default: " + root.secondsText(hideDelaySetting.defaultValue)
                onValueRequested: value => root.requestChange(hideDelaySetting, Math.round(value))
                onResetRequested: root.requestReset(hideDelaySetting)
            }
        }
        // Always present, so a refusal does not move the controls below it.
        GalleryLabel {
            objectName: "osdOutcome"
            Layout.fillWidth: true
            text: root.refusal.length > 0 ? root.refusal
                : "Changes: " + (root.acceptChanges ? "accepted" : "declined")
                    + ". Resets: " + (root.declineResets ? "declined" : "accepted") + "."
            fontPixelSize: IA.Appearance.typography.supportingSize
            foregroundColor: root.refusal.length > 0 ? IA.Appearance.colors.warningText
                : IA.Appearance.colors.secondaryText
            wrapMode: Text.Wrap
        }
    }
    Specimen {
        objectName: "emailExamples"
        Layout.alignment: Qt.AlignTop
        title: "Text fields"
        IAFieldRow {
            id: emailRow
            objectName: "settingsEmailRow"
            Layout.fillWidth: true
            label: "Email address"
            description: "Where to send collection updates."
            validation: email.validation
            message: email.acceptableInput ? "" : "Use a name@example.test address."
            focusTarget: email
            IATextField {
                id: email
                objectName: "settingsEmail"
                Layout.fillWidth: true
                Accessible.name: emailRow.label
                Accessible.description: emailRow.accessibleDescription
                text: "maya.chen@"
                iconSource: "icons/mail.svg"
                showClear: true
                clearText: "Clear email address"
                validator: RegularExpressionValidator { regularExpression: /[^@\s]+@example\.test/ }
                validation: acceptableInput ? IA.Presentation.None : IA.Presentation.Invalid
                onTextEdited: root.applyStatus = ""
                onEditCommitted: value => root.committedEmail = value
                trailingContent: IAToolButton {
                    id: domainButton
                    objectName: "settingsEmailDomain"
                    // A click leaves the edit in the field; Tab still gets here.
                    focusPolicy: Qt.TabFocus
                    text: "@"
                    Accessible.name: "Add " + root.emailDomain
                    enabled: email.length > 0 && root.missingDomain(email.text).length > 0
                    onClicked: root.completeDomain()
                    IAToolTip {
                        parent: domainButton
                        visible: domainButton.hovered || domainButton.visualFocus
                        text: "Add " + root.emailDomain
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: IA.Appearance.metrics.spacingS
            IAButton {
                objectName: "settingsEmailApply"
                text: "Apply"
                Accessible.name: "Apply email address"
                onClicked: root.applyEmail()
            }
            GalleryLabel {
                objectName: "settingsEmailStatus"
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                text: root.applyStatus
                fontPixelSize: IA.Appearance.typography.supportingSize
                foregroundColor: IA.Appearance.colors.secondaryText
                wrapMode: Text.Wrap
            }
        }
        GalleryLabel {
            objectName: "settingsEmailCommitted"
            Layout.fillWidth: true
            text: "Last finished edit: " + (root.committedEmail.length > 0 ? root.committedEmail : "none yet")
            fontPixelSize: IA.Appearance.typography.supportingSize
            foregroundColor: IA.Appearance.colors.secondaryText
            wrapMode: Text.Wrap
        }
    }
    Specimen {
        objectName: "choiceExamples"
        Layout.alignment: Qt.AlignTop
        title: "Choice handling"
        description: "Choose how this page answers the On-Screen Display controls. A declined control keeps its value."
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            IARadioButton {
                objectName: "acceptChanges"
                Layout.fillWidth: true
                text: "Accept changes"
                controlled: true
                checked: root.acceptChanges
                onCheckedRequested: root.setAcceptChanges(true)
            }
            IARadioButton {
                objectName: "declineChanges"
                Layout.fillWidth: true
                text: "Decline changes"
                controlled: true
                checked: !root.acceptChanges
                onCheckedRequested: root.setAcceptChanges(false)
            }
        }
        IACheckBox {
            objectName: "declineResets"
            Layout.fillWidth: true
            text: "Decline resets"
            controlled: true
            checked: root.declineResets
            onCheckedRequested: value => root.setDeclineResets(value)
        }
    }
}
