// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import QtTest
import InterActive
import InterActive.Components
import InterActive.Foundation as IA
import InterActive.Tests

Item {
    id: scene
    width: 640
    height: 480

    // The fixture owns the value, as an application would. `policy` decides
    // whether a request is applied, refused, limited or answered later.
    component Opacity: IAValueSlider {
        id: opacity
        property real stored: 50
        property string policy: "accept"
        property var requests: []
        property var moves: []
        property var presses: []
        property int resets: 0
        property var whenRequested: null
        property var whenMoved: null
        property var whenPressed: null
        readonly property IASlider slider: focusTarget as IASlider
        width: 540
        label: "Background opacity"
        description: "Applies to on-screen displays."
        from: 0
        to: 100
        stepSize: 5
        value: stored
        valueText: numberText(previewValue) + "%"
        modified: stored !== 100
        showReset: true
        defaultText: "Default: 100%"
        onMoved: value => {
            moves = moves.concat([value]);
            if (whenMoved)
                whenMoved(value);
        }
        onPressedChanged: {
            presses = presses.concat([pressed]);
            if (whenPressed)
                whenPressed(pressed);
        }
        onValueRequested: value => {
            requests = requests.concat([value]);
            if (policy === "accept")
                stored = value;
            else if (policy === "limit")
                stored = Math.min(value, 60);
            if (whenRequested)
                whenRequested(value);
        }
        onResetRequested: {
            ++resets;
            if (policy === "accept")
                stored = 100;
        }
    }
    Component {
        id: page
        Column {
            readonly property Opacity row: opacityRow
            readonly property Item next: nextButton
            x: 40
            y: 80
            spacing: 24
            Opacity { id: opacityRow }
            IAButton { id: nextButton; text: "Next" }
        }
    }
    Component {
        id: plainNumber
        IAValueSlider { x: 40; y: 80; width: 540; label: "Scale"; value: 0.5; stepSize: 0.25 }
    }
    Component {
        id: outOfRange
        IAValueSlider {
            property int requests: 0
            x: 40; y: 80; width: 540
            value: 150; to: 100
            onValueRequested: ++requests
        }
    }
    Component {
        id: plainSlider
        IASlider {
            property real source: 50
            property int gestures: 0
            x: 40; y: 80; width: 300
            from: 0; to: 100; stepSize: 5
            value: source
            onGestureFinished: ++gestures
        }
    }

    TestCase {
        name: "ValueSlider"
        when: windowShown

        function init(): void {
            failOnWarning(/.*(Binding loop|polish loop|Cannot anchor|TypeError|ReferenceError).*/);
            IA.Appearance.input = {};
        }
        function cleanup(): void {
            TestProbe.release(scene, 1, scene.height - 1);
            TestProbe.move(scene, 1, scene.height - 1);
            IA.Appearance.input = {};
        }
        function frame(item: Item): void {
            const host = TestProbe.hostWindow(item);
            verify(host !== null);
            for (let pass = 0; pass < 2; ++pass) {
                waitForPolish(host);
                verify(TestProbe.render(item));
            }
        }
        function create(component: Component, properties: var): var {
            const item = createTemporaryObject(component, scene, properties);
            verify(item !== null);
            frame(item);
            return item;
        }
        function createRow(properties: var): var {
            const row = create(page, {}).row;
            for (const name in properties)
                row[name] = properties[name];
            frame(row);
            return row;
        }
        function focusByKeyboard(item: Item): void {
            verify(TestProbe.activateForInput(item));
            item.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(item, "activeFocus", true);
        }
        // Where the center of the handle belongs for a value.
        function xAt(slider: IASlider, value: real): real {
            const thumb = slider.handle.width;
            const position = (value - slider.from) / (slider.to - slider.from);
            return slider.leftPadding + thumb / 2
                + (slider.mirrored ? 1 - position : position) * (slider.availableWidth - thumb);
        }
        function press(slider: IASlider, value: real): void {
            verify(TestProbe.press(slider, xAt(slider, value), slider.height / 2));
        }
        function move(slider: IASlider, value: real): void {
            verify(TestProbe.move(slider, xAt(slider, value), slider.height / 2));
        }
        function release(slider: IASlider, value: real): void {
            verify(TestProbe.release(slider, xAt(slider, value), slider.height / 2));
        }
        function touch(slider: IASlider, phase: string, value: real): void {
            verify(TestProbe.touch(slider, phase, xAt(slider, value), slider.height / 2));
        }
        // Qt delivers touch movement with the next frame.
        function touchTo(row: Opacity, value: real): void {
            touch(row.slider, "move", value);
            tryCompare(row, "previewValue", value);
        }
        function trackIn(row: Opacity): rect {
            const track = findChild(row, "iaTrack");
            const at = track.mapToItem(row, 0, 0);
            return Qt.rect(at.x, 0, track.width, 0);
        }
        // What the user sees: handle, readout and the native number agree.
        function shows(row: Opacity, value: real, message: string): void {
            const slider = row.slider;
            const center = slider.handle.mapToItem(slider, slider.handle.width / 2, 0).x;
            fuzzyCompare(center, xAt(slider, value), 0.5, message + ": handle");
            compare(findChild(row, "iaValueReadout").text, row.numberText(value) + "%", message + ": readout");
            fuzzyCompare(row.previewValue, value, 1e-6, message + ": preview");
            fuzzyCompare(TestProbe.accessibleState(slider).value, value, 1e-6, message + ": accessible value");
        }

        function test_liveDrag(): void {
            const row = createRow({}), slider = row.slider;
            press(slider, 50);
            compare(row.presses, [true]);
            compare(row.moves, [], "a press on the handle does not move it");
            move(slider, 60);
            move(slider, 70);
            compare(row.requests, [60, 70], "every movement is requested");
            compare(row.moves, [60, 70]);
            compare(slider.commitEdit(false), true, "live movement is already published");
            compare(row.pressed, true, "sampling does not end the drag");
            release(slider, 70);
            compare(row.presses, [true, false]);
            compare(row.requests, [60, 70], "release adds no request");
            shows(row, 70, "released");
        }
        function test_liveRefusalKeepsPreview(): void {
            const row = createRow({policy: "refuse"}), slider = row.slider;
            press(slider, 50);
            move(slider, 80);
            shows(row, 80, "refused while dragging");
            release(slider, 80);
            compare(row.requests, [80]);
            shows(row, 50, "refused and released");
        }
        function test_deferredDrag(): void {
            const row = createRow({live: false}), slider = row.slider;
            const track = findChild(slider, "iaTrack"), trackWidth = track.width, trackAt = trackIn(row);
            press(slider, 50);
            move(slider, 70);
            compare(row.moves, [70]);
            compare(row.requests, []);
            shows(row, 70, "preview");
            row.description = "Refreshed while dragging.";
            row.stored = 20;
            frame(row);
            shows(row, 70, "an owner write keeps the preview");
            compare(slider.commitEdit(false), false, "a deferred drag is not published");
            compare(row.requests, []);
            compare(row.pressed, true);
            move(slider, 5);
            frame(row);
            compare(track.width, trackWidth, "a shorter readout does not move the track");
            compare(trackIn(row), trackAt, "nor does it shift");
            move(slider, 80);
            release(slider, 80);
            compare(row.requests, [80]);
            compare(row.stored, 80);
            shows(row, 80, "accepted");
            compare(slider.commitEdit(false), true);
            compare(slider.commitEdit(true), true, "a clean slider has nothing to publish");
            compare(row.requests, [80]);
        }
        function test_deferredBackToStart(): void {
            const row = createRow({live: false}), slider = row.slider;
            press(slider, 50);
            move(slider, 80);
            row.stored = 20;
            move(slider, 50);
            release(slider, 50);
            compare(row.requests, [], "no net movement is no edit");
            shows(row, 20, "the latest owner value");
        }
        function test_deferredBackToStartWithRounding(): void {
            const row = createRow({live: false, to: 1, stepSize: 0.1, stored: 0.3}), slider = row.slider;
            press(slider, 0.3);
            move(slider, 0.8);
            move(slider, 0.3);
            release(slider, 0.3);
            compare(row.requests, [], "a rounding error is no edit");
        }
        function test_touchDrag(): void {
            const row = createRow({live: false}), slider = row.slider;
            touch(slider, "press", 50);
            touchTo(row, 90);
            shows(row, 90, "touch preview");
            compare(row.requests, []);
            touch(slider, "release", 90);
            compare(row.requests, [90]);
            shows(row, 90, "touch released");
        }
        function test_answers_data(): var {
            return [{tag: "live", live: true}, {tag: "deferred", live: false}];
        }
        function test_answers(data: var): void {
            const row = createRow({live: data.live, policy: "limit"}), slider = row.slider;
            press(slider, 50);
            move(slider, 90);
            release(slider, 90);
            compare(row.requests, [90]);
            shows(row, 60, "corrected");

            row.policy = "refuse";
            press(slider, 60);
            move(slider, 20);
            release(slider, 20);
            compare(row.requests, [90, 20]);
            shows(row, 60, "a refused or delayed request shows the owner");
            row.stored = 20;
            shows(row, 20, "a delayed answer reaches the handle");
            row.stored = 35;
            shows(row, 35, "and so does a later correction");
        }

        function test_explicitFinish_data(): var {
            const rows = [];
            for (const live of [true, false])
                for (const touch of [false, true])
                    rows.push({tag: (live ? "live" : "deferred") + (touch ? "-touch" : "-mouse"), live: live, touch: touch});
            return rows;
        }
        function test_explicitFinish(data: var): void {
            const row = createRow({live: data.live}), slider = row.slider;
            const send = (phase, value) => {
                if (data.touch)
                    touch(slider, phase, value);
                else if (phase === "press")
                    press(slider, value);
                else if (phase === "move")
                    move(slider, value);
                else
                    release(slider, value);
            };
            send("press", 50);
            if (data.touch)
                touchTo(row, 70);
            else
                move(slider, 70);
            compare(slider.commitEdit(true), true);
            compare(row.requests, [70]);
            compare(row.pressed, false, "the grab is released");
            compare(slider.commitEdit(true), true);
            send("move", 90);
            frame(row);
            shows(row, 70, "the rest of the drag is ignored");
            send("release", 90);
            shows(row, 70, "and so is its release");
            compare(row.requests, [70]);
            compare(row.moves, [70]);

            send("press", 70);
            send("move", 30);
            send("release", 30);
            compare(row.requests, [70, 30], "the next drag works");
            shows(row, 30, "next drag");
        }
        function test_reentrantFinish_data(): var {
            const rows = [];
            for (const live of [true, false])
                for (const hook of ["whenMoved", "whenRequested"])
                    rows.push({tag: (live ? "live-" : "deferred-") + hook, live: live, hook: hook});
            return rows;
        }
        function test_reentrantFinish(data: var): void {
            const row = createRow({live: data.live}), slider = row.slider;
            const results = [];
            row[data.hook] = () => results.push(slider.commitEdit(true));
            press(slider, 50);
            move(slider, 70);
            release(slider, 70);
            verify(results.length > 0);
            verify(results.every(result => result));
            compare(row.requests, [70], "one edit is published once");
            compare(row.pressed, false);
            shows(row, 70, "finished in a handler");
            row[data.hook] = null;
            press(slider, 70);
            move(slider, 40);
            release(slider, 40);
            compare(row.requests, [70, 40]);
        }
        // The press is still being delivered, so there is no grab to release yet.
        function test_finishDuringPress(): void {
            const row = createRow({}), slider = row.slider;
            row.whenPressed = pressed => {
                if (pressed)
                    slider.commitEdit(true);
            };
            press(slider, 80);
            move(slider, 90);
            release(slider, 90);
            compare(row.requests, []);
            compare(row.pressed, false);
            shows(row, 50, "a press finished at once");
            row.whenPressed = null;
            focusByKeyboard(slider);
            verify(TestProbe.keyClick(slider, Qt.Key_Right));
            compare(row.requests, [55], "other input is not blocked afterwards");
        }
        function test_cancel_data(): var {
            const rows = [];
            for (const live of [true, false])
                for (const by of ["touch", "disable", "hide"])
                    rows.push({tag: (live ? "live-" : "deferred-") + by, live: live, by: by});
            return rows;
        }
        function test_cancel(data: var): void {
            const row = createRow({live: data.live}), slider = row.slider;
            if (data.by === "touch") {
                touch(slider, "press", 50);
                touchTo(row, 80);
                touch(slider, "cancel", 80);
                touch(slider, "release", 80);
            } else {
                press(slider, 50);
                move(slider, 80);
                const property = data.by === "disable" ? "enabled" : "visible";
                row[property] = false;
                release(slider, 80);
                row[property] = true;
                frame(row);
            }
            compare(row.pressed, false);
            compare(slider.dragging, false);
            compare(row.requests, data.live ? [80] : [], "a lost grab is not a release");
            shows(row, data.live ? 80 : 50, "canceled");
            compare(slider.commitEdit(false), true);
        }

        function test_steps_data(): var {
            return [{tag: "live", live: true}, {tag: "deferred", live: false}];
        }
        function test_steps(data: var): void {
            const row = createRow({live: data.live}), slider = row.slider;
            focusByKeyboard(slider);
            keyPress(Qt.Key_Right);
            compare(row.pressed, true);
            compare(slider.dragging, false, "a held key is not a drag");
            compare(row.requests, [55], "a key step does not wait for its release");
            compare(slider.commitEdit(false), true);
            keyRelease(Qt.Key_Right);
            compare(row.requests, [55]);
            shows(row, 55, "key");

            slider.wheelEnabled = true;
            mouseWheel(slider, slider.width / 2, slider.height / 2, 0, 120);
            compare(row.requests, [55, 60]);
            shows(row, 60, "wheel");

            verify(TestProbe.accessibleAction(slider, TestProbe.accessibleState(slider).increaseAction));
            compare(row.requests, [55, 60, 65]);
            compare(row.moves, [55, 60, 65]);
            shows(row, 65, "accessible action");

            row.policy = "refuse";
            verify(TestProbe.keyClick(slider, Qt.Key_Left));
            compare(row.requests, [55, 60, 65, 60]);
            shows(row, 65, "refused key");
            row.stored = 10;
            shows(row, 10, "the owner still reaches the handle");
        }
        function test_keyReleaseDuringDrag(): void {
            const row = createRow({live: false}), slider = row.slider;
            focusByKeyboard(slider);
            press(slider, 50);
            move(slider, 70);
            verify(TestProbe.keyClick(slider, Qt.Key_Shift));
            compare(slider.dragging, true, "a key release does not end a drag");
            compare(row.requests, []);
            move(slider, 80);
            release(slider, 80);
            compare(row.requests, [80]);
            shows(row, 80, "released");
        }
        function test_rangeIsNotAnEdit(): void {
            const row = createRow({}), slider = row.slider;
            row.to = 40;
            compare(slider.value, 40);
            row.to = 200;
            compare(slider.value, 50, "the owner's value returns with its range");
            compare(row.requests, []);
            compare(row.moves, []);
            const limited = create(outOfRange, {});
            compare(limited.previewValue, 100);
            compare(limited.value, 150);
            compare(limited.requests, 0, "showing a limited value is not an edit");
        }

        function test_layout_data(): var {
            const rows = [];
            for (const rtl of [false, true])
                for (const touch of [false, true])
                    for (const width of [540, 340, 220])
                        rows.push({tag: (rtl ? "rtl" : "ltr") + (touch ? "-touch-" : "-compact-") + width,
                                   rtl: rtl, touch: touch, width: width});
            return rows;
        }
        function test_layout(data: var): void {
            IA.Appearance.input = {density: data.touch ? "touch" : "compact", fontScale: data.touch ? 1.5 : 1};
            const row = createRow({width: data.width}), slider = row.slider;
            row.LayoutMirroring.enabled = data.rtl;
            row.LayoutMirroring.childrenInherit = true;
            frame(row);
            const readout = findChild(row, "iaValueReadout"), reset = findChild(row, "iaRowReset");
            const at = item => item.mapToItem(row, Qt.rect(0, 0, item.width, item.height));
            for (const item of [slider, readout, reset])
                verify(at(item).left >= -0.5 && at(item).right <= row.width + 0.5, "inside the row");
            const order = data.rtl ? [reset, readout, slider] : [slider, readout, reset];
            verify(at(order[0]).right <= at(order[1]).left && at(order[1]).right <= at(order[2]).left, "reading order");
            compare(readout.truncated, false);
            verify(slider.availableWidth >= 2 * slider.handle.width, "the handle has room to move");
            shows(row, 50, "at rest");
            const trackAt = trackIn(row);
            press(slider, 50);
            move(slider, 100);
            shows(row, 100, "end");
            compare(readout.truncated, false);
            compare(readout.lineCount, 1, "the range's end fits at once");
            frame(row);
            shows(row, 100, "end after layout");
            compare(readout.truncated, false);
            compare(readout.lineCount, 1);
            compare(trackIn(row), trackAt, "the track stays under the pointer");
            release(slider, 100);
            compare(row.requests[row.requests.length - 1], 100);
            focusByKeyboard(slider);
            verify(TestProbe.keyClick(slider, data.rtl ? Qt.Key_Right : Qt.Key_Left));
            shows(row, 95, "arrow keys follow the reading direction");
        }
        function test_layoutHeldDuringDrag_data(): var {
            return [{tag: "inline", width: 540}, {tag: "stacked", width: 340}, {tag: "narrow", width: 220}];
        }
        function test_layoutHeldDuringDrag(data: var): void {
            const row = createRow({width: data.width, live: false}), slider = row.slider;
            const readout = findChild(row, "iaValueReadout");
            const stacked = row.stacked, trackAt = trackIn(row);
            press(slider, 50);
            for (const description of ["Short.", "", "Applies to every on-screen display, including the ones "
                                       + "shown above fullscreen windows and on other monitors."]) {
                row.description = description;
                frame(row);
                compare(row.stacked, stacked, "help does not restack the row");
                compare(trackIn(row), trackAt, "help does not move the track");
            }
            row.valueText = Qt.binding(() => row.previewValue === 0 ? "Fully transparent" : row.previewValue + "%");
            move(slider, 0);
            frame(row);
            compare(trackIn(row), trackAt, "unexpected text does not move the track");
            compare(readout.truncated, false, "and is not cut off");
            verify(readout.contentWidth <= readout.width + 0.5 && readout.contentHeight <= readout.height + 0.5,
                   "all of it is inside the readout");
            release(slider, 0);
            frame(row);
            compare(row.requests, [0]);
            if (data.width === 540)
                compare(readout.lineCount, 1, "it gets its full width after the drag");
            // An explicit choice survives the drag.
            row.stacked = !stacked;
            frame(row);
            press(slider, 0);
            move(slider, 40);
            release(slider, 40);
            compare(row.stacked, !stacked);
        }
        function test_textAndAccessibility(): void {
            const row = createRow({}), slider = row.slider;
            const state = TestProbe.accessibleState(slider);
            compare(state.role, Accessible.Slider);
            compare(state.name, "Background opacity");
            compare(state.description, (50).toLocaleString(Qt.locale(), "f", 0)
                + "%\nApplies to on-screen displays.\nDefault: 100%");
            compare(state.value, 50);
            compare(state.minimum, 0);
            compare(state.maximum, 100);
            row.accessibleName = "Opacity";
            compare(TestProbe.accessibleState(slider).name, "Opacity");

            const plain = create(plainNumber, {});
            compare(findChild(plain, "iaValueReadout").text, (0.5).toLocaleString(Qt.locale(), "f", 2));
            compare(plain.decimals(1), 0);
            compare(plain.decimals(0.1), 1);
            compare(plain.decimals(0.05), 2);
            compare(plain.wideDigits("10.5 s"), "88.8 s");
            compare(plain.endText(1), (8.88).toLocaleString(Qt.locale(), "f", 2));
            compare(plain.sameValue(0.3, 3 * 0.1), true);
            compare(plain.sameValue(0.3, 0.31), false);
        }
        // Named locales, so this does not depend on the one the test runs in.
        function test_localizedDigits_data(): var {
            return [{tag: "plain", locale: "en_US", zero: "0"},
                    {tag: "arabic", locale: "ar_EG", zero: "\u0660"},
                    {tag: "two-units", locale: "ccp_BD", zero: "\ud804\udd36"}];
        }
        function test_localizedDigits(data: var): void {
            const row = create(plainNumber, {}), locale = Qt.locale(data.locale);
            compare(locale.zeroDigit, data.zero, "the locale has the digits under test");
            const number = value => value.toLocaleString(locale, "f", 2);
            for (const value of [0, 1.23, 4.56, 7.89])
                compare(row.wideDigitsIn(number(value), locale), number(8.88));
            compare(row.wideDigitsIn(number(-1234.5), locale), number(-8888.88), "sign and separators stay");
            compare(row.wideDigitsIn("~" + number(1) + " s (10%)", locale), "~" + number(8.88) + " s (88%)",
                    "units and plain digits work in any locale");
            compare(row.wideDigitsIn("", locale), "");
        }
        function test_reset(): void {
            const row = createRow({policy: "refuse"}), slider = row.slider;
            const reset = findChild(row, "iaRowReset"), next = row.parent.next;
            focusByKeyboard(slider);
            verify(TestProbe.keyClick(slider, Qt.Key_Tab));
            compare(reset.activeFocus, true, "the readout is no tab stop");
            verify(TestProbe.keyClick(reset, Qt.Key_Space));
            compare(row.resets, 1);
            shows(row, 50, "refused reset");
            compare(reset.activeFocus, true);
            row.policy = "accept";
            verify(TestProbe.keyClick(reset, Qt.Key_Space));
            compare(row.resets, 2);
            compare(row.requests, [], "reset is not a value edit");
            shows(row, 100, "reset");
            compare(slider.activeFocus, true, "focus returns to the slider");
            verify(TestProbe.keyClick(slider, Qt.Key_Tab));
            compare(next.activeFocus, true);
        }

        function test_plainSlider_data(): var {
            return [{tag: "live", live: true}, {tag: "deferred", live: false}];
        }
        function test_plainSlider(data: var): void {
            const slider = create(plainSlider, {live: data.live});
            press(slider, 50);
            move(slider, 70);
            compare(slider.value, data.live ? 70 : 50);
            compare(slider.commitEdit(false), data.live);
            compare(slider.pressed, true);
            compare(slider.commitEdit(true), true);
            compare(slider.value, 70, "finishing takes the current position");
            compare(slider.pressed, false);
            compare(slider.gestures, 1);
            move(slider, 90);
            release(slider, 90);
            compare(slider.value, 70);
            compare(slider.gestures, 1);
            press(slider, 70);
            move(slider, 20);
            release(slider, 20);
            compare(slider.value, 20, "native release is unchanged");
            compare(slider.gestures, 2);
            slider.source = 35;
            compare(slider.value, 35, "the consumer's binding survives");
        }
        // Turning live on publishes nothing by itself, so the drag stays unpublished
        // until its value is requested.
        function test_liveEnabledDuringDeferredDrag_data(): var {
            return [{tag: "release", end: "release"}, {tag: "finish", end: "finish"},
                    {tag: "move", end: "move"}, {tag: "cancel", end: "cancel"}];
        }
        function test_liveEnabledDuringDeferredDrag(data: var): void {
            const row = createRow({live: false}), slider = row.slider;
            press(slider, 50);
            move(slider, 70);
            compare(row.requests, []);
            compare(slider.commitEdit(false), false);
            row.live = true;
            const published = slider.commitEdit(false);
            compare(published, row.stored === 70, "success means that the owner was asked");
            compare(row.pressed, true, "sampling does not end the drag");
            shows(row, 70, "still previewed");
            const before = row.requests.length;
            if (data.end === "move") {
                move(slider, 80);
                compare(row.stored, 80);
                compare(slider.commitEdit(false), true, "live movement is published");
                release(slider, 80);
                compare(row.requests.slice(before), [80]);
                shows(row, 80, "released");
                return;
            }
            if (data.end === "cancel") {
                row.enabled = false;
                release(slider, 70);
                row.enabled = true;
                frame(row);
                compare(row.requests.length, before, "a lost grab requests nothing");
                shows(row, row.stored, "canceled");
                return;
            }
            if (data.end === "finish")
                compare(slider.commitEdit(true), true);
            release(slider, 70);
            compare(row.requests, [70], "requested once");
            compare(row.stored, 70);
            shows(row, 70, "ended");
        }
        // The same switch on a native slider: Qt leaves value alone until the next
        // movement or release.
        function test_plainLiveEnabledDuringDrag_data(): var {
            return [{tag: "release", finish: false}, {tag: "finish", finish: true}];
        }
        function test_plainLiveEnabledDuringDrag(data: var): void {
            const slider = create(plainSlider, {live: false});
            press(slider, 50);
            move(slider, 70);
            slider.live = true;
            compare(slider.commitEdit(false), slider.value === 70, "success means that value is current");
            compare(slider.pressed, true);
            if (data.finish)
                compare(slider.commitEdit(true), true);
            release(slider, 70);
            compare(slider.value, 70);
            fuzzyCompare(slider.position, 0.7, 1e-6);
            slider.source = 35;
            compare(slider.value, 35, "the consumer's binding survives");
        }

        function pointAt(slider: IASlider, value: real): point {
            if (slider.horizontal)
                return Qt.point(xAt(slider, value), slider.height / 2);
            const thumb = slider.handle.height;
            const position = (value - slider.from) / (slider.to - slider.from);
            return Qt.point(slider.width / 2,
                            slider.topPadding + thumb / 2 + (1 - position) * (slider.availableHeight - thumb));
        }
        // Drags from 50 and ends natively or with commitEdit(true).
        function endDrag(data: var, commit: bool): var {
            const slider = create(plainSlider, {live: data.live, stepSize: 10, snapMode: data.snap});
            if (data.vertical) {
                slider.orientation = Qt.Vertical;
                slider.height = 300;
            }
            slider.LayoutMirroring.enabled = data.rtl;
            frame(slider);
            const from = pointAt(slider, 50), to = pointAt(slider, data.to);
            verify(TestProbe.press(slider, from.x, from.y));
            verify(TestProbe.move(slider, to.x, to.y));
            if (commit) {
                compare(slider.commitEdit(true), true);
                compare(slider.pressed, false);
            } else {
                verify(TestProbe.release(slider, to.x, to.y));
            }
            const result = {value: slider.value, position: slider.position};
            if (commit) {
                const later = pointAt(slider, 90);
                verify(TestProbe.move(slider, later.x, later.y));
                verify(TestProbe.release(slider, later.x, later.y));
                compare(slider.value, result.value, "the rest of the drag is ignored");
                compare(slider.position, result.position, "and does not move the handle");
            }
            const thumb = slider.handle.mapToItem(slider, slider.handle.width / 2, slider.handle.height / 2);
            const expected = pointAt(slider, 100 * result.position);
            fuzzyCompare(thumb.x, expected.x, 0.5, "handle x");
            fuzzyCompare(thumb.y, expected.y, 0.5, "handle y");
            compare(slider.gestures, 1);
            slider.source = 35;
            compare(slider.value, 35, "the consumer's binding survives");
            slider.visible = false;
            return result;
        }
        function test_finishMatchesNativeRelease_data(): var {
            const rows = [];
            const modes = [["always", T.Slider.SnapAlways], ["on-release", T.Slider.SnapOnRelease],
                           ["none", T.Slider.NoSnap]];
            for (const [name, snap] of modes)
                for (const live of [true, false])
                    // 54 keeps the starting value of 50; 57 becomes 60.
                    for (const to of [54, 57])
                        for (const layout of ["ltr", "rtl", "vertical"])
                            rows.push({tag: [name, live ? "live" : "deferred", to, layout].join("-"), snap: snap,
                                       live: live, to: to, rtl: layout === "rtl", vertical: layout === "vertical"});
            return rows;
        }
        function test_finishMatchesNativeRelease(data: var): void {
            const released = endDrag(data, false), finished = endDrag(data, true);
            compare(released.value, data.to === 54 ? 50 : 60, "Qt steps the value in every snap mode");
            if (data.snap !== T.Slider.NoSnap)
                fuzzyCompare(released.position, released.value / 100, 1e-6, "Qt snaps the handle on release");
            fuzzyCompare(finished.value, released.value, 1e-6, "value");
            fuzzyCompare(finished.position, released.position, 1e-6, "handle position");
        }
        function test_finishByTouchSettlesHandle_data(): var {
            return [{tag: "live", live: true}, {tag: "deferred", live: false}];
        }
        function test_finishByTouchSettlesHandle(data: var): void {
            const slider = create(plainSlider, {live: data.live, stepSize: 10, snapMode: T.Slider.SnapOnRelease});
            touch(slider, "press", 50);
            touch(slider, "move", 74);
            tryVerify(() => Math.abs(slider.position - 0.74) < 0.01);
            compare(slider.commitEdit(true), true);
            compare(slider.value, 70);
            fuzzyCompare(slider.position, 0.7, 1e-6);
            compare(slider.pressed, false);
            touch(slider, "move", 90);
            frame(slider);
            touch(slider, "release", 90);
            compare(slider.value, 70, "the rest of the touch is ignored");
            compare(slider.gestures, 1);
            touch(slider, "press", 70);
            touch(slider, "release", 20);
            compare(slider.value, 20, "the next touch works");
            compare(slider.gestures, 2);
        }
        // A press that has not moved the handle must not turn into a tap.
        function test_finishUnmovedTouch(): void {
            const slider = create(plainSlider, {live: false, stepSize: 10, snapMode: T.Slider.SnapOnRelease});
            touch(slider, "press", 80);
            compare(slider.commitEdit(true), true);
            compare(slider.value, 50);
            fuzzyCompare(slider.position, 0.5, 1e-6);
            touch(slider, "release", 80);
            compare(slider.value, 50);
        }
        // The layout can take away all of the handle's travel during a drag. Its
        // position, and so the unpublished value, is still there.
        function test_finishWithoutTravel_data(): var {
            const rows = [];
            const modes = [["always", T.Slider.SnapAlways], ["on-release", T.Slider.SnapOnRelease],
                           ["none", T.Slider.NoSnap]];
            for (const [name, snap] of modes)
                for (const enable of [false, true])
                    for (const vertical of [false, true])
                        rows.push({tag: [name, enable ? "live-enabled" : "deferred",
                                         vertical ? "vertical" : "horizontal"].join("-"),
                                   snap: snap, enable: enable, vertical: vertical});
            return rows;
        }
        function test_finishWithoutTravel(data: var): void {
            const slider = create(plainSlider, {live: false, stepSize: 10, snapMode: data.snap});
            if (data.vertical) {
                slider.orientation = Qt.Vertical;
                slider.height = 300;
                frame(slider);
            }
            const from = pointAt(slider, 50), to = pointAt(slider, 70);
            verify(TestProbe.press(slider, from.x, from.y));
            verify(TestProbe.move(slider, to.x, to.y));
            compare(slider.value, 50);
            if (data.enable)
                slider.live = true;
            if (data.vertical) {
                slider.height = slider.topPadding + slider.bottomPadding + slider.handle.height;
                compare(slider.availableHeight - slider.handle.height, 0, "no travel");
            } else {
                slider.width = slider.leftPadding + slider.rightPadding + slider.handle.width;
                compare(slider.availableWidth - slider.handle.width, 0, "no travel");
            }
            compare(slider.commitEdit(false), false);
            compare(slider.commitEdit(true), true);
            compare(slider.value, 70, "the drag is not lost");
            compare(slider.pressed, false);
            compare(slider.gestures, 1);
            slider[data.vertical ? "height" : "width"] = 300;
            frame(slider);
            fuzzyCompare(slider.position, 0.7, 1e-6);
            const thumb = slider.handle.mapToItem(slider, slider.handle.width / 2, slider.handle.height / 2);
            const expected = pointAt(slider, 70);
            fuzzyCompare(thumb.x, expected.x, 0.5, "handle x");
            fuzzyCompare(thumb.y, expected.y, 0.5, "handle y");
            slider.source = 35;
            compare(slider.value, 35, "the consumer's binding survives");
        }
        // Handlers run while the finish is still settling the slider.
        function test_plainReentrantFinish_data(): var {
            return [{tag: "value", signal: "valueChanged"}, {tag: "pressed", signal: "pressedChanged"},
                    {tag: "finished", signal: "gestureFinished"}];
        }
        function test_plainReentrantFinish(data: var): void {
            const slider = create(plainSlider, {live: false, stepSize: 10, snapMode: T.Slider.SnapOnRelease});
            const results = [];
            press(slider, 50);
            move(slider, 74);
            slider[data.signal].connect(() => results.push(slider.commitEdit(true)));
            compare(slider.commitEdit(true), true);
            compare(results, [true]);
            compare(slider.value, 70);
            fuzzyCompare(slider.position, 0.7, 1e-6);
            compare(slider.gestures, 1, "one drag finishes once");
            release(slider, 90);
            compare(slider.value, 70);
            compare(slider.gestures, 1);
        }
    }
}
