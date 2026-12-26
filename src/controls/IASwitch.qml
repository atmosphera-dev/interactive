// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import InterActive.Foundation as IA

T.Switch {
    id: control
    property int indicatorPosition: IA.Presentation.Leading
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

    // With `controlled`, bind `checked` to the application's value. A tap, key or
    // finished drag only requests a new one.
    property bool controlled: false
    signal checkedRequested(bool value)
    Accessible.role: controlled || checkable ? Accessible.CheckBox : Accessible.Button
    // Qt reports its own checkable input, which is off while controlled.
    Accessible.onCheckableChanged: gesture.keepCheckable()
    onPressXChanged: gesture.track()
    onPressedChanged: gesture.pressChanged()
    onCanceled: gesture.ready = false
    onClicked: gesture.request()
    // The application decides, so Qt must not toggle the control or its group.
    Binding {
        target: control
        property: "checkable"
        value: false
        when: control.controlled
    }
    QtObject {
        id: gesture
        property bool dragging: false
        // Released and not yet clicked, with the value to request.
        property bool ready: false
        property bool value: false
        // A refused drag leaves Qt's position where it was dropped, so the thumb
        // follows it only during a drag.
        readonly property real visualPosition: !control.controlled || dragging ? control.visualPosition
            : control.checked !== control.mirrored ? 1 : 0
        function track(): void {
            dragging = control.controlled && control.pressed && ChoiceDrag.held(control);
        }
        function pressChanged(): void {
            ready = false;
            if (control.controlled && !control.pressed) {
                // Before Qt handles the release, which would install a dragged value.
                const dragged = ChoiceDrag.release(control);
                value = dragged ? control.position > 0.5 : !control.checked;
                ready = true;
            }
            track();
        }
        function request(): void {
            if (!ready)
                return;
            ready = false;
            if (value !== control.checked)
                control.checkedRequested(value);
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
    verticalPadding: appearance.verticalPadding
    spacing: appearance.spacing
    font: appearance.resolvedFont
    hoverEnabled: true
    indicator: choiceRow.indicator
    contentItem: IA.ChoiceRow {
        id: choiceRow
        kind: IA.ChoiceIndicator.Toggle
        resolvedAppearance: appearance
        checked: control.checked
        visualPosition: gesture.visualPosition
        controlEnabled: control.enabled
        down: control.down
        hovered: control.hovered
        active: control.Window.active
        focused: control.visualFocus
        mirrored: control.mirrored
        indicatorPosition: control.indicatorPosition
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
