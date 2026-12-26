// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick

// The page button's hover, press and focus surface stands on the bar's shared
// baseline; only the current page carries the underline.
ControlBackground {
    id: root
    bottomLeftRadius: 0
    bottomRightRadius: 0
    outlined: false
    Rectangle {
        objectName: "iaTabUnderline"
        visible: root.selected
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.max(2, 2 * Appearance.metrics.borderWidth)
        color: root.foregroundColor
        Accessible.ignored: true
    }
}
