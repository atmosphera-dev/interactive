// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import QtTest
import InterActive
import InterActive.Foundation as IA
import InterActive.Tests

Item {
    id: scene
    width: 640
    height: 480

    // The application: it holds the key, and decides what a request does.
    component KeyedCombo: IAComboBox {
        property var ownerKey
        property var requests: []
        property var whenRequested: null
        x: 40
        y: 40
        width: 220
        keyed: true
        selectedKey: ownerKey
        placeholderText: "Choose one"
        textRole: "caption"
        valueRole: "token"
        Accessible.name: "Position"
        onKeyRequested: key => {
            requests = requests.concat([{key: key, dismissed: highlightedIndex === -1}]);
            if (whenRequested)
                whenRequested(key);
        }
    }
    Component {
        id: rowsComponent
        ListModel {
            ListElement { caption: "Alpha"; token: "a" }
            ListElement { caption: "Beta"; token: "b" }
            ListElement { caption: "Gamma"; token: "c" }
        }
    }
    Component { id: keyedComponent; KeyedCombo { } }
    Component { id: pageComponent; Loader { sourceComponent: keyedComponent } }
    Component { id: ordinaryComponent; IAComboBox { x: 40; y: 40; width: 220 } }
    Component { id: fieldComponent; IATextField { y: 300; placeholderText: "Reference" } }
    Component { id: fixtureComponent; KeyedModelFixture { } }
    SignalSpy { id: activated; signalName: "activated" }

    TestCase {
        id: tests
        name: "KeyedCombo"
        when: windowShown
        property KeyedCombo combo
        property ListModel rows

        function init(): void {
            IA.Appearance.input = {reducedMotion: true};
            failOnWarning(/.*(TypeError|ReferenceError|Binding loop|polish loop|Unable to assign).*/);
            rows = createTemporaryObject(rowsComponent, scene) as ListModel;
            verify(rows !== null);
            combo = createTemporaryObject(keyedComponent, scene, {model: rows, ownerKey: "a"}) as KeyedCombo;
            verify(combo !== null);
            activated.target = combo;
            activated.clear();
            ready(combo);
        }
        function cleanup(): void {
            activated.target = null;
            if (combo)
                combo.popup.close();
        }
        function ready(control: Item): void {
            verify(TestProbe.activateForInput(control));
            verify(TestProbe.move(scene, 600, 450));
            verify(TestProbe.render(control));
        }
        function label(control: Item): Text {
            const item = findChild(control, "iaComboLabel") as Text;
            verify(item !== null);
            return item;
        }
        function key(code: int): void {
            verify(TestProbe.keyClick(combo, code));
        }
        function open(control: IAComboBox, mode: int): ListView {
            control.popup.popupType = mode;
            verify(TestProbe.activateForInput(control));
            control.forceActiveFocus(Qt.TabFocusReason);
            if (TestProbe.isWayland())
                verify(TestProbe.nativeKeyClick(control, Qt.Key_Space));
            else
                verify(TestProbe.keyClick(control, Qt.Key_Space));
            tryCompare(control.popup, "opened", true);
            const list = control.popup.contentItem as ListView;
            tryVerify(() => TestProbe.exposed(list));
            verify(TestProbe.render(list));
            compare(TestProbe.hostWindow(list) === TestProbe.hostWindow(control), mode === T.Popup.Item);
            verify(TestProbe.inputHostReady(control));
            return list;
        }
        function row(list: ListView, index: int): IAItemDelegate {
            tryVerify(() => list.itemAtIndex(index) !== null);
            return list.itemAtIndex(index) as IAItemDelegate;
        }
        function clickRow(list: ListView, index: int): void {
            const item = row(list, index);
            verify(TestProbe.click(item, item.width / 2, item.height / 2));
        }
        function dismissed(): void {
            tryCompare(combo.popup, "visible", false);
        }
        // What the user sees as chosen. Index -1 is the placeholder.
        function shows(index: int, text: string): void {
            compare(combo.currentIndex, index);
            compare(label(combo).text, text);
        }
        function requested(keys: var): void {
            compare(combo.requests.length, keys.length);
            for (let i = 0; i < keys.length; ++i) {
                verify(combo.requests[i].key === keys[i], "request " + i + ": " + combo.requests[i].key);
                verify(combo.requests[i].dismissed, "request " + i + " follows dismissal");
            }
        }

        function test_refreshFollowsTheKey(): void {
            combo.ownerKey = "b";
            shows(1, "Beta");
            rows.insert(0, {caption: "First", token: "0th"});
            shows(2, "Beta");
            rows.move(2, 0, 1);
            shows(0, "Beta");
            rows.setProperty(0, "caption", "Beta renamed");
            shows(0, "Beta renamed");
            rows.setProperty(0, "token", "other");
            shows(-1, "Choose one");
            rows.setProperty(3, "token", "b");
            shows(3, "Gamma");
            rows.remove(3);
            shows(-1, "Choose one");
            rows.append({caption: "Beta again", token: "b"});
            shows(3, "Beta again");
            rows.clear();
            shows(-1, "Choose one");
            rows.append({caption: "Beta returned", token: "b"});
            shows(0, "Beta returned");
            compare(combo.ownerKey, "b");
            compare(combo.selectedKey, "b");
            requested([]);
            compare(activated.count, 0);
        }
        function test_replacementWithTheSameCount(): void {
            combo.ownerKey = "b";
            combo.model = [{caption: "B", token: "b"}, {caption: "C", token: "c"}, {caption: "D", token: "d"}];
            shows(0, "B");
            combo.model = [{caption: "X", token: "x"}, {caption: "Y", token: "y"}, {caption: "Z", token: "z"}];
            shows(-1, "Choose one");
            combo.model = [{caption: "X", token: "x"}, {caption: "Y", token: "y"}, {caption: "B", token: "b"}];
            shows(2, "B");
            requested([]);
        }
        function resettable(owner: string): KeyedModelFixture {
            const fixture = createTemporaryObject(fixtureComponent, scene) as KeyedModelFixture;
            verify(fixture !== null);
            fixture.replaceAll(["a", "b", "c"]);
            combo = createTemporaryObject(keyedComponent, scene, {model: fixture.model, textRole: "display",
                valueRole: "edit", ownerKey: owner, y: 200}) as KeyedCombo;
            verify(combo !== null);
            ready(combo);
            return fixture;
        }
        function test_resetWithTheSameCount(): void {
            const fixture = resettable("b");
            shows(1, "b");
            fixture.replaceAll(["b", "c", "d"]);
            shows(0, "b");
            fixture.replaceAll(["x", "y", "z"]);
            shows(-1, "Choose one");
            fixture.replaceAll(["x", "y", "b"]);
            shows(2, "b");
            requested([]);
        }
        function test_falsyKeys_data(): var {
            return [{tag: "empty", token: ""}, {tag: "false", token: false}, {tag: "zero", token: 0}];
        }
        function test_falsyKeys(data): void {
            const model = [{caption: "Any", token: data.token}, {caption: "Other", token: "other"}];
            combo.model = model;
            combo.ownerKey = data.token;
            shows(0, "Any");
            combo.ownerKey = undefined;
            shows(-1, "Choose one");
            combo.ownerKey = "other";
            shows(1, "Other");
            // Present from creation as well, not only after a change.
            const second = createTemporaryObject(keyedComponent, scene, {model: model, ownerKey: data.token, y: 200}) as KeyedCombo;
            compare(second.currentIndex, 0);
            compare(label(second).text, "Any");
            combo.whenRequested = key => { combo.ownerKey = key; };
            open(combo, T.Popup.Item);
            key(Qt.Key_Up);
            key(Qt.Key_Return);
            dismissed();
            requested([data.token]);
            shows(0, "Any");
        }
        function test_emptyCaptionIsNotMissing(): void {
            rows.append({caption: "", token: "blank"});
            combo.ownerKey = "blank";
            shows(3, "");
            combo.ownerKey = "gone";
            shows(-1, "Choose one");
        }
        function test_missingFromCreation_data(): var {
            return [{tag: "undefined", owner: undefined}, {tag: "null", owner: null}, {tag: "absent", owner: "gone"}];
        }
        function test_missingFromCreation(data): void {
            const second = createTemporaryObject(keyedComponent, scene, {model: rows, ownerKey: data.owner, y: 200}) as KeyedCombo;
            compare(second.currentIndex, -1);
            compare(label(second).text, "Choose one");
            compare(second.requests.length, 0);
        }
        function test_emptyModelRequestsNothing_data(): var {
            return [{tag: "undefined", owner: undefined}, {tag: "absent", owner: "a"}];
        }
        function test_emptyModelRequestsNothing(data): void {
            rows.clear();
            combo.ownerKey = data.owner;
            combo.forceActiveFocus(Qt.TabFocusReason);
            for (const code of [Qt.Key_Home, Qt.Key_End, Qt.Key_Down, Qt.Key_Up]) {
                key(code);
                shows(-1, "Choose one");
            }
            open(combo, T.Popup.Item);
            key(Qt.Key_Return);
            dismissed();
            requested([]);
            rows.append({caption: "Alpha", token: "a"});
            shows(data.owner === "a" ? 0 : -1, data.owner === "a" ? "Alpha" : "Choose one");
            requested([]);
        }
        function test_placeholderLooksLikeOne(): void {
            const reference = createTemporaryObject(fieldComponent, scene) as IATextField;
            const chosen = label(combo).color;
            combo.ownerKey = "gone";
            compare(label(combo).color, reference.placeholderTextColor);
            combo.ownerKey = "a";
            compare(label(combo).color, chosen);
        }
        function test_closedKeyboard(): void {
            combo.forceActiveFocus(Qt.TabFocusReason);
            // Refused twice: each proposal starts from what the owner holds.
            key(Qt.Key_Down);
            shows(0, "Alpha");
            key(Qt.Key_Down);
            shows(0, "Alpha");
            requested(["b", "b"]);
            // A late answer still arrives through the owner's binding.
            combo.ownerKey = "b";
            shows(1, "Beta");
            combo.whenRequested = key => { combo.ownerKey = key; };
            key(Qt.Key_Down);
            shows(2, "Gamma");
            // Corrected by the owner.
            combo.whenRequested = () => { combo.ownerKey = "a"; };
            key(Qt.Key_Up);
            shows(0, "Alpha");
            requested(["b", "b", "c", "b"]);
            compare(combo.popup.visible, false);
        }
        function test_popup_data(): var {
            const cases = [];
            for (const mode of [T.Popup.Item, T.Popup.Window])
                for (const pointer of [false, true])
                    cases.push({tag: (mode === T.Popup.Item ? "item" : "window") + (pointer ? "-pointer" : "-keyboard"),
                        mode: mode, pointer: pointer});
            return cases;
        }
        function choose(data: var, index: int): ListView {
            const list = open(combo, data.mode);
            if (data.pointer) {
                clickRow(list, index);
            } else {
                while (combo.highlightedIndex < index) {
                    const before = combo.highlightedIndex;
                    key(Qt.Key_Down);
                    compare(combo.highlightedIndex, before + 1);
                }
                key(Qt.Key_Return);
            }
            dismissed();
            return list;
        }
        function test_popup(data): void {
            choose(data, 1);
            shows(0, "Alpha");
            choose(data, 1);
            shows(0, "Alpha");
            requested(["b", "b"]);
            combo.ownerKey = "b";
            shows(1, "Beta");
            // Choosing the current row again is a request too.
            choose(data, 1);
            requested(["b", "b", "b"]);
            // The handler may replace every row.
            combo.whenRequested = key => {
                combo.model = [{caption: "New", token: "new"}, {caption: "Chosen", token: key}];
                combo.ownerKey = key;
            };
            choose(data, 2);
            shows(1, "Chosen");
            requested(["b", "b", "b", "c"]);
            // The mark follows the owner, whatever is highlighted.
            const list = open(combo, data.mode);
            compare(row(list, 1).selectionMark, true);
            key(Qt.Key_Up);
            compare(combo.highlightedIndex, 0);
            compare(row(list, 0).selectionMark, false);
            compare(row(list, 1).selectionMark, true);
            key(Qt.Key_Escape);
            dismissed();
            shows(1, "Chosen");
            requested(["b", "b", "b", "c"]);
        }
        function test_handlerMayDiscardTheControl(): void {
            activated.target = null;
            combo.destroy();
            tryVerify(() => !combo);
            const page = createTemporaryObject(pageComponent, scene) as Loader;
            combo = page.item as KeyedCombo;
            combo.model = rows;
            combo.ownerKey = "a";
            const received = [];
            combo.whenRequested = key => {
                received.push(key);
                page.active = false;
            };
            ready(combo);
            open(combo, T.Popup.Item);
            key(Qt.Key_Down);
            key(Qt.Key_Return);
            tryVerify(() => page.item === null);
            compare(received, ["b"]);
            tryVerify(() => !combo);
        }
        function test_dismissalRequestsNothing(): void {
            open(combo, T.Popup.Item);
            key(Qt.Key_Down);
            key(Qt.Key_Escape);
            dismissed();
            open(combo, T.Popup.Item);
            key(Qt.Key_Down);
            combo.popup.close();
            dismissed();
            // An owner change while open moves the choice, not the highlight.
            const list = open(combo, T.Popup.Item);
            key(Qt.Key_Down);
            combo.ownerKey = "c";
            shows(2, "Gamma");
            compare(combo.popup.visible, true);
            compare(combo.highlightedIndex, 1);
            compare(row(list, 2).selectionMark, true);
            key(Qt.Key_Escape);
            dismissed();
            shows(2, "Gamma");
            requested([]);
        }
        function test_refreshUnderTheHighlight_data(): var {
            const changes = [
                {name: "removed", stays: false, apply: () => rows.remove(1)},
                {name: "inserted", stays: false, apply: () => rows.insert(0, {caption: "New", token: "n"})},
                {name: "moved", stays: false, apply: () => rows.move(1, 2, 1)},
                {name: "rekeyed", stays: false, apply: () => rows.setProperty(1, "token", "n")},
                {name: "cleared", stays: false, apply: () => rows.clear()},
                {name: "array", stays: false, apply: () => {
                    combo.model = [{caption: "Alpha", token: "a"}, {caption: "New", token: "n"}, {caption: "Gamma", token: "c"}];
                }},
                {name: "caption", stays: true, apply: () => rows.setProperty(1, "caption", "Renamed")},
                {name: "captionArray", stays: true, apply: () => {
                    combo.model = [{caption: "Alpha", token: "a"}, {caption: "Renamed", token: "b"}, {caption: "Gamma", token: "c"}];
                }},
                {name: "elsewhere", stays: true, apply: () => rows.append({caption: "New", token: "n"})}
            ];
            const cases = [];
            for (const change of changes)
                for (const pointer of [false, true])
                    cases.push({tag: change.name + (pointer ? "-pointer" : "-keyboard"),
                        pointer: pointer, stays: change.stays, apply: change.apply});
            return cases;
        }
        function test_refreshUnderTheHighlight(data): void {
            const list = open(combo, T.Popup.Item);
            if (data.pointer) {
                const item = row(list, 1);
                verify(TestProbe.move(item, item.width / 2, item.height / 2));
                tryCompare(combo, "highlightedIndex", 1);
            } else {
                key(Qt.Key_Down);
                compare(combo.highlightedIndex, 1);
            }
            data.apply();
            requested([]);
            compare(combo.popup.visible, data.stays);
            if (data.stays) {
                compare(combo.highlightedIndex, 1);
                key(Qt.Key_Return);
                dismissed();
                requested(["b"]);
            } else {
                // Return no longer has a row to choose.
                key(Qt.Key_Return);
                compare(combo.popup.visible, false);
                requested([]);
            }
            compare(combo.ownerKey, "a");
        }
        function test_resetUnderTheHighlight(): void {
            const fixture = resettable("a");
            open(combo, T.Popup.Item);
            key(Qt.Key_Down);
            fixture.replaceAll(["c", "b", "a"]);
            compare(combo.popup.visible, true);
            shows(2, "a");
            fixture.replaceAll(["a", "n", "c"]);
            compare(combo.popup.visible, false);
            shows(0, "a");
            open(combo, T.Popup.Item);
            key(Qt.Key_End);
            compare(combo.highlightedIndex, 2);
            fixture.replaceAll(["a"]);
            compare(combo.popup.visible, false);
            requested([]);
        }
        function test_refreshUnderAPress(): void {
            const list = open(combo, T.Popup.Item);
            const item = row(list, 1);
            const point = item.mapToItem(scene, item.width / 2, item.height / 2);
            verify(TestProbe.move(item, item.width / 2, item.height / 2));
            tryCompare(combo, "highlightedIndex", 1);
            verify(TestProbe.press(item, item.width / 2, item.height / 2));
            rows.setProperty(1, "token", "n");
            compare(combo.popup.visible, false);
            verify(TestProbe.release(scene, point.x, point.y));
            requested([]);
            compare(activated.count, 0);
            shows(0, "Alpha");
        }
        function test_dismissedPress_data(): var {
            const cases = [];
            for (const touch of [false, true])
                for (const missing of [false, true])
                    for (const refresh of [false, true])
                        cases.push({tag: (touch ? "touch" : "mouse") + (missing ? "-missing" : "-chosen")
                                + (refresh ? "-refresh" : "-escape"),
                            touch: touch, missing: missing, refresh: refresh});
            return cases;
        }
        function test_dismissedPress(data): void {
            combo.ownerKey = data.missing ? "gone" : "a";
            const list = open(combo, T.Popup.Item);
            const item = row(list, 1);
            const x = item.width / 2, y = item.height / 2;
            const point = item.mapToItem(scene, x, y);
            if (data.touch) {
                verify(TestProbe.touch(item, "press", x, y));
            } else {
                verify(TestProbe.move(item, x, y));
                tryCompare(combo, "highlightedIndex", 1);
                verify(TestProbe.press(item, x, y));
            }
            compare(item.pressed, true);
            if (data.refresh)
                rows.setProperty(1, "token", "n");
            else
                key(Qt.Key_Escape);
            dismissed();
            verify(data.touch ? TestProbe.touch(scene, "release", point.x, point.y)
                              : TestProbe.release(scene, point.x, point.y));
            requested([]);
            compare(activated.count, 0);
            compare(combo.highlightedIndex, -1);
            shows(data.missing ? -1 : 0, data.missing ? "Choose one" : "Alpha");
            compare(combo.ownerKey, data.missing ? "gone" : "a");
            // The next choice is a new one, and the rows accept it.
            const reopened = open(combo, T.Popup.Item);
            compare(reopened.enabled, true);
            const next = row(reopened, 2);
            if (data.touch) {
                verify(TestProbe.touch(next, "press", next.width / 2, next.height / 2));
                verify(TestProbe.touch(next, "release", next.width / 2, next.height / 2));
            } else {
                clickRow(reopened, 2);
            }
            dismissed();
            requested(["c"]);
            compare(activated.count, 1);
        }
        function test_applicationCaption(): void {
            combo.displayText = "At the top";
            shows(0, "At the top");
            combo.displayText = undefined;
            shows(0, "Alpha");
        }
        function test_ordinaryComboIsUnchanged(): void {
            const ordinary = createTemporaryObject(ordinaryComponent, scene,
                {model: rows, textRole: "caption", valueRole: "token", y: 200}) as IAComboBox;
            ordinary.placeholderText = "Unused";
            let requests = 0;
            ordinary.keyRequested.connect(() => ++requests);
            compare(ordinary.currentIndex, 0);
            ordinary.currentIndex = -1;
            compare(label(ordinary).text, "");
            ordinary.currentIndex = 0;
            const list = open(ordinary, T.Popup.Item);
            verify(TestProbe.keyClick(ordinary, Qt.Key_Down));
            compare(ordinary.highlightedIndex, 1);
            rows.setProperty(1, "token", "n");
            compare(ordinary.popup.visible, true);
            clickRow(list, 1);
            tryCompare(ordinary.popup, "visible", false);
            compare(ordinary.currentIndex, 1);
            compare(ordinary.currentValue, "n");
            compare(requests, 0);
        }
        function test_editableStaysNative(): void {
            const editable = createTemporaryObject(ordinaryComponent, scene,
                {model: ["Daily", "Weekly"], editable: true, keyed: true, selectedKey: "Weekly", y: 200}) as IAComboBox;
            let requests = 0;
            editable.keyRequested.connect(() => ++requests);
            compare(editable.currentIndex, 0);
            compare(editable.editText, "Daily");
            ready(editable);
            editable.forceActiveFocus(Qt.TabFocusReason);
            editable.selectAll();
            verify(TestProbe.typeAscii(editable.contentItem, "Weekly"));
            verify(TestProbe.keyClick(editable.contentItem, Qt.Key_Return));
            compare(editable.currentIndex, 1);
            compare(requests, 0);
        }
    }
}
