// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import InterActive
import InterActive.Components
import InterActive.Foundation as IA
import InterActive.Playground
import InterActive.Tests

// Captures the settings examples in the real main window. Needs IA_CAPTURE_DIR.
Item {
    id: scene
    width: 1200
    height: 820

    // TestProbe gives every window it observes C++ ownership, so QtTest cannot
    // destroy() a temporary one. The Loader owns each case's fresh window instead.
    Loader {
        id: mainLoader
        active: false
        sourceComponent: Main { visible: false }
    }

    TestCase {
        name: "SettingsCapture"
        when: windowShown
        property Main workbench
        property FoundationsPage gallery
        property SettingsExamples examples
        property string manifest: ""
        property int cases: 0
        readonly property var groupNames: ["osdExamples", "emailExamples", "choiceExamples"]
        readonly property var regionNames: ["osdPosition", "osdEnabled", "osdOnTop", "osdOpacity", "osdHideDelay",
            "osdOutcome", "settingsEmailRow", "settingsEmailApply", "settingsEmailCommitted",
            "acceptChanges", "declineChanges", "declineResets"]

        function initTestCase(): void {
            verify(TestProbe.captureDirectory().length > 0, "IA_CAPTURE_DIR must be an existing absolute writable directory");
        }
        function init(): void {
            failOnWarning(/.*(TypeError|ReferenceError|Binding loop|polish loop|Cannot anchor|Unable to assign).*/);
            verify(TestProbe.freshPaletteSamples());
            PlaygroundState.resetFixtures();
        }
        function cleanup(): void {
            try {
                if (workbench) {
                    const combo = findChild(examples, "osdPositionCombo") as IAComboBox;
                    combo.popup.close();
                    tryCompare(combo.popup, "visible", false);
                    leaveTextInput(combo);
                    compare((findChild(examples, "settingsEmail") as IATextField).activeFocus, false);
                    workbench.close();
                    tryCompare(workbench, "visible", false);
                }
            } finally {
                unloadMain();
            }
            verify(PlaygroundState.setAppearance({}));
        }
        function cleanupTestCase(): void {
            verify(TestProbe.writeCaptureManifest(manifest));
            compare(cases, test_settings_data().length);
        }

        // The window takes its size and direction before it is first shown.
        function loadMain(properties: var): void {
            compare(mainLoader.item, null, "the previous window is gone");
            mainLoader.active = true;
            workbench = mainLoader.item as Main;
            verify(workbench !== null);
            for (const name in properties)
                workbench[name] = properties[name];
        }
        // Closing a window while a text input has focus leaves Qt's Wayland input
        // method on its surface, and the next window's text input then warns.
        function leaveTextInput(target: Item): void {
            verify(TestProbe.activateForInput(target));
            target.forceActiveFocus(Qt.OtherFocusReason);
            tryCompare(workbench, "activeFocusItem", target);
            frame();
        }
        function unloadMain(): void {
            mainLoader.active = false;
            tryVerify(() => !workbench, 5000, "the window is destroyed");
        }

        function frame(): void {
            for (let pass = 0; pass < 2; ++pass) {
                waitForPolish(workbench);
                verify(TestProbe.render(gallery));
            }
        }
        function focusEditor(item: Item): void {
            verify(item !== null);
            verify(TestProbe.activateForInput(item));
            item.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(item, "activeFocus", true);
            // The page scrolls to keyboard focus first; captures then set their own position.
            tryVerify(() => {
                const top = item.mapToItem(gallery, 0, 0).y;
                return top >= -0.5 && top + item.height <= gallery.height + 0.5;
            });
            frame();
        }
        // One position per group top, then on through a group taller than the view.
        function scrollPositions(scroller: Flickable): var {
            const margin = IA.Appearance.metrics.spacingL;
            const end = Math.max(0, scroller.contentHeight - scroller.height);
            const positions = [];
            for (const name of groupNames) {
                const group = findChild(examples, name) as Item;
                const top = group.mapToItem(scroller.contentItem, 0, 0).y - margin;
                const last = Math.max(top, top + group.height + 2 * margin - scroller.height);
                for (let y = top; ; y = Math.min(last, y + scroller.height * 0.75)) {
                    const position = Math.round(Math.max(0, Math.min(y, end)));
                    if (!positions.includes(position))
                        positions.push(position);
                    if (y >= last)
                        break;
                }
            }
            return positions;
        }
        function regions(scroller: Flickable): var {
            const result = [];
            for (const name of regionNames) {
                const item = findChild(examples, name) as Item;
                verify(item !== null, name);
                const at = item.mapToItem(workbench.contentItem, 0, 0), top = item.mapToItem(scroller, 0, 0).y;
                result.push({name: name, x: at.x, y: at.y, width: item.width, height: item.height,
                    inView: top >= -0.5 && top + item.height <= scroller.height + 0.5});
            }
            return result;
        }
        function record(name: string, state: string, data: var): var {
            frame();
            const scroller = findChild(gallery, "overviewScroll") as Flickable;
            verify(TestProbe.captureWindow(gallery, name), name);
            const receipt = {file: name, state: state, width: workbench.width, height: workbench.height,
                dpr: TestProbe.effectiveDpr(gallery), direction: data.rtl ? "rtl" : "ltr", scheme: IA.Appearance.scheme,
                accent: String(IA.Appearance.colors.accent), touch: data.touch, scrollY: scroller.contentY,
                regions: regions(scroller)};
            manifest += JSON.stringify(receipt) + "\n";
            return receipt;
        }
        function captureAll(state: string, data: var): void {
            const scroller = findChild(gallery, "overviewScroll") as Flickable;
            const seen = {};
            // Completing the address removes its message, which shortens the page.
            frame();
            const positions = scrollPositions(scroller);
            for (let index = 0; index < positions.length; ++index) {
                gallery.scrollTo(positions[index]);
                const receipt = record("settings-" + data.tag + "-" + state + "-" + (index + 1) + ".png", state, data);
                compare(receipt.scrollY, positions[index]);
                for (const region of receipt.regions)
                    seen[region.name] = seen[region.name] || region.inView;
            }
            for (const name of regionNames)
                verify(seen[name], name + " is whole in one of the " + state + " frames");
        }

        function test_settings_data(): var {
            const rows = [];
            for (const compact of [true, false])
                for (const dark of [false, true])
                    for (const variant of ["ltr", "rtl", "touch"])
                        rows.push({tag: (compact ? "compact-" : "wide-") + (dark ? "dark-" : "light-") + variant,
                            width: compact ? 340 : 1200, height: compact ? 680 : 820, dark: dark,
                            rtl: variant === "rtl", touch: variant === "touch"});
            return rows;
        }
        function test_settings(data: var): void {
            const input = {scheme: data.dark ? "dark" : "light", density: data.touch ? "touch" : "compact"};
            if (data.dark)
                input.tokens = {colors: {accent: "#8644b8"}};
            verify(PlaygroundState.setAppearance(input));
            loadMain({width: data.width, height: data.height, rightToLeft: data.rtl});
            gallery = findChild(workbench, "foundationsPage") as FoundationsPage;
            examples = findChild(gallery, "settingsExamples") as SettingsExamples;
            workbench.show();
            tryVerify(() => TestProbe.exposed(gallery));
            tryCompare(workbench, "width", data.width);
            tryCompare(workbench, "height", data.height);
            tryCompare(gallery, "width", data.width);
            frame();

            // As in the study: Reset focused with its default shown.
            const row = findChild(examples, "osdOpacity") as IAValueSlider;
            const reset = findChild(row, "iaRowReset") as IAToolButton;
            focusEditor(reset);
            tryCompare(findChild(row, "iaRowDefaultTip") as IAToolTip, "opened", true);
            captureAll("changed", data);

            // Then opacity reset, and the address completed with its field focused.
            verify(TestProbe.keyClick(reset, Qt.Key_Space));
            compare((findChild(row, "iaValueReadout") as IALabel).text,
                (100).toLocaleString(Qt.locale(), "f", 0) + "%");
            focusEditor(findChild(examples, "settingsEmailDomain") as Item);
            verify(TestProbe.keyClick(gallery, Qt.Key_Space));
            const field = findChild(examples, "settingsEmail") as IATextField;
            compare(field.text, "maya.chen@example.test");
            compare(field.activeFocus, true);
            captureAll("reset", data);

            const combo = findChild(examples, "osdPositionCombo") as IAComboBox;
            focusEditor(combo);
            verify(TestProbe.keyClick(combo, Qt.Key_Space));
            tryCompare(combo.popup, "opened", true);
            record("settings-" + data.tag + "-popup.png", "popup", data);
            ++cases;
        }
    }
}
