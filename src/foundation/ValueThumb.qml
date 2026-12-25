// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick

// A round value handle with an accent-derived edge. Focus thickens that edge
// inward, so neither the handle nor its track endpoints move.
ControlBackground {
    readonly property real edgeWidth: 2 * Appearance.metrics.borderWidth
    objectName: "iaThumb"
    color: colors.thumbColor
    implicitWidth: Appearance.metrics.sliderThumbSize
    implicitHeight: implicitWidth
    radius: width / 2
    border.width: edgeWidth + (focused ? colors.focusedBorderWidth : 0)
}
