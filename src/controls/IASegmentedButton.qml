// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import InterActive.Foundation as IA

T.AbstractButton {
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
    IA.ControlAppearance { id: appearance; source: IA.Appearance; family: "segment" }
    checkable: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: control.text
    implicitWidth: Math.max(implicitContentWidth + leftPadding + rightPadding, minimumHeight)
    implicitHeight: Math.max(implicitContentHeight + topPadding + bottomPadding, minimumHeight)
    horizontalPadding: appearance.horizontalPadding
    verticalPadding: appearance.verticalPadding
    spacing: appearance.spacing
    font: appearance.resolvedFont
    hoverEnabled: true
    // Room for the selected face's lift inside its own slot, never past its clip.
    topInset: IA.Appearance.metrics.hairlineWidth
    bottomInset: IA.Appearance.metrics.hairlineWidth
    icon.width: IA.Appearance.metrics.iconSize
    icon.height: IA.Appearance.metrics.iconSize
    icon.color: surface.foregroundColor
    contentItem: IA.SelectableLabel {
        text: control.text
        regularFont: control.font
        emphasisWeight: appearance.headingWeight
        emphasized: control.checked
        color: surface.foregroundColor
        iconName: control.icon.name
        iconSource: IA.IconSource.resolve(control, control.icon.source)
        iconWidth: control.icon.width
        iconHeight: control.icon.height
        iconColor: control.icon.color
        iconCache: control.icon.cache
        display: control.display
        spacing: control.spacing
        mirrored: control.mirrored
    }
    background: IA.ControlBackground {
        id: surface
        lifted: control.checked
        resolvedAppearance: appearance
        controlEnabled: control.enabled
        down: control.down
        hovered: control.hovered
        selected: control.checked
        active: control.Window.active
        focused: control.visualFocus
        outlined: false
    }
}
