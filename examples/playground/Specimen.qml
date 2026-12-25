// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import InterActive.Foundation as IA

Item {
    id: root
    default property alias content: specimens.data
    property string title: ""
    property string description: ""
    property bool divided: true

    Layout.fillWidth: true
    Layout.minimumWidth: 0
    implicitWidth: layout.implicitWidth
    implicitHeight: layout.implicitHeight
    data: ColumnLayout {
        id: layout
        width: root.width
        spacing: IA.Appearance.metrics.spacingL
        IA.Separator {
            Layout.fillWidth: true
            visible: root.divided
        }
        GalleryLabel {
            objectName: "specimenHeading"
            Layout.fillWidth: true
            text: root.title
            fontPixelSize: IA.Appearance.typography.headingSize
            fontWeight: IA.Appearance.typography.emphasisWeight
            wrapMode: Text.Wrap
        }
        GalleryLabel {
            Layout.fillWidth: true
            visible: text.length > 0
            text: root.description
            foregroundColor: IA.Appearance.colors.secondaryText
            wrapMode: Text.Wrap
        }
        ColumnLayout {
            id: specimens
            Layout.fillWidth: true
            spacing: IA.Appearance.metrics.spacingM
        }
    }
}
