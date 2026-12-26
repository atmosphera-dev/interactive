// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import InterActive.Foundation as IA

T.RadioButton {
    id: control
    property alias backgroundColor: appearance.backgroundColor
    property alias foregroundColor: appearance.foregroundColor
    property alias hoverBackgroundColor: appearance.hoverBackgroundColor
    property alias pressedBackgroundColor: appearance.pressedBackgroundColor
    property alias disabledBackgroundColor: appearance.disabledBackgroundColor
    property alias disabledForegroundColor: appearance.disabledForegroundColor
    property alias inactiveBackgroundColor: appearance.inactiveBackgroundColor
    property alias inactiveForegroundColor: appearance.inactiveForegroundColor
    property alias selectedBackgroundColor: appearance.selectedBackgroundColor
    property alias selectedForegroundColor: appearance.selectedForegroundColor
    property alias borderColor: appearance.borderColor
    property alias disabledBorderColor: appearance.disabledBorderColor
    property alias focusColor: appearance.focusColor
    property alias controlRadius: appearance.controlRadius
    property alias fontFamily: appearance.fontFamily
    property alias fontPixelSize: appearance.fontPixelSize
    property alias fontWeight: appearance.fontWeight
    property alias minimumHeight: appearance.minimumHeight
    readonly property alias appearanceDiagnostics: appearance.diagnostics
    function resetAppearance(): void { appearance.resetOverrides(); }

    // With `controlled`, bind `checked` to the application's value. An activation
    // only requests a new one.
    property bool controlled: false
    signal checkedRequested(bool value)
    Accessible.role: Accessible.RadioButton
    // Qt reports its own checkable input, which is off while controlled.
    Accessible.onCheckableChanged: activation.keepCheckable()
    onPressedChanged: activation.arm()
    onCanceled: activation.armed = false
    onClicked: activation.request()
    // The application decides, so Qt must not toggle the control or its group.
    Binding {
        target: control
        property: "checkable"
        value: false
        when: control.controlled
    }
    QtObject {
        id: activation
        // Released and not yet clicked. Auto-repeat clicks are not activations.
        property bool armed: false
        function arm(): void { armed = control.controlled && !control.pressed; }
        function request(): void {
            if (!armed)
                return;
            armed = false;
            if (!(control.checked && control.autoExclusive))
                control.checkedRequested(!control.checked);
        }
        function keepCheckable(): void {
            if (control.controlled && !control.Accessible.checkable)
                control.Accessible.checkable = true;
        }
    }
    IA.ControlAppearance { id: appearance; source: IA.Appearance; family: "choice" }
    implicitWidth: Math.max(implicitContentWidth + leftPadding + rightPadding, minimumHeight)
    implicitHeight: Math.max(Math.max(implicitContentHeight, implicitIndicatorHeight) + topPadding + bottomPadding, minimumHeight)
    horizontalPadding: appearance.horizontalPadding
    leftPadding: mirrored ? horizontalPadding : 0
    rightPadding: mirrored ? 0 : horizontalPadding
    verticalPadding: appearance.verticalPadding
    spacing: appearance.spacing
    font: appearance.resolvedFont
    hoverEnabled: true
    indicator: choiceRow.indicator
    contentItem: IA.ChoiceRow {
        id: choiceRow
        kind: IA.ChoiceIndicator.Radio
        resolvedAppearance: appearance
        checked: control.checked
        controlEnabled: control.enabled
        down: control.down
        hovered: control.hovered
        active: control.Window.active
        focused: control.visualFocus
        mirrored: control.mirrored
        spacing: control.spacing
        text: control.text
        font: control.font
    }
    background: IA.ControlBackground {
        resolvedAppearance: appearance
        color: colors.choiceGapColor
        outlined: false
    }
}
