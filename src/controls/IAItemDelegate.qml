// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import InterActive.Foundation as IA

T.ItemDelegate {
    id: control
    property int tone: IA.Presentation.Auto
    // Trailing check of the chosen row. Clear it where the row draws its own.
    property bool selectionMark: highlighted || checked
    // A popup list highlights like a menu: the exact accent follows the pointer
    // or keys while selectionMark stays on the committed value.
    property bool menuHighlight: false
    readonly property real _markExtent: indicator ? indicator.width + spacing : 0
    readonly property real _markLane: selectionMark ? _markExtent : 0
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
    IA.ControlAppearance { id: appearance; source: IA.Appearance; family: control.menuHighlight ? "menuItem" : "delegate"; tone: control.tone }
    // The natural width always includes the check, so selecting a row keeps it.
    implicitWidth: Math.max(implicitContentWidth + leftPadding + rightPadding + _markExtent - _markLane, minimumHeight)
    implicitHeight: Math.max(implicitContentHeight + topPadding + bottomPadding, minimumHeight)
    horizontalPadding: appearance.horizontalPadding
    leftPadding: horizontalPadding + (mirrored ? _markLane : 0)
    rightPadding: horizontalPadding + (mirrored ? 0 : _markLane)
    verticalPadding: appearance.verticalPadding
    spacing: appearance.spacing
    font: appearance.resolvedFont
    hoverEnabled: true
    icon.width: IA.Appearance.metrics.iconSize
    icon.height: IA.Appearance.metrics.iconSize
    icon.color: surface.foregroundColor
    indicator: Loader {
        objectName: "iaSelectionMark"
        x: control.mirrored ? control.horizontalPadding : control.width - width - control.horizontalPadding
        y: (control.height - height) / 2
        width: IA.Appearance.metrics.iconSize
        height: width
        active: control.selectionMark
        sourceComponent: IA.Icon {
            source: IA.Appearance.icons.check
            color: surface.foregroundColor
        }
    }
    contentItem: IA.SelectableLabel {
        text: control.text
        regularFont: control.font
        emphasisWeight: appearance.headingWeight
        emphasized: surface.selected && !control.menuHighlight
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
        horizontalAlignment: control.mirrored ? Text.AlignRight : Text.AlignLeft
    }
    background: IA.ControlBackground {
        id: surface
        resolvedAppearance: appearance
        controlEnabled: control.enabled
        down: control.down
        hovered: control.hovered
        selected: control.highlighted || control.checked
        active: control.Window.active
        focused: control.visualFocus
        outlined: false
    }
}
