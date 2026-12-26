// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import QtTest
import InterActive
import InterActive.Components
import InterActive.Foundation as IA
import InterActive.Playground
import InterActive.Tests

// Drives the playground's settings examples in its real main window.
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
    SignalSpy { id: committedSpy; signalName: "editCommitted" }

    TestCase {
        name: "SettingsExamples"
        when: windowShown
        property Main workbench
        property FoundationsPage gallery
        property SettingsExamples examples

        function init(): void {
            failOnWarning(/.*(TypeError|ReferenceError|Binding loop|polish loop|Cannot anchor|Unable to assign).*/);
            verify(TestProbe.freshPaletteSamples());
            PlaygroundState.resetFixtures();
            verify(PlaygroundState.setAppearance({}));
        }
        function cleanup(): void {
            committedSpy.target = null;
            try {
                if (workbench) {
                    // Drop a press that a failed case left behind.
                    TestProbe.release(gallery, 1, 1);
                    control("osdPositionCombo").popup.close();
                    tryCompare(control("osdPositionCombo").popup, "visible", false);
                    leaveTextInput(control("osdPositionCombo"));
                    compare(control("settingsEmail").activeFocus, false);
                    workbench.close();
                    tryCompare(workbench, "visible", false);
                }
            } finally {
                unloadMain();
            }
            verify(PlaygroundState.setAppearance({}));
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

        function openMain(properties: var): void {
            const initial = Object.assign({width: 1200, height: 820}, properties);
            loadMain(initial);
            gallery = findChild(workbench, "foundationsPage") as FoundationsPage;
            examples = findChild(gallery, "settingsExamples") as SettingsExamples;
            verify(gallery !== null && examples !== null);
            workbench.show();
            tryVerify(() => TestProbe.exposed(gallery));
            verify(TestProbe.activateForInput(gallery));
            tryCompare(gallery, "width", initial.width);
            frame();
        }
        function frame(): void {
            for (let pass = 0; pass < 2; ++pass) {
                waitForPolish(workbench);
                verify(TestProbe.render(gallery));
            }
        }
        function control(name: string): var {
            const item = findChild(examples, name);
            verify(item !== null, name);
            return item;
        }
        function part(rowName: string, name: string): var {
            const item = findChild(control(rowName), name);
            verify(item !== null, rowName + "/" + name);
            return item;
        }
        function inView(item: Item): bool {
            const top = item.mapToItem(gallery, 0, 0).y;
            return top >= -0.5 && top + item.height <= gallery.height + 0.5;
        }
        function reveal(item: Item): void {
            // An earlier step may have changed the layout.
            frame();
            gallery.reveal(item);
            frame();
            verify(inView(item), "scrolled into view: " + item.objectName);
        }
        function click(item: Item): void {
            reveal(item);
            verify(TestProbe.click(item, item.width / 2, item.height / 2));
        }
        function focusEditor(item: Item): void {
            verify(TestProbe.activateForInput(item));
            item.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(item, "activeFocus", true);
            tryVerify(() => inView(item));
        }
        function key(code: int): void {
            verify(TestProbe.keyClick(gallery, code));
        }
        function selectAll(): void {
            verify(TestProbe.keyClick(gallery, Qt.Key_A, Qt.ControlModifier));
        }
        function undo(): void {
            verify(TestProbe.keyClick(gallery, Qt.Key_Z, Qt.ControlModifier));
        }
        function redo(): void {
            verify(TestProbe.keyClick(gallery, Qt.Key_Z, Qt.ControlModifier | Qt.ShiftModifier));
        }
        // Digits and separator follow the locale; the caller states the decimals.
        function localized(number: real, decimals: int, unit: string): string {
            return number.toLocaleString(Qt.locale(), "f", decimals) + unit;
        }
        // What the user sees, read from the drawn parts.
        function displayed(): var {
            return {
                position: part("osdPositionCombo", "iaComboLabel").text,
                enabled: control("osdEnabledSwitch").checked,
                onTop: control("osdOnTopSwitch").checked,
                opacity: part("osdOpacity", "iaValueReadout").text,
                hideAfter: part("osdHideDelay", "iaValueReadout").text
            };
        }
        readonly property var initial: ({position: "Bottom right", enabled: true, onTop: false,
            opacity: localized(68, 0, "%"), hideAfter: localized(2, 0, "s")})
        function shows(changes: var, message: string): void {
            const expected = Object.assign({}, initial, changes);
            const actual = displayed();
            for (const name in expected)
                compare(actual[name], expected[name], message + ": " + name);
        }
        function marked(rowName: string, changed: bool): void {
            compare(part(rowName, "iaRowMarker").opacity, changed ? 1 : 0, rowName + " marker");
            compare(part(rowName, "iaRowReset").visible, changed, rowName + " reset");
        }
        function outcome(text: string): void {
            const label = control("osdOutcome") as IALabel;
            compare(label.text, text);
            verify(label.visible && !label.truncated);
        }
        function openPosition(): ListView {
            const combo = control("osdPositionCombo") as IAComboBox;
            focusEditor(combo);
            // A Wayland popup window needs a real key press.
            if (TestProbe.isWayland()) {
                verify(TestProbe.nativeKeyHostReady(combo));
                verify(TestProbe.nativeKeyClick(combo, Qt.Key_Space));
            } else {
                key(Qt.Key_Space);
            }
            tryCompare(combo.popup, "opened", true);
            const list = combo.popup.contentItem as ListView;
            tryVerify(() => TestProbe.exposed(list));
            verify(TestProbe.render(list));
            return list;
        }
        function choosePosition(index: int): void {
            const list = openPosition();
            tryVerify(() => list.itemAtIndex(index) !== null);
            const row = list.itemAtIndex(index);
            verify(TestProbe.click(row, row.width / 2, row.height / 2));
            tryCompare(control("osdPositionCombo").popup, "visible", false);
        }
        // Where the center of the handle belongs for a value.
        function xAt(slider: IASlider, value: real): real {
            const thumb = slider.handle.width;
            const position = (value - slider.from) / (slider.to - slider.from);
            return slider.leftPadding + thumb / 2
                + (slider.mirrored ? 1 - position : position) * (slider.availableWidth - thumb);
        }
        function sliderOf(rowName: string): IASlider {
            const slider = (control(rowName) as IAValueSlider).focusTarget as IASlider;
            verify(slider !== null);
            return slider;
        }

        function test_startsAsDesigned(): void {
            openMain({});
            shows({}, "first view");
            for (const row of ["osdPosition", "osdOnTop", "osdOpacity"])
                marked(row, true);
            for (const row of ["osdEnabled", "osdHideDelay"])
                marked(row, false);
            const email = control("settingsEmail") as IATextField;
            compare(email.text, "maya.chen@");
            compare(part("settingsEmailRow", "iaRowMessage").text, "Use a name@example.test address.");
            verify(part("settingsEmailRow", "iaRowHelp").visible, "help stays with the error");
            tryCompare((findChild(email, "iaFieldIcon") as Loader).item, "available", true);
            compare(gallery.openPopupContents.length, 0);
            compare(TestProbe.accessibleState(control("osdOnTopSwitch")).description,
                "Display OSD above fullscreen windows and other layers.\nDefault: on");
        }

        function test_changesAreRefusedThenAccepted_data(): var {
            return [{tag: "item", windowPopups: false}, {tag: "window", windowPopups: true}];
        }
        function test_changesAreRefusedThenAccepted(data: var): void {
            openMain({windowPopups: data.windowPopups});
            const accept = control("acceptChanges") as IARadioButton;
            const decline = control("declineChanges") as IARadioButton;
            click(decline);
            verify(decline.checked && !accept.checked, "the mode controls still work");
            outcome("Changes: declined. Resets: accepted.");

            choosePosition(0);
            shows({}, "position refused");
            outcome("Position was not changed.");
            click(control("osdEnabledSwitch"));
            shows({}, "switch refused");
            outcome("Enable on-screen display was not changed.");
            focusEditor(sliderOf("osdOpacity"));
            key(Qt.Key_Right);
            shows({}, "opacity refused");
            outcome("Background opacity was not changed.");
            focusEditor(sliderOf("osdHideDelay"));
            key(Qt.Key_Right);
            shows({}, "delay refused");
            marked("osdHideDelay", false);

            click(accept);
            verify(accept.checked && !decline.checked);
            outcome("Changes: accepted. Resets: accepted.");
            choosePosition(1);
            shows({position: "Top right"}, "position accepted");
            marked("osdPosition", false);
            click(control("osdEnabledSwitch"));
            shows({position: "Top right", enabled: false}, "switch accepted");
            marked("osdEnabled", true);
            focusEditor(sliderOf("osdOpacity"));
            key(Qt.Key_Right);
            shows({position: "Top right", enabled: false, opacity: localized(69, 0, "%")}, "opacity accepted");
        }

        function test_popupIsObservedAndDismissed_data(): var {
            return test_changesAreRefusedThenAccepted_data();
        }
        function test_popupIsObservedAndDismissed(data: var): void {
            openMain({windowPopups: data.windowPopups});
            const combo = control("osdPositionCombo") as IAComboBox;
            const list = openPosition();
            compare(workbench.openPopupContents.length, 1);
            compare(workbench.openPopupContents[0], list);
            compare(TestProbe.hostWindow(list) !== TestProbe.hostWindow(combo), data.windowPopups);
            const top = list.mapToGlobal(0, 0), anchor = combo.mapToGlobal(0, combo.height);
            verify(data.windowPopups || top.y >= anchor.y || top.y + list.height <= combo.mapToGlobal(0, 0).y,
                "the popup does not cover its combo");
            verify(TestProbe.keyClick(combo, Qt.Key_Up));
            verify(TestProbe.keyClick(combo, Qt.Key_Escape));
            tryCompare(combo.popup, "visible", false);
            compare(workbench.openPopupContents.length, 0);
            shows({}, "dismissed");
            outcome("Changes: accepted. Resets: accepted.");
            tryCompare(combo, "activeFocus", true);
        }

        function test_resetOneSetting(): void {
            openMain({});
            const refuse = control("declineResets") as IACheckBox;
            const reset = part("osdOpacity", "iaRowReset") as IAToolButton;
            click(refuse);
            compare(refuse.checked, true);
            click(reset);
            shows({}, "reset refused");
            marked("osdOpacity", true);
            outcome("Background opacity was not reset.");
            click(control("osdEnabledSwitch"));
            shows({enabled: false}, "changes are still accepted");
            click(refuse);
            compare(refuse.checked, false);

            const slider = sliderOf("osdOpacity");
            focusEditor(slider);
            key(Qt.Key_Tab);
            tryCompare(reset, "activeFocus", true);
            const tip = part("osdOpacity", "iaRowDefaultTip") as IAToolTip;
            tryCompare(tip, "opened", true);
            compare(tip.text, "Default: " + localized(100, 0, "%"));
            const track = slider.width;
            key(Qt.Key_Space);
            shows({enabled: false, opacity: localized(100, 0, "%")}, "only the opacity is reset");
            marked("osdOpacity", false);
            compare(slider.activeFocus, true, "focus returns to the slider");
            frame();
            fuzzyCompare(slider.width, track, 0.5, "the slider keeps its size");
            for (const row of ["osdPosition", "osdEnabled", "osdOnTop"])
                marked(row, true);
        }

        function test_liveAndDeferredDrags(): void {
            openMain({});
            const opacity = sliderOf("osdOpacity"), delay = sliderOf("osdHideDelay");
            reveal(opacity);
            verify(TestProbe.press(opacity, xAt(opacity, 68), opacity.height / 2));
            verify(TestProbe.move(opacity, xAt(opacity, 85), opacity.height / 2));
            verify(TestProbe.move(opacity, xAt(opacity, 100), opacity.height / 2));
            compare(opacity.pressed, true);
            shows({opacity: localized(100, 0, "%")}, "live drag");
            marked("osdOpacity", false);
            verify(TestProbe.release(opacity, xAt(opacity, 100), opacity.height / 2));
            shows({opacity: localized(100, 0, "%")}, "live release");

            reveal(delay);
            verify(TestProbe.press(delay, xAt(delay, 2000), delay.height / 2));
            verify(TestProbe.move(delay, xAt(delay, 3500), delay.height / 2));
            shows({opacity: localized(100, 0, "%"), hideAfter: localized(3.5, 1, "s")}, "deferred preview");
            marked("osdHideDelay", false);
            compare(delay.commitEdit(false), false, "the drag is not published yet");
            verify(TestProbe.release(delay, xAt(delay, 3500), delay.height / 2));
            shows({opacity: localized(100, 0, "%"), hideAfter: localized(3.5, 1, "s")}, "deferred release");
            marked("osdHideDelay", true);

            verify(TestProbe.press(delay, xAt(delay, 3500), delay.height / 2));
            verify(TestProbe.move(delay, xAt(delay, 2000), delay.height / 2));
            marked("osdHideDelay", true);
            compare(delay.commitEdit(true), true, "an explicit finish publishes the position");
            marked("osdHideDelay", false);
            verify(TestProbe.move(delay, xAt(delay, 4000), delay.height / 2));
            verify(TestProbe.release(delay, xAt(delay, 4000), delay.height / 2));
            shows({opacity: localized(100, 0, "%")}, "the rest of that press does nothing");
        }

        function test_emailEditing(): void {
            openMain({});
            const field = control("settingsEmail") as IATextField;
            const domain = control("settingsEmailDomain") as IAToolButton;
            const apply = control("settingsEmailApply") as IAButton;
            const status = control("settingsEmailStatus") as IALabel;
            const committed = control("settingsEmailCommitted") as IALabel;
            const message = part("settingsEmailRow", "iaRowMessage") as IALabel;
            const help = part("settingsEmailRow", "iaRowHelp") as IALabel;
            const address = "maya.chen@example.test";
            committedSpy.target = field;
            committedSpy.clear();

            click(apply);
            compare(status.text, "Not applied: finish the address first", "an untouched invalid address");
            click(domain);
            compare(field.text, address);
            compare(field.activeFocus, true, "the action returns to the editor");
            compare(field.cursorPosition, address.length);
            compare(domain.enabled, false);
            compare(status.text, "", "the old answer goes away");
            compare(message.visible, false);
            compare(help.visible, true);
            compare(committed.text, "Last finished edit: none yet");
            undo();
            compare(field.text, "maya.chen@", "the action is one undo step");
            redo();
            compare(field.text, address);

            click(apply);
            compare(status.text, "Applied");
            compare(committed.text, "Last finished edit: " + address);
            compare(committedSpy.count, 1, "blur and Apply publish one edit");

            click(findChild(field, "iaFieldClear") as Item);
            compare(field.text, "");
            compare(field.activeFocus, true);
            compare(message.visible, true);
            click(apply);
            compare(status.text, "Not applied: finish the address first");
            compare(committed.text, "Last finished edit: " + address);
            compare(committedSpy.count, 1);
            focusEditor(field);
            undo();
            compare(field.text, address, "undo restores the cleared address");

            selectAll();
            verify(TestProbe.typeAscii(field, "nobody"));
            compare(field.text, "nobody");
            key(Qt.Key_Return);
            compare(committedSpy.count, 1, "an unfinished address is not published");
            click(domain);
            undo();
            compare(field.text, "nobody", "undo keeps the typed name");
            redo();
            key(Qt.Key_Return);
            compare(committedSpy.count, 2);
            compare(committed.text, "Last finished edit: nobody@example.test");

            field.text = "ada@example.test";
            key(Qt.Key_Return);
            compare(committedSpy.count, 2, "text set by the application is not an edit");
            compare(committed.text, "Last finished edit: nobody@example.test");
        }

        function test_reflowAndAppearanceKeepEditing(): void {
            openMain({});
            const field = control("settingsEmail") as IATextField;
            const names = ["osdPositionCombo", "osdEnabledSwitch", "osdOnTopSwitch", "settingsEmail",
                "acceptChanges", "declineResets"];
            const controls = names.map(name => control(name));
            const sliders = [sliderOf("osdOpacity"), sliderOf("osdHideDelay")];
            click(control("osdEnabledSwitch"));
            focusEditor(field);
            selectAll();
            verify(TestProbe.typeAscii(field, "ada@"));
            selectAll();
            for (const step of [
                {width: 820, columns: 2, rtl: false, input: {scheme: "dark", tokens: {colors: {accent: "#8644b8"}}}},
                {width: 340, columns: 1, rtl: false, input: {scheme: "dark", density: "touch"}},
                {width: 340, columns: 1, rtl: true, input: {scheme: "light", contrast: "high"}},
                {width: 1200, columns: 3, rtl: false, input: {}}]) {
                workbench.width = step.width;
                workbench.rightToLeft = step.rtl;
                verify(PlaygroundState.setAppearance(step.input));
                tryCompare(gallery, "width", step.width);
                tryCompare(gallery, "columnCount", step.columns);
                frame();
                compare(examples.columns, step.columns);
                for (let index = 0; index < names.length; ++index)
                    compare(control(names[index]), controls[index], names[index] + " is kept");
                compare(sliderOf("osdOpacity"), sliders[0]);
                compare(sliderOf("osdHideDelay"), sliders[1]);
                shows({enabled: false}, "at " + step.width);
                compare(field.activeFocus, true);
                compare(field.selectedText, "ada@");
                tryVerify(() => inView(field), 5000, "the focused field stays in view at " + step.width);
                verify(Qt.colorEqual(part("osdOpacity", "iaRowMarker").color, IA.Appearance.colors.accentText));
            }
            undo();
            compare(field.text, "maya.chen@", "the undo history survives");
        }

        function test_keyboardOrderAtCompactWidth(): void {
            openMain({width: 340, height: 680});
            const order = [control("osdPositionCombo"), part("osdPosition", "iaRowReset"),
                control("osdEnabledSwitch"), control("osdOnTopSwitch"), part("osdOnTop", "iaRowReset"),
                sliderOf("osdOpacity"), part("osdOpacity", "iaRowReset"), sliderOf("osdHideDelay"),
                control("settingsEmail"), control("settingsEmailDomain"), control("settingsEmailApply")];
            focusEditor(order[0]);
            for (let index = 1; index < order.length; ++index) {
                key(Qt.Key_Tab);
                tryCompare(order[index], "activeFocus", true, 5000, "tab stop " + index);
                tryVerify(() => inView(order[index]), 5000, "tab stop " + index + " is in view");
            }
        }

        function test_geometry_data(): var {
            const rows = [];
            for (const width of [340, 1200])
                for (const rtl of [false, true])
                    for (const touch of [false, true])
                        rows.push({tag: width + (rtl ? "-rtl" : "-ltr") + (touch ? "-touch" : "-compact"),
                            width: width, rtl: rtl, touch: touch});
            return rows;
        }
        function bounds(item: Item, target: Item): rect {
            return item.mapToItem(target, 0, 0, item.width, item.height);
        }
        function test_geometry(data: var): void {
            verify(PlaygroundState.setAppearance({density: data.touch ? "touch" : "compact"}));
            openMain({width: data.width, rightToLeft: data.rtl});
            const groups = ["osdExamples", "emailExamples", "choiceExamples"].map(name => control(name));
            const lanes = ["profileLane", "previewLane", "actionsLane"].map(name => findChild(gallery, name) as Item);
            for (let index = 0; index < groups.length; ++index) {
                const at = bounds(groups[index], examples), lane = bounds(lanes[index], gallery);
                fuzzyCompare(bounds(groups[index], gallery).x, lane.x, 1, "aligned with the board column");
                fuzzyCompare(at.width, lane.width, 1);
                if (index < gallery.columnCount)
                    fuzzyCompare(at.y, 0, 0.5, "the first row shares a top edge");
                else
                    verify(at.y >= bounds(groups[index - gallery.columnCount], examples).bottom, "later groups follow in order");
            }
            for (const name of ["osdPosition", "osdEnabled", "osdOnTop", "osdOpacity", "osdHideDelay"]) {
                const row = control(name), lane = bounds(part(name, "iaRowResetLane"), row);
                const editor = bounds(row.focusTarget, row);
                fuzzyCompare(data.rtl ? lane.left : row.width - lane.right, 0, 0.5, name + " reset is trailing");
                fuzzyCompare(lane.y + lane.height / 2, editor.y + editor.height / 2, 0.5, name + " reset is level");
                verify(data.rtl ? editor.left >= lane.right - 0.5 : editor.right <= lane.left + 0.5, name + " fits");
                verify(editor.left >= -0.5 && editor.right <= row.width + 0.5, name + " editor is inside");
                for (const text of ["iaRowLabel", "iaRowHelp"])
                    compare(part(name, text).truncated, false, name + " " + text);
                if (data.touch)
                    verify(lane.width >= 44 && lane.height >= 44 && editor.height >= 44, name + " touch targets");
            }
            const field = control("settingsEmail") as IATextField;
            const domain = bounds(control("settingsEmailDomain"), field);
            const icon = bounds(findChild(field, "iaFieldIcon") as Item, field);
            verify(data.rtl ? domain.right <= field.leftPadding + 0.5 && icon.left >= field.width - field.rightPadding - 0.5
                : domain.left >= field.width - field.rightPadding - 0.5 && icon.right <= field.leftPadding + 0.5,
                "icon and action stay out of the text");
            click(control("settingsEmailDomain"));
            verify(field.contentWidth <= field.width - field.leftPadding - field.rightPadding + 0.5,
                "the whole address fits");
        }
    }
}
