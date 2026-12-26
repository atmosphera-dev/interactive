// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import InterActive.Foundation as IA

T.ToolTip {
    id: control
    property bool _popupDirectionReady: false
    Component.onCompleted: control._popupDirectionReady = true
    readonly property IA.PopupDirection _popupDirection: IA.PopupDirection {
        source: control.T.Overlay.overlay
        contentItem: control._popupDirectionReady ? control.contentItem : null
    }
    // Qt keeps an open popup inside the window even after its anchor scrolls away.
    // Frames the window already draws are enough to notice; a closed tip ignores them.
    readonly property Connections _anchorFrames: Connections {
        target: control.visible && control.parent ? control.parent.Window.window : null
        function onAfterAnimating(): void {
            if (control._anchorClipped())
                control.close();
        }
    }
    // True when clipping ancestors and the window leave none of the anchor showing.
    function _anchorClipped(): bool {
        let from = control.parent;
        // An anchor without an area is only a position, so nothing of it can be hidden.
        if (!from || from.width <= 0 || from.height <= 0)
            return false;
        let area = Qt.rect(0, 0, from.width, from.height);
        for (let item = from.parent; item; item = item.parent) {
            // The topmost item spans the window.
            if (!item.clip && item.parent)
                continue;
            const mapped = from.mapToItem(item, area);
            const left = Math.max(mapped.x, 0), top = Math.max(mapped.y, 0);
            const right = Math.min(mapped.x + mapped.width, item.width);
            const bottom = Math.min(mapped.y + mapped.height, item.height);
            if (right <= left || bottom <= top)
                return true;
            area = Qt.rect(left, top, right - left, bottom - top);
            from = item;
        }
        return false;
    }
    property alias backgroundColor: appearance.backgroundColor
    property alias foregroundColor: appearance.foregroundColor
    property alias borderColor: appearance.borderColor
    property alias disabledBorderColor: appearance.disabledBorderColor
    property alias controlRadius: appearance.controlRadius
    property alias fontFamily: appearance.fontFamily
    property alias fontPixelSize: appearance.fontPixelSize
    property alias fontWeight: appearance.fontWeight
    readonly property alias appearanceDiagnostics: appearance.diagnostics
    function resetAppearance(): void { appearance.resetOverrides(); }
    readonly property IA.ControlAppearance _appearance: IA.ControlAppearance { id: appearance; source: IA.Appearance; family: "tooltip" }
    implicitWidth: implicitContentWidth + leftPadding + rightPadding
    implicitHeight: implicitContentHeight + topPadding + bottomPadding
    horizontalPadding: appearance.horizontalPadding
    verticalPadding: appearance.verticalPadding
    margins: IA.Appearance.metrics.spacingS
    y: -implicitHeight - IA.Appearance.metrics.spacingXS
    font: appearance.resolvedFont
    delay: IA.Appearance.motion.tooltipDelay
    timeout: IA.Appearance.motion.tooltipTimeout
    focus: false
    popupType: T.Popup.Item
    closePolicy: T.Popup.CloseOnEscape | T.Popup.CloseOnPressOutsideParent | T.Popup.CloseOnReleaseOutsideParent
    contentItem: Text {
        objectName: "iaLabel"
        text: control.text
        font: control.font
        color: control.foregroundColor
        textFormat: Text.PlainText
        wrapMode: Text.Wrap
    }
    background: IA.PopupBackground {
        resolvedAppearance: appearance
        elevated: control.popupType === T.Popup.Item
        outlined: false
    }
}
