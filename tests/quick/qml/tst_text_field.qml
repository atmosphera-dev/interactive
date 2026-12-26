// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtTest
import InterActive
import InterActive.Foundation as IA
import InterActive.Tests

Item {
    id: scene
    width: 640
    height: 480

    component Field: IATextField {
        // What a consumer sees, in order. The hooks run inside its handlers.
        property var log: []
        property var commits: []
        property int edits: 0
        property var whenEdited: null
        property var whenChanged: null
        property var whenMoved: null
        property var whenMasked: null
        property var whenSelected: null
        property var whenUndo: null
        property var whenRedo: null
        property var whenRectangle: null
        property var whenComposed: null
        property var whenFocused: null
        readonly property IntValidator twoDigits: IntValidator { bottom: 10; top: 99 }
        property var whenCommitted: null
        width: 320
        placeholderText: "Folder"
        onTextEdited: {
            ++edits;
            log = log.concat(["edited " + text]);
            if (whenEdited)
                whenEdited();
        }
        onTextChanged: {
            if (whenChanged)
                whenChanged();
        }
        onEditCommitted: value => {
            commits = commits.concat([value]);
            log = log.concat(["committed " + value]);
            if (whenCommitted)
                whenCommitted(value);
        }
        onCursorPositionChanged: {
            if (whenMoved)
                whenMoved();
        }
        onSelectedTextChanged: {
            if (whenSelected)
                whenSelected();
        }
        onCanUndoChanged: {
            if (whenUndo)
                whenUndo();
        }
        onCanRedoChanged: {
            if (whenRedo)
                whenRedo();
        }
        onCursorRectangleChanged: {
            if (whenRectangle)
                whenRectangle();
        }
        onInputMethodComposingChanged: {
            if (whenComposed && !inputMethodComposing)
                whenComposed();
        }
        onActiveFocusChanged: {
            if (whenFocused && activeFocus)
                whenFocused();
        }
        onInputMaskChanged: {
            if (whenMasked)
                whenMasked();
        }
        onEditingFinished: log = log.concat(["finished"])
        onAccepted: log = log.concat(["accepted"])
    }
    Component {
        id: formPage
        Column {
            id: page
            readonly property Field field: input
            readonly property IAButton apply: applyButton
            property string value: ""
            property var applied: []
            x: 40
            y: 40
            spacing: 24
            Field { id: input }
            IAButton {
                id: applyButton
                text: "Apply"
                onClicked: page.applied = page.applied.concat([input.commitEdit(true)])
            }
        }
    }
    Component {
        id: laneField
        Field {
            id: lanes
            readonly property Item action: reveal
            readonly property Item insertion: insertButton
            x: 40
            y: 40
            iconSource: IA.Appearance.icons.search
            showClear: true
            trailingContent: [
                IAToolButton {
                    id: reveal
                    text: "Show"
                    focusPolicy: Qt.NoFocus
                    onClicked: lanes.echoMode = lanes.echoMode === TextInput.Normal ? TextInput.Password : TextInput.Normal
                },
                IAToolButton {
                    id: insertButton
                    text: "+"
                    focusPolicy: Qt.NoFocus
                    onClicked: lanes.insert(lanes.cursorPosition, "%d")
                }
            ]
        }
    }
    Component { id: requiredMask; Field { x: 40; y: 40; inputMask: "9-9" } }
    Component { id: optionalMask; Field { x: 40; y: 40; inputMask: "0-0" } }
    Component { id: plainMask; Field { x: 40; y: 40 } }
    // TestProbe gives a window it touches C++ ownership, so the test framework cannot
    // destroy() a temporary one. The Loader owns it instead.
    Loader {
        id: otherWindow
        active: false
        sourceComponent: Window {
            readonly property Item host: hostItem
            width: 200
            height: 120
            visible: true
            Item { id: hostItem; anchors.fill: parent; focus: true }
        }
    }
    Component { id: plainField; IATextField { x: 40; y: 40; width: 320 } }

    TestCase {
        name: "TextField"
        when: windowShown

        function init(): void {
            failOnWarning(/.*(Binding loop|polish loop|Cannot anchor|TypeError|ReferenceError).*/);
            IA.Appearance.input = {};
        }
        function cleanup(): void {
            otherWindow.active = false;
            TestProbe.move(scene, 1, scene.height - 1);
            IA.Appearance.input = {};
        }
        function frame(item: Item): void {
            waitForPolish(TestProbe.hostWindow(item));
            verify(TestProbe.render(item));
        }
        function create(component: Component, properties: var): var {
            const item = createTemporaryObject(component, scene, properties);
            verify(item !== null);
            frame(item);
            return item;
        }
        function focusItem(item: Item): void {
            verify(TestProbe.activateForInput(item));
            item.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(item, "activeFocus", true);
        }
        // A focused field in a form, with its text typed by the user.
        function typed(text: string): var {
            const page = create(formPage, {});
            focusItem(page.field);
            verify(TestProbe.typeAscii(page.field, text));
            compare(page.field.text, text);
            return page;
        }
        function press(item: Item): void {
            verify(TestProbe.click(item, item.width / 2, item.height / 2));
        }
        function clearButton(field: Item): Item {
            const button = findChild(field, "iaFieldClear") as Item;
            verify(button !== null);
            return button;
        }
        function bounds(item: Item, field: Item): rect {
            return item.mapToItem(field, Qt.rect(0, 0, item.width, item.height));
        }

        function test_enterThenBlur(): void {
            const page = typed("ab"), field = page.field;
            compare(field.commits, [], "typing alone publishes nothing");
            field.log = [];
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.log, ["committed ab", "finished", "accepted"], "the value is published before the native signals");
            focusItem(page.apply);
            compare(field.commits, ["ab"], "leaving does not publish it again");
            focusItem(field);
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, ["ab"], "nor does Enter without an edit");
            compare(field.commitEdit(true), true, "a clean field has nothing to publish");
            compare(field.commits, ["ab"]);
        }
        function test_blur(): void {
            const page = typed("ab");
            focusItem(page.apply);
            compare(page.field.commits, ["ab"]);
        }
        function test_applyRightAfterTyping_data(): var {
            return [{tag: "button-takes-focus", policy: Qt.StrongFocus}, {tag: "button-leaves-focus", policy: Qt.NoFocus}];
        }
        function test_applyRightAfterTyping(data: var): void {
            const page = typed("ab");
            page.apply.focusPolicy = data.policy;
            press(page.apply);
            compare(page.field.commits, ["ab"]);
            compare(page.applied, [true]);
            compare(page.field.activeFocus, data.policy === Qt.NoFocus);
        }
        function test_commitWhileFocused(): void {
            const page = typed("ab"), field = page.field;
            compare(field.commitEdit(false), true, "text has no gesture to wait for");
            compare(field.commits, ["ab"]);
            compare(field.activeFocus, true);
            verify(TestProbe.typeAscii(field, "c"));
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, ["ab", "abc"], "later typing is a new edit");
        }
        function test_invalidDraft(): void {
            const page = create(formPage, {}), field = page.field;
            field.validator = field.twoDigits;
            focusItem(field);
            verify(TestProbe.typeAscii(field, "x"));
            compare(field.edits, 0, "a refused key is not an edit");
            compare(field.commitEdit(true), true);
            verify(TestProbe.typeAscii(field, "5"));
            compare(field.commitEdit(true), false);
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            focusItem(page.apply);
            compare(field.commits, []);
            compare(field.text, "5", "the draft stays");
            compare(field.commitEdit(true), false, "and stays pending");
            focusItem(field);
            verify(TestProbe.keyClick(field, Qt.Key_End));
            verify(TestProbe.typeAscii(field, "0"));
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, ["50"]);
        }
        function test_presentationOnlyValidation(): void {
            const page = typed("ab");
            page.field.validation = IA.Presentation.Invalid;
            compare(page.field.commitEdit(true), true, "the application's outline does not hold back an edit");
            compare(page.field.commits, ["ab"]);
        }
        function test_externalReplacement(): void {
            const page = create(formPage, {}), field = page.field;
            field.text = "loaded";
            compare(field.commitEdit(true), true);
            focusItem(field);
            focusItem(page.apply);
            compare(field.commits, [], "loading a value is not an edit");

            focusItem(field);
            verify(TestProbe.keyClick(field, Qt.Key_End));
            verify(TestProbe.typeAscii(field, "x"));
            field.text = "refreshed";
            compare(field.commitEdit(true), true);
            focusItem(page.apply);
            compare(field.commits, [], "a replacement is not published in place of the draft");
        }
        function test_replacedWhileEditing(): void {
            const page = create(formPage, {}), field = page.field;
            field.whenEdited = () => field.text = field.text.toUpperCase();
            focusItem(field);
            verify(TestProbe.typeAscii(field, "a"));
            compare(field.text, "A");
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, [], "the owner already has the text it set");
        }
        function test_boundOwner(): void {
            const page = create(formPage, {}), field = page.field;
            field.text = Qt.binding(() => page.value);
            field.whenEdited = () => page.value = field.text;
            focusItem(field);
            verify(TestProbe.typeAscii(field, "ab"));
            compare(page.value, "ab");
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, ["ab"], "the owner echoing the draft keeps it pending");
            field.whenEdited = null;
            field.whenCommitted = value => page.value = value.trim();
            verify(TestProbe.typeAscii(field, "c "));
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, ["ab", "abc "]);
            compare(field.text, "abc", "the owner's correction shows");
            focusItem(page.apply);
            compare(field.commits, ["ab", "abc "], "and is not an edit");
        }
        function test_editInsideCommit(): void {
            const page = typed("a"), field = page.field;
            field.whenCommitted = () => {
                field.whenCommitted = null;
                field.insert(field.length, "b");
            };
            field.log = [];
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.log, ["committed a", "edited ab", "finished", "accepted"], "the same Enter does not publish the new edit");
            focusItem(page.apply);
            compare(field.commits, ["a", "ab"], "it is published on its own");

            focusItem(field);
            field.whenCommitted = () => {
                field.whenCommitted = null;
                field.insert(field.length, "d");
            };
            field.insert(field.length, "c");
            compare(field.commitEdit(true), false, "a new draft is not reported as published");
            compare(field.commits, ["a", "ab", "abc"]);
            compare(field.commitEdit(true), true);
            compare(field.commits, ["a", "ab", "abc", "abcd"]);
        }
        function test_leaveInsideCommit(): void {
            const page = typed("a"), field = page.field;
            let nested = null;
            field.whenCommitted = () => {
                nested = field.commitEdit(true);
                page.apply.forceActiveFocus();
            };
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(nested, true);
            compare(page.apply.activeFocus, true);
            compare(field.commits, ["a"]);
        }
        function test_composition(): void {
            const page = typed("a"), field = page.field;
            verify(TestProbe.compose(field, "ni"));
            compare(field.preeditText, "ni");
            compare(field.commitEdit(true), false);
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, [], "unfinished text is not published");
            compare(field.preeditText, "ni", "nor disturbed");
            verify(TestProbe.compose(field, "", "\u4f60"));
            compare(field.text, "a\u4f60");
            compare(field.edits, 2, "the finished composition is one edit");
            compare(field.commitEdit(true), true);
            compare(field.commits, ["a\u4f60"]);

            verify(TestProbe.compose(field, "ha"));
            compare(field.commitEdit(true), false, "a clean field still has a composition to finish");
            verify(TestProbe.compose(field, ""));
            compare(field.commitEdit(true), true);
            compare(field.commits.length, 1, "a cancelled composition is not an edit");

            verify(TestProbe.compose(field, "ha"));
            field.text = "owner";
            compare(field.preeditText, "");
            compare(field.commitEdit(true), true);
            compare(field.commits.length, 1);
        }

        function test_clearIsOneEdit(): void {
            const page = create(formPage, {}), field = page.field;
            field.showClear = true;
            frame(field);
            const clear = clearButton(field);
            compare(clear.visible, false, "nothing to clear");
            focusItem(field);
            verify(TestProbe.typeAscii(field, "abc"));
            compare(clear.visible, true);
            field.log = [];
            press(clear);
            compare(field.text, "");
            compare(field.log, ["edited "], "one edit, not yet published");
            compare(field.activeFocus, true);
            compare(clear.visible, false);

            verify(TestProbe.keyClick(field, Qt.Key_Z, Qt.ControlModifier));
            compare(field.text, "abc", "one undo restores all of it");
            compare(field.log, ["edited ", "edited abc"]);
            field.redo();
            compare(field.text, "");
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, [""], "the empty value is published once");
            focusItem(page.apply);
            compare(field.commits, [""]);
        }
        function test_clearLoadedText_data(): var {
            return [{tag: "pointer", way: "pointer"}, {tag: "touch", way: "touch"}, {tag: "accessible", way: "accessible"}];
        }
        function test_clearLoadedText(data: var): void {
            const page = create(formPage, {}), field = page.field;
            field.showClear = true;
            field.text = "loaded";
            frame(field);
            const clear = clearButton(field);
            focusItem(page.apply);
            if (data.way === "pointer") {
                press(clear);
            } else if (data.way === "touch") {
                verify(TestProbe.touch(clear, "press", clear.width / 2, clear.height / 2));
                verify(TestProbe.touch(clear, "release", clear.width / 2, clear.height / 2));
            } else {
                const state = TestProbe.accessibleState(clear);
                compare(state.name, "Clear");
                verify(TestProbe.accessibleAction(clear, state.pressAction));
            }
            tryCompare(field, "text", "");
            compare(field.edits, 1);
            compare(field.activeFocus, true, "clearing continues in the field");
            compare(field.commits, []);
            field.undo();
            compare(field.text, "loaded");
        }
        function test_clearSelection(): void {
            const page = typed("abcd"), field = page.field;
            field.showClear = true;
            frame(field);
            field.select(1, 3);
            field.edits = 0;
            press(clearButton(field));
            compare(field.text, "", "all text goes, not only the selection");
            compare(field.edits, 1);
            field.undo();
            compare(field.text, "abcd");
        }
        function test_clearComposition(): void {
            const page = typed("ab"), field = page.field;
            field.showClear = true;
            frame(field);
            verify(TestProbe.compose(field, "ni"));
            field.edits = 0;
            press(clearButton(field));
            compare(field.preeditText, "", "the composition is discarded");
            compare(field.text, "");
            compare(field.edits, 1);
            field.undo();
            compare(field.text, "ab");
        }
        // Fcitx answers a reset by committing the preedit synchronously. This drives
        // the product cancellation with that event, not a running input method.
        function test_clearWithCommitOnReset(): void {
            const page = typed("ab"), field = page.field;
            field.showClear = true;
            frame(field);
            verify(TestProbe.compose(field, "ni"));
            field.log = [];
            let resets = 0;
            verify(TestProbe.cancelComposition(field, () => {
                ++resets;
                verify(TestProbe.compose(field, "", field.preeditText));
            }));
            compare(resets, 1);
            compare(field.text, "ab", "the late commit does not reach the text");
            compare(field.log, [], "nor anyone watching edits");
            compare(field.preeditText, "");

            press(clearButton(field));
            compare(field.text, "");
            compare(field.log, ["edited "]);
            field.undo();
            compare(field.text, "ab", "one undo recovers the original text only");

            field.cursorPosition = field.length;
            verify(TestProbe.typeAscii(field, "c"));
            verify(TestProbe.compose(field, "ni"));
            verify(TestProbe.compose(field, "", "ni"));
            compare(field.text, "abcni", "later input arrives");
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, ["abcni"]);
        }
        function test_resetMovesFocus(): void {
            const page = typed("ab"), field = page.field;
            const other = create(plainField, {y: 200});
            verify(TestProbe.compose(field, "ni"));
            verify(TestProbe.cancelComposition(field, () => {
                verify(TestProbe.compose(field, "", field.preeditText));
                other.forceActiveFocus();
                verify(TestProbe.compose(other, "", "x"));
            }));
            compare(field.text, "ab");
            compare(field.preeditText, "");
            compare(other.text, "x", "another editor keeps its input");
            compare(other.activeFocus, true);
        }
        // The joined log shows the whole sequence in one failure message.
        function test_clearReplacedByOwner_data(): var {
            const rows = [];
            for (const during of ["changed", "edited"])
                for (const leave of ["enter", "blur"])
                    rows.push({tag: during + "-" + leave, during: during, leave: leave});
            return rows;
        }
        function test_clearReplacedByOwner(data: var): void {
            const page = typed("ab"), field = page.field;
            field.showClear = true;
            frame(field);
            const restore = () => {
                if (field.text === "")
                    field.text = "restored";
            };
            if (data.during === "changed")
                field.whenChanged = restore;
            else
                field.whenEdited = restore;
            field.log = [];
            press(clearButton(field));
            if (data.leave === "enter")
                verify(TestProbe.keyClick(field, Qt.Key_Return));
            else
                focusItem(page.apply);
            compare(field.log.join("|"), data.leave === "enter" ? "edited |finished|accepted" : "edited |finished",
                    "the user cleared the text; the replacement is the owner's");
            compare(field.text, "restored");
            compare(field.commits, []);
        }
        function test_clearCommittedByOwner(): void {
            const page = typed("ab"), field = page.field;
            field.showClear = true;
            frame(field);
            const results = [];
            field.whenChanged = () => results.push(field.commitEdit(true));
            field.log = [];
            press(clearButton(field));
            compare(field.log.join("|"), "edited |committed ", "the edit is known before the owner hears of the change");
            compare(results, [true]);
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, [""], "and is not published again");
        }
        function test_clearFollowedByOwnerEdit(): void {
            const page = typed("ab"), field = page.field;
            field.showClear = true;
            frame(field);
            field.whenChanged = () => {
                field.whenChanged = null;
                field.insert(0, "x");
            };
            field.log = [];
            press(clearButton(field));
            compare(field.log.join("|"), "edited |edited x", "each edit is reported once, in order");
            compare(field.commitEdit(true), true);
            compare(field.commits, ["x"]);
        }
        function test_programmaticClear(): void {
            const page = create(formPage, {}), field = page.field;
            field.showClear = true;
            field.text = "loaded";
            field.clear();
            compare(field.text, "");
            compare(field.log, [], "clear() from code is not an edit");
            compare(field.commitEdit(true), true);

            field.text = "loaded";
            frame(field);
            press(clearButton(field));
            compare(field.edits, 1);
            compare(field.commitEdit(true), true);
            field.text = "again";
            field.clear();
            compare(field.edits, 1, "nor is one after a user's Clear");
            compare(field.commitEdit(true), true);
            compare(field.commits, [""]);
        }
        function test_clearWithoutChange(): void {
            const page = create(formPage, {}), field = page.field;
            field.showClear = true;
            field.inputMask = "9-9";
            field.text = "1-2";
            field.edits = 0; // Qt reports setting a mask as an edit.
            frame(field);
            press(clearButton(field));
            compare(field.text, "-", "the mask keeps its separator");
            compare(field.edits, 1);
            press(clearButton(field));
            compare(field.edits, 1, "clearing an empty mask changes nothing");
            field.text = "3-4";
            compare(field.edits, 1, "and leaves nothing behind for the next text");
            compare(field.commitEdit(true), true);
            compare(field.commits, []);
        }
        // Qt emits textEdited when a mask rewrites the text, before inputMaskChanged.
        function test_maskIsNotAnEdit_data(): var {
            return [{tag: "declared-required", component: requiredMask, mask: "9-9"},
                    {tag: "declared-optional", component: optionalMask, mask: "0-0"},
                    {tag: "set-required", component: plainMask, mask: "9-9"},
                    {tag: "set-optional", component: plainMask, mask: "0-0"}];
        }
        function test_maskIsNotAnEdit(data: var): void {
            const field = create(data.component, {}), other = create(plainField, {y: 200});
            field.inputMask = data.mask;
            compare(field.text, "-");
            compare(field.acceptableInput, data.mask === "0-0");
            const states = [field.commitEdit(true)];
            focusItem(field);
            focusItem(other);
            states.push(field.commitEdit(true));
            field.inputMask = "";
            compare(field.text, "");
            states.push(field.commitEdit(true));
            focusItem(field);
            focusItem(other);
            compare(JSON.stringify([states, field.commits]), "[[true,true,true],[]]");
        }
        function test_commitDuringMaskChange(): void {
            const field = create(plainMask, {});
            const results = [];
            field.whenEdited = () => results.push(field.commitEdit(true));
            field.whenChanged = field.whenEdited;
            field.inputMask = "0-0";
            field.inputMask = "9-9;_";
            field.inputMask = "";
            verify(results.length >= 4, "the owner answered both mask rewrites");
            compare(JSON.stringify([results.every(result => result), field.commits]), "[true,[]]");
        }
        function test_typingWithMask(): void {
            const field = create(requiredMask, {}), other = create(plainField, {y: 200});
            focusItem(field);
            verify(TestProbe.typeAscii(field, "1"));
            compare(field.commitEdit(true), false, "an incomplete value waits");
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, []);
            verify(TestProbe.typeAscii(field, "2"));
            compare(field.text, "1-2");
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            focusItem(other);
            compare(field.commits, ["1-2"]);
        }
        function test_maskKeepsUserEdit_data(): var {
            // The second one pads the native text, so Qt reports a change of the same value.
            return [{tag: "same-text", mask: "99"}, {tag: "padded", mask: "900"}];
        }
        function test_maskKeepsUserEdit(data: var): void {
            const field = typed("12").field;
            field.inputMask = data.mask;
            compare(field.text, "12");
            compare(field.commitEdit(true), true);
            compare(field.commits, ["12"], "a mask that fits leaves the edit pending");
        }
        function test_maskReplacesUserEdit(): void {
            const field = typed("ab").field;
            const results = [];
            field.whenEdited = () => results.push(field.commitEdit(true));
            field.inputMask = "0-0";
            compare(field.text, "-");
            compare(JSON.stringify([results, field.commitEdit(true), field.commits]), "[[true],true,[]]");
        }
        function test_editDuringMaskChange_data(): var {
            // The first two rewrite the text; the last two change the mask alone.
            return [{tag: "edited", hook: "whenEdited", mask: "0-0", text: "3-2"},
                    {tag: "changed", hook: "whenChanged", mask: "0-0", text: "3-2"},
                    {tag: "cursor", hook: "whenMoved", mask: "00", text: "32"},
                    {tag: "mask", hook: "whenMasked", mask: "00", text: "32"}];
        }
        function test_editDuringMaskChange(data: var): void {
            const field = typed("12").field;
            compare(field.commitEdit(true), true);
            field[data.hook] = () => {
                field[data.hook] = null;
                field.insert(0, "3");
            };
            field.inputMask = data.mask;
            compare(field[data.hook], null, "the owner's handler ran");
            compare(field.text, data.text);
            compare(field.commitEdit(true), true);
            compare(field.commits, ["12", data.text], "the owner's native edit is published");
        }
        // A mask that fits the text is first noticed through one of these signals, ahead
        // of cursorPositionChanged and inputMaskChanged. Which one depends on the
        // selection, history and cursor the field had.
        function test_editBeforeMaskIsAnnounced_data(): var {
            const rows = [];
            for (const hook of ["whenSelected", "whenUndo", "whenRedo", "whenRectangle"]) {
                rows.push({tag: hook + "-fits", hook: hook, mask: "00", text: "32"});
                rows.push({tag: hook + "-rewrites", hook: hook, mask: "0-0", text: "3-2"});
            }
            return rows;
        }
        function test_editBeforeMaskIsAnnounced(data: var): void {
            const page = create(formPage, {}), field = page.field;
            focusItem(field);
            field.text = "12"; // Leaves no selection or history, and the cursor at the end.
            if (data.hook === "whenSelected") {
                field.selectAll();
                compare(field.selectedText, "12");
            } else if (data.hook === "whenUndo") {
                field.text = "";
                verify(TestProbe.typeAscii(field, "12"));
            } else if (data.hook === "whenRedo") {
                field.insert(2, "4");
                field.undo();
            }
            compare(field.text, "12");
            compare(field.canUndo, data.hook === "whenUndo");
            compare(field.canRedo, data.hook === "whenRedo");
            compare(field.cursorPosition, 2);
            compare(field.commitEdit(true), true, "the value is settled");
            field.commits = [];

            const order = [];
            field.whenMoved = () => order.push("whenMoved");
            field.whenMasked = () => order.push("whenMasked");
            field[data.hook] = () => {
                field[data.hook] = null;
                order.push(data.hook);
                field.insert(0, "3");
            };
            field.inputMask = data.mask;
            compare(order[0], data.hook, "the owner's handler ran first");
            verify(order.includes("whenMasked"));
            compare(field.text, data.text);
            compare(field.commitEdit(true), true);
            compare(JSON.stringify(field.commits), JSON.stringify([data.text]), "the owner's native edit is published");
            focusItem(page.apply);
            compare(field.commitEdit(true), true);
            compare(field.commits.length, 1, "once");
        }
        function test_clearRewrittenByValidator(): void {
            const page = create(formPage, {}), field = page.field;
            verify(TestProbe.rewriteEmptyAsZero(field));
            field.showClear = true;
            field.text = "42";
            frame(field);
            press(clearButton(field));
            compare(field.text, "0");
            compare(field.log.join("|"), "edited 0", "the validator's result is the one edit");
            compare(field.commitEdit(true), true);
            compare(field.commits, ["0"]);
            field.text = "7";
            compare(field.edits, 1);
        }
        // Clear selects the text first, and Qt reports that synchronously. A handler can
        // change the field there, so Clear may only remove the draft it was pressed for.
        function test_clearStopsWhenDraftChanges_data(): var {
            const ends = {
                replace: {text: "other", log: "finished"},
                rewrite: {text: "ab", log: "finished"},
                insert: {text: "xab", log: "edited xab|committed xab|finished"},
                leaveThenInsert: {text: "xab", log: "committed ab|finished|edited xab"},
                readOnly: {text: "ab", log: "committed ab|finished"},
                disable: {text: "ab", log: "committed ab|finished"},
                leave: {text: "ab", log: "committed ab|finished"}
            };
            const rows = [];
            const add = (stage, hook, actions) => {
                for (const action of actions)
                    rows.push({tag: stage + "-" + action, stage: stage, hook: hook, action: action,
                               text: ends[action].text, log: ends[action].log});
            };
            add("selection", "whenSelected", ["replace", "rewrite", "insert", "readOnly", "disable", "leave", "leaveThenInsert"]);
            add("cursor", "whenMoved", ["replace", "leave"]);
            add("composing", "whenComposed", ["replace", "leaveThenInsert"]);
            // No preedit is left, but Qt still ends the composition inside selectAll().
            add("composed", "whenComposed", ["replace"]);
            return rows;
        }
        function test_clearStopsWhenDraftChanges(data: var): void {
            const page = data.stage === "composed" ? create(formPage, {}) : typed("ab"), field = page.field;
            field.showClear = true;
            frame(field);
            if (data.stage === "cursor") {
                field.cursorPosition = 0;
            } else if (data.stage === "composing") {
                verify(TestProbe.compose(field, "ni"));
            } else if (data.stage === "composed") {
                focusItem(field);
                verify(TestProbe.compose(field, "", "ab"));
                compare(field.preeditText, "");
                compare(field.inputMethodComposing, true);
            }
            compare(field.text, "ab");
            frame(field);
            const actions = {
                replace: () => field.text = "other",
                rewrite: () => {
                    field.text = "other";
                    field.text = "ab";
                },
                insert: () => field.insert(0, "x"),
                leaveThenInsert: () => {
                    page.apply.forceActiveFocus();
                    field.insert(0, "x");
                },
                readOnly: () => field.readOnly = true,
                disable: () => field.enabled = false,
                leave: () => page.apply.forceActiveFocus()
            };
            field.log = [];
            field[data.hook] = () => {
                field[data.hook] = null;
                actions[data.action]();
            };
            press(clearButton(field));
            compare(field[data.hook], null, "the owner's handler ran");
            const left = field.text;
            focusItem(page.apply);
            compare(JSON.stringify([left, field.log.join("|")]), JSON.stringify([data.text, data.log]));
            compare(field.commitEdit(true), true);
            const settled = field.log.join("|");
            compare(settled, data.action === "leaveThenInsert" ? data.log + "|committed xab" : data.log,
                    "only an edit made after leaving was still waiting");
            field.text = "later";
            compare(field.log.join("|"), settled, "the stopped Clear does not claim a later text");
        }
        // Pressing Clear in an unfocused field first finishes the editor being left.
        function test_clearStopsWhenFocusingReplacesDraft(): void {
            const page = create(formPage, {}), field = page.field;
            const other = create(plainMask, {y: 200});
            field.showClear = true;
            field.text = "ab";
            frame(field);
            focusItem(other);
            verify(TestProbe.typeAscii(other, "x"));
            other.whenCommitted = () => field.text = "other";
            press(clearButton(field));
            compare(other.commits, ["x"]);
            compare(JSON.stringify([field.text, field.log]), '["other",[]]');
            focusItem(page.apply);
            compare(field.commits, []);
        }
        function test_clearStopsWhenFocusIsRefused(): void {
            const page = create(formPage, {}), field = page.field;
            field.showClear = true;
            field.text = "ab";
            frame(field);
            focusItem(page.apply);
            field.whenFocused = () => {
                field.whenFocused = null;
                page.apply.forceActiveFocus();
            };
            press(clearButton(field));
            compare(field.whenFocused, null, "the owner's handler ran");
            compare(page.apply.activeFocus, true);
            compare(field.text, "ab");
            compare(field.edits, 0, "no edit is left in a field that has no focus to lose");
            compare(field.commitEdit(true), true);
            compare(field.commits, []);
        }
        function test_clearInInactiveWindow(): void {
            const page = create(formPage, {}), field = page.field;
            field.showClear = true;
            field.text = "ab";
            frame(field);
            focusItem(page.apply);
            otherWindow.active = true;
            const other = otherWindow.item;
            verify(other !== null);
            tryVerify(() => TestProbe.exposed(other.host));
            verify(TestProbe.activateForInput(other.host));
            tryCompare(page.apply, "activeFocus", false);
            const clear = clearButton(field);
            verify(TestProbe.accessibleAction(clear, TestProbe.accessibleState(clear).pressAction));
            compare(field.text, "", "an accessible action needs no active window");
            compare(field.log.join("|"), "edited ");
            field.undo();
            compare(field.text, "ab");
            field.redo();
            other.close();
            verify(TestProbe.activateForInput(field));
            tryCompare(field, "activeFocus", true, 5000, "the window gives focus to the cleared field");
            focusItem(page.apply);
            compare(field.commits, [""]);
        }
        // Once the text is gone the edit is announced, so leaving publishes it once.
        function test_leaveWhenClearIsAnnounced_data(): var {
            return [{tag: "edited", hook: "whenEdited"}, {tag: "changed", hook: "whenChanged"}];
        }
        function test_leaveWhenClearIsAnnounced(data: var): void {
            const page = typed("ab"), field = page.field;
            field.showClear = true;
            frame(field);
            field.log = [];
            field[data.hook] = () => {
                field[data.hook] = null;
                page.apply.forceActiveFocus();
            };
            press(clearButton(field));
            compare(page.apply.activeFocus, true);
            compare(field.text, "");
            compare(field.log.join("|"), "edited |committed |finished");
            compare(field.commitEdit(true), true);
            compare(field.commits, [""]);
        }
        function test_clearInvalid(): void {
            const page = create(formPage, {}), field = page.field;
            field.validator = field.twoDigits;
            field.showClear = true;
            field.text = "42";
            frame(field);
            press(clearButton(field));
            compare(field.text, "");
            compare(field.commitEdit(true), false, "an empty number is a draft");
            field.undo();
            compare(field.commitEdit(true), true);
            compare(field.commits, ["42"]);
        }
        function test_clearUnavailable(): void {
            const page = create(formPage, {}), field = page.field;
            field.showClear = true;
            field.text = "kept";
            frame(field);
            const clear = clearButton(field), right = field.rightPadding;
            for (const property of ["readOnly", "enabled"]) {
                field[property] = !field[property];
                compare(clear.visible, false, property);
                press(clear);
                compare(field.text, "kept");
                compare(field.rightPadding, right, "the text area stays put");
                field[property] = !field[property];
                compare(clear.visible, true);
            }
            focusItem(field);
            verify(TestProbe.keyClick(field, Qt.Key_Tab));
            compare(page.apply.activeFocus, true, "Clear is not a tab stop");
        }

        function test_plainFieldUnchanged(): void {
            const field = create(plainField, {});
            compare(field.leftPadding, IA.Appearance.metrics.horizontalPadding);
            compare(field.rightPadding, IA.Appearance.metrics.horizontalPadding);
            const natural = [field.implicitWidth, field.implicitHeight];
            const full = create(laneField, {});
            compare(full.implicitHeight, natural[1], "the lanes do not make a field taller");
            verify(full.implicitWidth > natural[0]);
        }
        function test_lanes_data(): var {
            const rows = [];
            for (const scheme of ["light", "dark"])
                for (const rtl of [false, true])
                    for (const touch of [false, true])
                        rows.push({tag: scheme + (rtl ? "-rtl" : "-ltr") + (touch ? "-touch" : "-compact"),
                                   scheme: scheme, rtl: rtl, touch: touch});
            return rows;
        }
        function test_lanes(data: var): void {
            IA.Appearance.input = {scheme: data.scheme, density: data.touch ? "touch" : "compact",
                                   fontScale: data.touch ? 1.5 : 1};
            const field = create(laneField, {text: "x"});
            field.LayoutMirroring.enabled = data.rtl;
            field.LayoutMirroring.childrenInherit = true;
            frame(field);
            const clear = clearButton(field), icon = findChild(field, "iaFieldIcon") as Item,
                placeholder = findChild(field, "iaPlaceholder") as Text;
            const at = {icon: bounds(icon, field), clear: bounds(clear, field), action: bounds(field.action, field)};
            const order = [at.icon, Qt.rect(field.leftPadding, 0, field.width - field.leftPadding - field.rightPadding, 1),
                           at.clear, at.action];
            if (data.rtl)
                order.reverse();
            verify(order[0].left >= 0 && order[3].right <= field.width, "the lanes stay inside");
            for (let i = 1; i < order.length; ++i)
                verify(order[i].left >= order[i - 1].right - 0.5, "no overlap at " + i);
            for (const part of ["icon", "clear", "action"]) {
                fuzzyCompare(at[part].y + at[part].height / 2, field.height / 2, 1, part + " is centered");
                verify(at[part].top >= 0 && at[part].bottom <= field.height, part + " fits the height");
            }
            if (data.touch)
                verify(clear.width >= 44 && clear.height >= 44, "touch target");

            const area = Qt.rect(field.leftPadding, field.topPadding, field.width - field.leftPadding - field.rightPadding,
                                 field.height - field.topPadding - field.bottomPadding);
            compare(Qt.rect(placeholder.x, placeholder.y, placeholder.width, placeholder.height), area);
            field.text = "";
            frame(field);
            compare(field.width - field.leftPadding - field.rightPadding, area.width, "clearing does not move the text area");
            field.text = "a long value that does not fit between the lanes of this field ".repeat(3);
            for (const position of [0, field.length]) {
                field.cursorPosition = position;
                verify(field.cursorRectangle.x >= area.left - 1 && field.cursorRectangle.x <= area.right + 1,
                       "the cursor stays in the text area");
            }
        }
        function test_retainedWhileEditing(): void {
            const field = create(laneField, {});
            focusItem(field);
            verify(TestProbe.typeAscii(field, "secret"));
            field.select(1, 4);
            press(field.action);
            compare(field.echoMode, TextInput.Password);
            compare(field.activeFocus, true);
            compare(field.selectedText, "ecr", "a caller's action leaves the selection alone");
            compare(field.commits, [], "and does not finish the edit");
            press(field.action);

            field.cursorPosition = field.length;
            verify(TestProbe.compose(field, "ni"));
            for (const change of [{scheme: "dark"}, {scheme: "dark", fontScale: 1.5}, {}]) {
                IA.Appearance.input = change;
                field.width = field.width === 320 ? 240 : 320;
                field.showClear = !field.showClear;
                frame(field);
                compare(field.activeFocus, true);
                compare(field.preeditText, "ni");
                compare(field.text, "secret");
            }
            press(field.action);
            compare(field.echoMode, TextInput.Password);
            compare(field.preeditText, "ni", "revealing keeps the composition");
            press(field.action);
            press(field.insertion);
            compare(field.text, "secret%d");
            compare(field.preeditText, "ni", "so does inserting");
            compare(field.activeFocus, true);
            compare(field.commits, []);
            verify(TestProbe.compose(field, "", "ni"));
            field.insert(field.length, "!");
            verify(TestProbe.keyClick(field, Qt.Key_Return));
            compare(field.commits, ["secret%dni!"]);
        }
    }
}
