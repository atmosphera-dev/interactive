// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// Shared shell for every floating surface: a fine edge and one soft shadow.
// A separate popup window ends at this rectangle, so its owner turns depth off
// there and the platform supplies the separation instead of a clipped shadow.
ControlBackground {
    id: root
    property bool elevated: true
    Loader {
        z: -1
        anchors.fill: parent
        active: root.elevated
        sourceComponent: RectangularShadow {
            objectName: "iaPopupShadow"
            radius: root.radius
            blur: Appearance.metrics.shadowRadius
            offset.y: Appearance.metrics.shadowOffset
            color: Appearance.colors.shadow
            Accessible.ignored: true
        }
    }
}
