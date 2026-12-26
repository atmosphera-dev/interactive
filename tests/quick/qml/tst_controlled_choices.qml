// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import QtTest
import InterActive
import InterActive.Foundation as IA
import InterActive.Tests

Item {
    id: scene
    width: 480
    height: 320

    // The application side: it owns the value and decides how to answer.
    component Owner: QtObject {
        property var value: false
        property string policy: "accept"
        property var requests: []
        function ask(proposal: var): void {
            requests.push(proposal);
            if (policy === "accept") {
                value = proposal;
            } else if (policy === "correct") {
                const before = value;
                value = proposal;
                value = before;
            }
        }
    }
    Component {
        id: switchComponent
        IASwitch {
            readonly property Owner owner: Owner {}
            property bool rtl: false
            LayoutMirroring.enabled: rtl
            x: 40
            y: 40
            text: "Always on top"
            controlled: true
            checked: owner.value
            onCheckedRequested: value => owner.ask(value)
        }
    }
    Component {
        id: checkComponent
        IACheckBox {
            readonly property Owner owner: Owner {}
            x: 40
            y: 40
            text: "Show previews"
            controlled: true
            checked: owner.value
            onCheckedRequested: value => owner.ask(value)
            onCheckStateRequested: owner.ask("unexpected")
        }
    }
    Component {
        id: tristateComponent
        IACheckBox {
            readonly property Owner owner: Owner { value: Qt.Unchecked }
            x: 40
            y: 40
            text: "All collections"
            controlled: true
            tristate: true
            checkState: owner.value
            onCheckStateRequested: state => owner.ask(state)
            onCheckedRequested: owner.ask("unexpected")
        }
    }
    Component {
        id: radioComponent
        Column {
            id: radios
            readonly property Owner owner: Owner { value: "daily" }
            property bool grouped: false
            readonly property IARadioButton daily: dailyButton
            readonly property IARadioButton weekly: weeklyButton
            readonly property T.ButtonGroup group: T.ButtonGroup {}
            x: 40
            y: 40
            IARadioButton {
                id: dailyButton
                text: "Daily"
                controlled: true
                T.ButtonGroup.group: radios.grouped ? radios.group : null
                checked: radios.owner.value === "daily"
                onCheckedRequested: value => radios.owner.ask(value ? "daily" : "none")
            }
            IARadioButton {
                id: weeklyButton
                text: "Weekly"
                controlled: true
                T.ButtonGroup.group: radios.grouped ? radios.group : null
                checked: radios.owner.value === "weekly"
                onCheckedRequested: value => radios.owner.ask(value ? "weekly" : "none")
            }
        }
    }
    Component { id: plainSwitch; IASwitch { x: 40; y: 40; text: "Plain"; property int strays: 0; onCheckedRequested: ++strays } }
    Component { id: plainCheck; IACheckBox { x: 40; y: 40; text: "Plain"; property int strays: 0; onCheckedRequested: ++strays; onCheckStateRequested: ++strays } }
    Component { id: plainRadio; IARadioButton { x: 40; y: 40; text: "Plain"; property int strays: 0; onCheckedRequested: ++strays } }
    Component { id: spyComponent; SignalSpy {} }

    TestCase {
        name: "ControlledChoices"
        when: windowShown

        function init(): void {
            failOnWarning(/.*(Binding loop|TypeError|ReferenceError|Unable to assign).*/);
        }
        function cleanup(): void {
            TestProbe.move(scene, 1, scene.height - 1);
            IA.Appearance.input = {};
        }
        function create(component: Component, properties: var): var {
            const item = createTemporaryObject(component, scene, properties);
            verify(item !== null);
            verify(TestProbe.render(item));
            return item;
        }
        function spy(target: var, signalName: string): SignalSpy {
            return createTemporaryObject(spyComponent, scene, {target: target, signalName: signalName});
        }
        // Each native way to activate a control once.
        function activate(control: T.AbstractButton, how: string): void {
            if (how === "pointer") {
                verify(TestProbe.click(control, control.width / 2, control.height / 2));
            } else if (how === "touch") {
                verify(TestProbe.touch(control, "press", control.width / 2, control.height / 2));
                verify(TestProbe.touch(control, "release", control.width / 2, control.height / 2));
            } else if (how === "space") {
                verify(TestProbe.activateForInput(control));
                control.forceActiveFocus(Qt.TabFocusReason);
                tryCompare(control, "activeFocus", true);
                verify(TestProbe.nativeKeyHostReady(control));
                verify(TestProbe.nativeKeyClick(control, Qt.Key_Space));
            } else {
                const state = TestProbe.accessibleState(control);
                verify(TestProbe.accessibleAction(control, how === "toggle" ? state.toggleAction : state.pressAction));
            }
        }
        function ways(): var {
            return ["pointer", "touch", "space", "press", "toggle"].map(how => ({tag: how, how: how}));
        }
        function shows(control: T.AbstractButton, checked: bool, label: string): void {
            compare(control.checked, checked, label);
            compare((control.indicator as IA.ChoiceIndicator).selected, checked, label + ": indicator");
            compare(TestProbe.accessibleState(control).checked, checked, label + ": accessible state");
        }
        // Where the thumb is drawn: 0 is off and 1 is on, in either direction.
        function thumbPosition(toggle: IASwitch): real {
            const indicator = toggle.indicator, thumb = findChild(indicator, "iaThumb");
            verify(thumb !== null);
            const start = (indicator.height - thumb.height) / 2;
            const visual = (thumb.mapToItem(indicator, 0, 0).x - start) / (indicator.width - indicator.height);
            return toggle.mirrored ? 1 - visual : visual;
        }
        function settled(toggle: IASwitch, checked: bool, label: string): void {
            shows(toggle, checked, label);
            fuzzyCompare(thumbPosition(toggle), checked ? 1 : 0, 0.01, label + ": thumb");
        }
        // One step of a mouse or touch drag at a logical position on the track.
        function drag(toggle: IASwitch, touch: bool, phase: string, position: real): void {
            const indicator = toggle.indicator;
            const x = indicator.width * (toggle.mirrored ? 1 - position : position), y = indicator.height / 2;
            verify(touch ? TestProbe.touch(indicator, phase, x, y)
                : phase === "press" ? TestProbe.press(indicator, x, y)
                : phase === "move" ? TestProbe.move(indicator, x, y) : TestProbe.release(indicator, x, y));
            if (phase === "move") {
                // Qt Quick delivers a touch move with the next frame, and merges it with later ones.
                const expected = Math.max(0, Math.min(1, position));
                tryVerify(() => ChoiceDrag.held(toggle) && Math.abs(toggle.position - expected) <= 0.05, 5000,
                    "the switch received the drag");
            }
        }
        // Presses, runs the steps, then releases at `end`, also when a step fails.
        function hold(toggle: IASwitch, touch: bool, start: real, end: real, steps: var): void {
            drag(toggle, touch, "press", start);
            try {
                steps();
            } finally {
                drag(toggle, touch, "release", end);
            }
        }

        function test_binary_data(): var { return ways(); }
        function test_binary(data: var): void {
            for (const component of [switchComponent, checkComponent]) {
                const control = create(component, {}), owner = control.owner;
                const changed = spy(control, "checkedChanged"), clicked = spy(control, "clicked"),
                    toggled = spy(control, "toggled");
                for (const policy of ["refuse", "correct", "later"]) {
                    owner.policy = policy;
                    owner.requests = [];
                    changed.clear();
                    clicked.clear();
                    activate(control, data.how);
                    compare(owner.requests, [true], policy + " asks once");
                    shows(control, false, policy);
                    compare(clicked.count, 1, "native click remains");
                    if (policy !== "correct")
                        compare(changed.count, 0, policy + " never shows the proposal");
                    activate(control, data.how);
                    compare(owner.requests, [true, true], policy + " can be asked again");
                    shows(control, false, policy + " again");
                }
                owner.value = true;
                shows(control, true, "a late answer reaches the control");
                compare(owner.requests.length, 2, "the owner's change is not a request");

                owner.policy = "accept";
                owner.requests = [];
                activate(control, data.how);
                shows(control, false, "accepted off");
                activate(control, data.how);
                shows(control, true, "accepted on");
                compare(owner.requests, [false, true]);
                compare(toggled.count, 0, "Qt itself never toggles a controlled choice");

                control.enabled = false;
                if (data.how === "pointer" || data.how === "touch")
                    activate(control, data.how);
                compare(owner.requests.length, 2, "a disabled control does not ask");
                control.destroy();
                wait(0);
            }
        }
        function test_tristate_data(): var { return ways(); }
        function test_tristate(data: var): void {
            const box = create(tristateComponent, {}), owner = box.owner, indicator = box.indicator;
            function showsState(state: int, label: string): void {
                compare(box.checkState, state, label);
                shows(box, state === Qt.Checked, label);
                compare(indicator.partial, state === Qt.PartiallyChecked, label + ": mark");
                compare(box.Accessible.checkStateMixed, state === Qt.PartiallyChecked, label + ": mixed");
            }
            function shows(control: IACheckBox, checked: bool, label: string): void {
                compare(control.checked, checked, label);
                compare(TestProbe.accessibleState(control).checked, checked, label + ": accessible state");
            }
            for (const state of [Qt.PartiallyChecked, Qt.Checked, Qt.Unchecked]) {
                activate(box, data.how);
                showsState(state, "accepted " + state);
            }
            compare(owner.requests, [Qt.PartiallyChecked, Qt.Checked, Qt.Unchecked], "the native cycle");

            for (const state of [Qt.Unchecked, Qt.PartiallyChecked, Qt.Checked]) {
                owner.value = state;
                owner.requests = [];
                for (const policy of ["refuse", "correct"]) {
                    owner.policy = policy;
                    activate(box, data.how);
                    showsState(state, policy + " " + state);
                }
                compare(owner.requests, [(state + 1) % 3, (state + 1) % 3]);
            }
        }
        function test_radio_data(): var {
            const rows = [];
            for (const grouped of [false, true])
                for (const way of ways())
                    rows.push({tag: (grouped ? "group-" : "siblings-") + way.tag, grouped: grouped, how: way.how});
            return rows;
        }
        function test_radio(data: var): void {
            const page = create(radioComponent, {grouped: data.grouped}), owner = page.owner;
            const daily = spy(page.daily, "checkedChanged"), weekly = spy(page.weekly, "checkedChanged");
            for (const policy of ["refuse", "later"]) {
                owner.policy = policy;
                owner.requests = [];
                activate(page.weekly, data.how);
                compare(owner.requests, ["weekly"], policy);
                shows(page.daily, true, policy + ": selected radio");
                shows(page.weekly, false, policy + ": proposed radio");
                compare(daily.count, 0, "the selected radio is never unchecked by a proposal");
                compare(weekly.count, 0);
            }
            owner.value = "weekly";
            shows(page.daily, false, "late");
            shows(page.weekly, true, "late");

            owner.policy = "accept";
            owner.requests = [];
            activate(page.weekly, data.how);
            compare(owner.requests, [], "a selected radio does not ask again");
            shows(page.weekly, true, "selected");
            activate(page.daily, data.how);
            compare(owner.requests, ["daily"]);
            shows(page.daily, true, "accepted");
            shows(page.weekly, false, "accepted");
            if (data.grouped)
                compare(page.group.checkedButton, page.daily);

            owner.policy = "correct";
            activate(page.weekly, data.how);
            shows(page.daily, true, "corrected");
            shows(page.weekly, false, "corrected");
            page.daily.autoExclusive = false;
            if (!data.grouped) {
                owner.requests = [];
                activate(page.daily, data.how);
                compare(owner.requests, ["none"], "an independent radio can be turned off");
            }
        }
        function test_switchDrag_data(): var {
            const rows = [];
            for (const touch of [false, true])
                for (const rtl of [false, true])
                    for (const from of [false, true])
                        rows.push({tag: (touch ? "touch" : "mouse") + (rtl ? "-rtl" : "-ltr") + (from ? "-on" : "-off"),
                                   touch: touch, rtl: rtl, from: from});
            return rows;
        }
        function test_switchDrag(data: var): void {
            const toggle = create(switchComponent, {rtl: data.rtl}), owner = toggle.owner;
            const changed = spy(toggle, "checkedChanged");
            const near = data.from ? 0.8 : 0.2, far = 1 - near, outside = data.from ? -0.6 : 1.6;
            owner.value = data.from;
            compare(toggle.mirrored, data.rtl);
            settled(toggle, data.from, "start");
            changed.clear();

            // Refuse twice: the second drag starts from the owner's end again.
            for (const policy of ["refuse", "later"]) {
                owner.policy = policy;
                owner.requests = [];
                hold(toggle, data.touch, near, far, () => {
                    settled(toggle, data.from, policy + " press");
                    drag(toggle, data.touch, "move", far);
                    fuzzyCompare(thumbPosition(toggle), far, 0.05, "the thumb follows the drag");
                    compare(toggle.checked, data.from);
                    compare(owner.requests, [], "moving does not ask");
                });
                compare(owner.requests, [!data.from], policy + " asks once on release");
                settled(toggle, data.from, policy);
                compare(changed.count, 0);
            }

            owner.requests = [];
            hold(toggle, data.touch, near, near, () => {
                drag(toggle, data.touch, "move", far);
                drag(toggle, data.touch, "move", near);
            });
            compare(owner.requests, [], "returning to the start asks for nothing");
            settled(toggle, data.from, "returned");

            owner.policy = "accept";
            hold(toggle, data.touch, near, outside, () => {
                drag(toggle, data.touch, "move", far);
                drag(toggle, data.touch, "move", outside);
                fuzzyCompare(thumbPosition(toggle), data.from ? 0 : 1, 0.01, "the thumb stops at the end");
            });
            compare(owner.requests, [!data.from], "a drag can end outside");
            settled(toggle, !data.from, "accepted");
        }
        function test_canceledDrag_data(): var {
            return [{tag: "mouse", touch: false}, {tag: "touch", touch: true}];
        }
        function test_canceledDrag(data: var): void {
            const toggle = create(switchComponent, {}), owner = toggle.owner;
            const canceled = spy(toggle, "canceled");
            hold(toggle, data.touch, 0.2, 0.9, () => {
                compare(ChoiceDrag.held(toggle), false, "a press is not a drag");
                drag(toggle, data.touch, "move", 0.9);
                compare(ChoiceDrag.held(toggle), true);
                if (data.touch) {
                    drag(toggle, true, "cancel", 0.9);
                } else {
                    toggle.enabled = false;
                    toggle.enabled = true;
                }
                tryCompare(canceled, "count", 1);
                compare(ChoiceDrag.held(toggle), false, "no drag is left for the next tap");
                settled(toggle, false, "canceled");
            });
            compare(owner.requests, [], "a canceled drag asks for nothing");
            settled(toggle, false, "released");

            owner.policy = "refuse";
            activate(toggle, data.touch ? "touch" : "pointer");
            compare(owner.requests, [true]);
            settled(toggle, false, "tap");
            owner.policy = "accept";
            activate(toggle, "space");
            compare(owner.requests, [true, true]);
            settled(toggle, true, "Space");
            activate(toggle, "space");
            compare(owner.requests, [true, true, false], "Space toggles by the owner's value, not the old drag");
            settled(toggle, false, "Space again");
        }
        function test_choiceDrag(): void {
            const toggle = create(plainSwitch, {});
            compare(ChoiceDrag.held(null), false);
            compare(ChoiceDrag.release(null), false);
            compare(ChoiceDrag.release(toggle), false, "nothing to release");
            hold(toggle, false, 0.2, 0.9, () => {
                drag(toggle, false, "move", 0.9);
                compare(ChoiceDrag.held(toggle), true);
                compare(ChoiceDrag.release(toggle), true);
                compare(ChoiceDrag.held(toggle), false);
                compare(ChoiceDrag.release(toggle), false);
            });
        }
        function test_externalValues(): void {
            const toggle = create(switchComponent, {}), owner = toggle.owner;
            for (const value of [true, false, true]) {
                owner.value = value;
                settled(toggle, value, "owner " + value);
            }
            // The owner can change its mind while the thumb is held.
            hold(toggle, false, 0.8, 0.1, () => {
                drag(toggle, false, "move", 0.1);
                owner.value = false;
            });
            compare(owner.requests, [], "already what the drag would ask for");
            settled(toggle, false, "changed during a drag");
        }
        function test_accessibleIdentity(): void {
            const toggle = create(switchComponent, {}), radio = create(radioComponent, {}).daily;
            const roles = [[toggle, Accessible.CheckBox], [radio, Accessible.RadioButton]];
            for (const [control, role] of roles) {
                compare(control.checkable, false, "Qt does not toggle it");
                // Qt writes its own checkable input whenever accessibility starts.
                for (let pass = 0; pass < 2; ++pass) {
                    const state = TestProbe.accessibleState(control);
                    compare(state.role, role);
                    compare(state.checkable, true);
                    verify(state.actions.includes(state.toggleAction));
                    control.Accessible.checkable = false;
                }
            }
            toggle.controlled = false;
            compare(toggle.checkable, true, "native behavior returns");
            compare(TestProbe.accessibleState(toggle).checkable, true);
        }
        function test_nativeDefaults(): void {
            for (const component of [plainSwitch, plainCheck, plainRadio]) {
                const control = create(component, {}), toggled = spy(control, "toggled");
                compare(control.controlled, false);
                compare(control.checkable, true);
                activate(control, "pointer");
                shows(control, true, "native click");
                compare(toggled.count, 1);
                if (component !== plainRadio) {
                    activate(control, "space");
                    shows(control, false, "native Space");
                }
                compare(control.strays, 0, "a native choice makes no requests");
                control.destroy();
                wait(0);
            }
            const toggle = create(plainSwitch, {}), changed = spy(toggle, "checkedChanged");
            hold(toggle, false, 0.2, 0.7, () => {
                drag(toggle, false, "move", 0.7);
                fuzzyCompare(thumbPosition(toggle), toggle.visualPosition, 0.01);
            });
            settled(toggle, true, "native drag");
            compare(toggle.position, 1);
            compare(changed.count, 1);

            const box = create(plainCheck, {tristate: true, y: 120});
            for (const state of [Qt.PartiallyChecked, Qt.Checked, Qt.Unchecked]) {
                activate(box, "pointer");
                compare(box.checkState, state);
            }
            const push = create(plainSwitch, {checkable: false, y: 200});
            compare(TestProbe.accessibleState(push).role, Accessible.Button, "an explicit checkable: false stays native");
            for (const control of [toggle, box, push])
                compare(control.strays, 0, "a native choice makes no requests");
        }
    }
}
