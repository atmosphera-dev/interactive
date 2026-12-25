// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import QtTest
import InterActive
import InterActive.Foundation as IA
import InterActive.Tests

Rectangle {
    id: scene
    width: 360
    height: 220
    color: IA.Appearance.colors.content
    Component {
        id: tabs
        IATabBar {
            property bool rtl: false
            LayoutMirroring.enabled: rtl
            LayoutMirroring.childrenInherit: true
            width: 320
            IATabButton { text: "Current" }
            IATabButton { text: "Other" }
        }
    }
    Component {
        id: segments
        IASegmentedControl {
            property bool rtl: false
            LayoutMirroring.enabled: rtl
            LayoutMirroring.childrenInherit: true
            width: 320
            IASegmentedButton { text: "Current" }
            IASegmentedButton { text: "Other" }
        }
    }
    TestCase {
        name: "SegmentMarker"
        when: windowShown
        function init(): void {
            failOnWarning(/.*(TypeError|ReferenceError|Binding loop|polish loop|Cannot anchor).*/);
        }
        function cleanup(): void {
            TestProbe.release(scene, 350, 210);
            TestProbe.move(scene, 350, 210);
            IA.Appearance.input = {};
        }
        function modes(): var {
            const rows = [];
            for (const kind of ["tabs", "segments"])
                for (const scheme of ["light", "dark"])
                    for (const contrast of ["normal", "high"])
                        for (const rtl of [false, true])
                            rows.push({tag: kind+"-"+scheme+"-"+contrast+"-"+rtl,
                                kind: kind, scheme: scheme, contrast: contrast, rtl: rtl});
            return rows;
        }
        // The current page has an underline on the shared baseline; the chosen
        // segment has a raised face and an edge. Neither borrows the other's mark.
        function marker(button, marked: bool): void {
            const bg = button.background as IA.ControlBackground;
            verify(bg !== null);
            verify(TestProbe.render(button));
            if (button instanceof IATabButton) {
                const line = findChild(bg, "iaTabUnderline") as Rectangle;
                verify(line !== null);
                compare(line.visible, marked);
                if (marked) {
                    compare(line.width, bg.width);
                    fuzzyCompare(line.y + line.height, bg.height, 0.001);
                    compare(TestProbe.renderedPixel(line, line.width / 2, line.height / 2).toString(),
                        Qt.color(line.color.toString()).toString(), "The underline reaches the rendered page");
                }
                compare(bg.border.width, button.visualFocus ? IA.Appearance.metrics.focusWidth : 0);
                return;
            }
            compare(findChild(bg, "iaTabUnderline"), null);
            const edge = IA.Appearance.scheme === "dark" ? IA.Appearance.colors.accentText : IA.Appearance.colors.outline;
            if (button.visualFocus) {
                compare(bg.border.width, IA.Appearance.metrics.focusWidth);
            } else {
                compare(bg.border.width, marked ? IA.Appearance.metrics.borderWidth : 0,
                    "Hover alone never receives the selected edge");
                if (marked)
                    compare(bg.border.color, edge);
            }
            const lift = findChild(bg, "iaLift") as Rectangle;
            compare(lift !== null, marked, "Only the selected face is lifted");
            if (marked) {
                compare(lift.visible, button.enabled && !button.down);
                const top = bg.mapToItem(button, 0, 0).y;
                const bottom = lift.mapToItem(button, 0, lift.height).y;
                verify(top >= 0 && bottom <= button.height, "Depth stays inside the segment slot");
            }
            if (marked && !button.hovered && !button.down)
                compare(bg.color, IA.Appearance.scheme === "dark" ? IA.Appearance.colors.controlHover : IA.Appearance.colors.content);
        }
        function test_currentMarker_data(): var { return modes(); }
        function test_currentMarker(data): void {
            IA.Appearance.input = {scheme: data.scheme, contrast: data.contrast, reducedMotion: true};
            const group = createTemporaryObject(data.kind === "tabs" ? tabs : segments,
                scene, {x: 12, y: 12, rtl: data.rtl});
            verify(group !== null);
            verify(TestProbe.render(group));
            verify(TestProbe.activateForInput(group));
            const first = group.itemAt(0), other = group.itemAt(1), bg = first.background;
            TestProbe.move(scene, 350, 210);
            marker(first, true); marker(other, false);
            const originalSize = Qt.size(bg.width, bg.height);
            const natural = [group.implicitWidth, first.implicitWidth, other.implicitWidth, first.width, other.width, other.x];
            const labels = [findChild(first, "iaLabel"), findChild(other, "iaLabel")];
            compare(labels[0].font.weight, IA.Appearance.typography.emphasisWeight);
            compare(labels[1].font.weight, IA.Appearance.typography.controlWeight);
            verify(TestProbe.move(other, other.width / 2, other.height / 2));
            tryCompare(other, "hovered", true);
            marker(first, true); marker(other, false);
            compare(other.background.color, other.hoverBackgroundColor);
            other.forceActiveFocus(Qt.TabFocusReason);
            compare(other.visualFocus, true);
            marker(first, true); marker(other, false);
            first.forceActiveFocus(Qt.TabFocusReason);
            compare(first.visualFocus, true);
            marker(first, true);
            compare(Qt.size(bg.width, bg.height), originalSize);
            verify(TestProbe.press(first, first.width/2, first.height/2));
            compare(first.down, true); marker(first, true);
            verify(TestProbe.release(first, first.width/2, first.height/2));
            verify(TestProbe.click(other, other.width/2, other.height/2));
            compare(group.currentIndex, 1); marker(first, false); marker(other, true);
            compare(labels[0].font.weight, IA.Appearance.typography.controlWeight);
            compare(labels[1].font.weight, IA.Appearance.typography.emphasisWeight);
            compare([group.implicitWidth, first.implicitWidth, other.implicitWidth, first.width, other.width, other.x],
                natural, "Selection weight never resizes or moves a member");
            for (const label of labels)
                verify(!label.truncated);
            other.fontWeight = 450;
            compare(labels[1].font.weight, 450, "An explicit weight owns the selected label too");
            other.resetAppearance();
            compare(labels[1].font.weight, IA.Appearance.typography.emphasisWeight);
            other.forceActiveFocus(Qt.TabFocusReason);
            verify(TestProbe.keyClick(group, data.rtl ? Qt.Key_Right : Qt.Key_Left));
            compare(group.currentIndex, 0); marker(first, true); marker(other, false);
            const identity = first.background;
            IA.Appearance.input = {scheme: data.scheme, contrast: data.contrast === "high" ? "normal" : "high",
                density: "touch", reducedMotion: true, tokens: {colors: {accent: "#b351ba"}}};
            group.rtl = !data.rtl;
            group.width = 336;
            first.controlRadius = 9;
            marker(first, true); marker(other, false);
            compare(first.background, identity); compare(group.currentIndex, 0);
            compare(first.activeFocus, true);
            compare(bg.radius, 9);
        }
        function test_edgeOverrideAndReset(): void {
            const group = createTemporaryObject(segments, scene, {x: 12, y: 12});
            const first = group.itemAt(0);
            verify(TestProbe.render(group));
            TestProbe.move(scene, 350, 210);
            first.borderColor = "#c04020";
            compare(first.background.border.color, "#c04020");
            first.resetAppearance();
            marker(first, true);
        }
    }
}
