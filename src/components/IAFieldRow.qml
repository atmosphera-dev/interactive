// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import InterActive.Foundation as IA

Item {
    id: root
    default property alias editor: body.content
    property alias descriptionContent: body.helpContent
    property alias trailingContent: body.trailing
    property string label: ""
    property string description: ""
    property string message: ""
    property int validation: IA.Presentation.None
    property url iconSource
    property bool modified: false
    property bool showReset: false
    property string defaultText: ""
    property string resetText: label.length > 0 ? qsTr("Reset %1").arg(label) : qsTr("Reset")
    property Item focusTarget: null
    readonly property string accessibleDescription: body.accessibleDescription
    signal resetRequested()

    implicitWidth: body.implicitWidth
    implicitHeight: body.implicitHeight
    data: RowBody {
        id: body
        width: root.width
        field: true
        label: root.label
        description: root.description
        message: root.message
        validation: root.validation
        iconSource: IA.IconSource.resolve(root, root.iconSource)
        modified: root.modified
        showReset: root.showReset
        defaultText: root.defaultText
        resetText: root.resetText
        focusTarget: root.focusTarget
        onResetRequested: root.resetRequested()
    }
}
