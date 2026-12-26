// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import InterActive
import InterActive.Foundation as IA

// A lane that keeps its width while the reset action comes and goes.
Item {
    id: root
    property bool available: false
    property string name: ""
    property string description: ""
    property Item focusTarget: null
    readonly property bool engaged: available && (tool.hovered || tool.visualFocus)
    readonly property bool hovered: laneHover.hovered
    signal requested()

    // Focus that rested on the withdrawn action goes to the editor. Focus that
    // already moved elsewhere stays there, and an inactive window stays inactive.
    function handBackFocus(): void {
        if (!tool.focus)
            return;
        if (!focusTarget)
            tool.focus = false;
        else if (tool.activeFocus)
            focusTarget.forceActiveFocus(tool.focusReason);
        else
            focusTarget.focus = true;
    }

    implicitWidth: tool.implicitWidth
    implicitHeight: tool.implicitHeight
    onAvailableChanged: {
        if (!available)
            handBackFocus();
    }

    HoverHandler { id: laneHover }
    IAToolButton {
        id: tool
        objectName: "iaRowReset"
        anchors.fill: parent
        visible: root.available
        display: T.AbstractButton.IconOnly
        text: root.name
        icon.source: IA.Appearance.icons.reset
        Accessible.name: root.name
        Accessible.description: root.description
        onClicked: root.requested()
    }
}
