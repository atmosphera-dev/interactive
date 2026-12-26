// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtTest
import InterActive
import InterActive.Components
import InterActive.Foundation as IA
import InterActive.Tests

Item {
    id: scene
    width: 640
    height: 600

    // The fixture owns the value, as an application would. `policy` decides
    // whether a reset request is applied, refused, or answered later.
    component AlertsRow: IASettingsRow {
        id: alerts
        property bool value: true
        property string policy: "accept"
        property int requests: 0
        readonly property Item editor: toggle
        width: 540
        label: "Always on top"
        description: "Display above fullscreen windows and other layers."
        modified: !value
        showReset: true
        defaultText: "Default: on"
        focusTarget: toggle
        onResetRequested: {
            ++requests;
            if (policy === "accept")
                value = true;
        }
        IASwitch {
            id: toggle
            Accessible.name: alerts.label
            Accessible.description: alerts.accessibleDescription
            checked: alerts.value
            onClicked: alerts.value = checked
        }
    }
    Component {
        id: alertsPage
        Column {
            readonly property AlertsRow row: alertsRow
            readonly property Item next: nextButton
            x: 40
            y: 80
            spacing: 24
            AlertsRow { id: alertsRow }
            IAButton { id: nextButton; text: "Next" }
        }
    }
    Component {
        id: scrolledAlerts
        Flickable {
            readonly property AlertsRow row: scrolledRow
            x: 40
            y: 200
            width: 560
            height: 120
            contentWidth: width
            contentHeight: 900
            clip: true
            AlertsRow { id: scrolledRow; y: 40 }
        }
    }
    Component {
        id: clippedTip
        Item {
            readonly property Item outer: outerClip
            readonly property Item inner: innerClip
            readonly property Item anchor: tipAnchor
            readonly property IAToolTip tip: anchorTip
            Item {
                id: outerClip
                x: 40
                y: 80
                width: 300
                height: 200
                clip: true
                Item {
                    id: innerClip
                    width: 300
                    height: 150
                    clip: true
                    Item {
                        id: tipAnchor
                        x: 20
                        y: 60
                        width: 60
                        height: 20
                        IAToolTip { id: anchorTip; text: "Hint"; delay: 0; timeout: -1 }
                    }
                }
            }
        }
    }
    Component {
        id: addressRow
        IAFieldRow {
            id: address
            readonly property Item field: input
            property string value: "maya.chen@"
            x: 40
            y: 80
            width: 340
            label: "Email address"
            description: "Where to send collection updates."
            focusTarget: input
            onResetRequested: value = ""
            IATextField {
                id: input
                Layout.fillWidth: true
                text: address.value
                Accessible.name: address.label
                Accessible.description: address.accessibleDescription
                onTextEdited: address.value = text
            }
        }
    }
    Component { id: plainSettings; IASettingsRow { x: 40; y: 80; width: 540 } }
    Component { id: plainField; IAFieldRow { x: 40; y: 80; width: 540 } }
    Component {
        id: wideEditor
        IASettingsRow {
            readonly property Item editor: field
            x: 40
            y: 80
            label: "Position"
            description: "Where on-screen displays appear."
            IATextField { id: field; Layout.fillWidth: true; text: "Bottom right" }
        }
    }
    Component {
        id: forcedInline
        IASettingsRow {
            readonly property Item editor: toggle
            x: 40
            y: 80
            width: 200
            stacked: false
            label: "Show notifications while another window is fullscreen"
            control: IASwitch { id: toggle }
        }
    }
    Component {
        id: customRow
        IASettingsRow {
            id: custom
            readonly property Item customHelp: link
            readonly property Item extra: extraButton
            readonly property Item editor: toggle
            property int extraClicks: 0
            x: 40
            y: 80
            width: 540
            label: "Sync"
            description: "Keeps collections up to date."
            iconSource: IA.Appearance.icons.search
            descriptionContent: IALabel { id: link; Layout.fillWidth: true; text: "Read about syncing"; wrapMode: Text.Wrap }
            trailingContent: IAToolButton { id: extraButton; text: "More"; onClicked: ++custom.extraClicks }
            IASwitch { id: toggle }
        }
    }

    TestCase {
        name: "SettingsRows"
        when: windowShown

        function init(): void {
            failOnWarning(/.*(Binding loop|polish loop|Cannot anchor|TypeError|ReferenceError).*/);
            setAppearance({});
        }
        function cleanup(): void {
            TestProbe.move(scene, 1, scene.height - 1);
            IA.Appearance.input = {};
        }
        // Tooltips open at once; everything else stays at the shipped default.
        function setAppearance(input: var): void {
            IA.Appearance.input = Object.assign({tokens: {motion: {tooltipDelay: 0}}}, input);
        }
        function frame(item: Item): void {
            const host = TestProbe.hostWindow(item);
            verify(host !== null);
            // A width change can rewrap text, which lays the row out once more.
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
        function bounds(item: Item, row: Item): rect {
            return item.mapToItem(row, Qt.rect(0, 0, item.width, item.height));
        }
        function near(actual: real, expected: real, label: string): void {
            fuzzyCompare(actual, expected, 1, label);
        }
        function clickCenter(item: Item): void {
            verify(TestProbe.click(item, item.width / 2, item.height / 2));
        }
        function focusByKeyboard(item: Item): void {
            verify(TestProbe.activateForInput(item));
            item.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(item, "activeFocus", true);
        }
        function shownTip(row: Item): string {
            const tip = findChild(row, "iaRowDefaultTip");
            verify(tip !== null);
            return tip.opened ? tip.text : "";
        }

        function test_reflow_data(): var {
            const rows = [];
            for (const scheme of ["light", "dark"])
                for (const rtl of [false, true])
                    for (const touch of [false, true])
                        rows.push({tag: scheme + (rtl ? "-rtl" : "-ltr") + (touch ? "-touch" : "-compact"),
                                   scheme: scheme, rtl: rtl, touch: touch});
            return rows;
        }
        function test_reflow(data: var): void {
            setAppearance({scheme: data.scheme, density: data.touch ? "touch" : "compact",
                           fontScale: data.touch ? 1.5 : 1});
            const page = create(alertsPage, {});
            const row = page.row, editor = row.editor;
            row.label = "Keep on-screen displays above every other window";
            row.LayoutMirroring.enabled = data.rtl;
            row.LayoutMirroring.childrenInherit = true;
            row.value = false;
            const label = findChild(row, "iaRowLabel"), help = findChild(row, "iaRowHelp"),
                marker = findChild(row, "iaRowMarker"), reset = findChild(row, "iaRowReset");
            verify(label && help && marker && reset);
            for (const width of [540, 340, 240, 540]) {
                row.width = width;
                frame(row);
                compare(row.editor, editor, "reflow keeps the editor");
                const at = {label: bounds(label, row), help: bounds(help, row), marker: bounds(marker, row),
                            editor: bounds(editor, row), reset: bounds(reset, row)};
                for (const part in at) {
                    verify(at[part].left >= -0.5 && at[part].right <= width + 0.5, part + " stays inside at " + width);
                    verify(at[part].bottom <= row.height + 0.5, part + " is counted in the height at " + width);
                }
                compare(label.truncated, false, "a long label wraps");
                compare(help.truncated, false, "long help wraps");
                verify(at.help.top >= at.label.bottom - 0.5, "help follows the label");
                near(data.rtl ? at.reset.left : width - at.reset.right, 0, "reset sits at the trailing edge");
                near(at.reset.y + at.reset.height / 2, at.editor.y + at.editor.height / 2, "reset is level with the editor");
                near(data.rtl ? at.label.left - at.marker.right : at.marker.left - at.label.right,
                     IA.Appearance.metrics.spacingS, "marker is next to the label");
                verify(data.rtl ? at.reset.right <= at.editor.left : at.editor.right <= at.reset.left,
                       "reset follows the editor");
                if (row.stacked)
                    verify(at.editor.top >= at.help.bottom - 0.5, "a stacked editor is below the text");
                else
                    verify(data.rtl ? at.editor.right <= at.help.left : at.help.right <= at.editor.left,
                           "an inline editor is beside the text");
                if (data.touch)
                    verify(reset.height >= 44 && reset.width >= 44, "touch target");
            }
            compare(marker.color, IA.Appearance.colors.accentText);
            const before = bounds(editor, row);
            row.value = true;
            frame(row);
            compare(bounds(editor, row), before, "withdrawing reset does not move the editor");
        }
        function test_stacking(): void {
            const wide = create(wideEditor, {width: 540});
            const editor = wide.editor;
            compare(wide.stacked, false);
            verify(editor.width >= editor.implicitWidth - 0.5, "an inline editor keeps its natural width");
            wide.width = 320;
            frame(wide);
            compare(wide.stacked, true, "a wide editor moves below when it cannot fit beside the text");
            near(editor.width, wide.width, "a stacked editor uses the full width");
            wide.width = 540;
            frame(wide);
            compare(wide.stacked, false);
            compare(wide.editor, editor);
            near(bounds(editor, wide).right, wide.width, "the editor returns to the trailing side");

            const switchRow = create(alertsPage, {}).row;
            switchRow.width = 320;
            frame(switchRow);
            compare(switchRow.stacked, false, "a compact control stays inline at the same width");
            near(switchRow.editor.width, Math.ceil(switchRow.editor.implicitWidth), "and keeps its size");

            const forced = create(forcedInline, {});
            const label = findChild(forced, "iaRowLabel");
            compare(forced.control.length, 1, "the public control list holds the declared switch");
            compare(forced.control[0], forced.editor);
            compare(forced.stacked, false, "an explicit choice wins");
            near(bounds(forced.editor, forced).right, forced.width, "the forced inline control stays inside");
            verify(bounds(label, forced).right <= bounds(forced.editor, forced).left);
            verify(label.lineCount > 1 && !label.truncated, "its label wraps instead");
            forced.stacked = true;
            frame(forced);
            verify(bounds(forced.editor, forced).top >= bounds(label, forced).bottom - 0.5);
        }
        function test_fieldOrder(): void {
            const row = create(addressRow, {});
            const label = findChild(row, "iaRowLabel"), help = findChild(row, "iaRowHelp"),
                message = findChild(row, "iaRowMessage");
            compare(row.editor.length, 1, "the public editor list holds the declared field");
            compare(row.editor[0], row.field);
            compare(message.visible, false);
            const helpOnly = row.height;
            compare(label.font.pixelSize, IA.Appearance.typography.labelSize);
            compare(label.font.weight, IA.Appearance.typography.emphasisWeight);

            row.validation = IA.Presentation.Invalid;
            row.message = "Use a name@example.test address.";
            frame(row);
            compare(help.visible, true, "help stays with an error");
            verify(row.height > helpOnly);
            const order = [label, row.field, help, message].map(item => bounds(item, row));
            for (let i = 1; i < order.length; ++i)
                verify(order[i].top >= order[i - 1].bottom - 0.5, "reading order at " + i);
            compare(message.color, IA.Appearance.colors.errorText);
            compare(help.color, IA.Appearance.colors.secondaryText, "only the message takes the error color");
            row.validation = IA.Presentation.Warning;
            compare(message.color, IA.Appearance.colors.warningText);
            row.validation = IA.Presentation.Valid;
            compare(message.color, IA.Appearance.colors.successText);

            row.defaultText = "Default: empty";
            compare(row.accessibleDescription,
                "Where to send collection updates.\nDefault: empty\nUse a name@example.test address.");
            compare(TestProbe.accessibleState(row.field).description, row.accessibleDescription);
            row.message = "";
            frame(row);
            near(row.height, helpOnly, "a cleared message leaves no gap");
            compare(row.accessibleDescription, "Where to send collection updates.\nDefault: empty");
        }
        function test_emptyParts(): void {
            for (const component of [plainSettings, plainField]) {
                const row = create(component, {});
                compare(row.height, 0, "an empty row takes no space");
                compare(row.accessibleDescription, "");
                row.label = "Notifications";
                frame(row);
                const label = findChild(row, "iaRowLabel");
                near(row.height, label.height, "a label alone has no empty help or editor");
                compare(findChild(row, "iaRowMarker").visible, false);
                compare(findChild(row, "iaRowResetLane").visible, false);
                row.label = "";
                frame(row);
                compare(row.height, 0, "the heading goes away with its text");
                row.label = "Notifications";
                frame(row);
                compare(label.visible, true, "and comes back");
            }
            const row = create(alertsPage, {}).row;
            row.label = "";
            row.description = "";
            row.value = false;
            frame(row);
            const reset = findChild(row, "iaRowReset");
            near(bounds(row.editor, row).left, 0, "a control-only row has no label lane");
            near(bounds(reset, row).right, row.width, "its reset stays at the trailing edge");
            row.showReset = false;
            frame(row);
            compare(reset.visible, false);
            near(row.height, row.editor.height, "no reset lane remains");
        }
        function test_customContent(): void {
            const row = create(customRow, {});
            const help = findChild(row, "iaRowHelp"), icon = findChild(row, "iaRowIcon"),
                label = findChild(row, "iaRowLabel");
            compare(help.visible, false, "custom content replaces plain help");
            compare(row.accessibleDescription, "Keeps collections up to date.");
            tryCompare(icon, "available", true);
            verify(bounds(icon, row).right <= bounds(label, row).left);
            verify(bounds(row.customHelp, row).top >= bounds(label, row).bottom - 0.5);
            verify(bounds(row.editor, row).right <= bounds(row.extra, row).left);
            near(bounds(row.extra, row).right, row.width, "the caller's action is trailing");
            clickCenter(row.extra);
            compare(row.extraClicks, 1);
        }
        function test_pointerReset(): void {
            const row = create(alertsPage, {}).row;
            const reset = findChild(row, "iaRowReset"), marker = findChild(row, "iaRowMarker");
            compare(reset.visible, false);
            compare(marker.opacity, 0);
            verify(TestProbe.activateForInput(row));
            clickCenter(row.editor);
            compare(row.value, false, "the native switch still takes the click");
            compare(reset.visible, true);
            compare(marker.opacity, 1);
            compare(row.requests, 0);

            row.policy = "refuse";
            clickCenter(reset);
            compare(row.requests, 1);
            compare(row.editor.checked, false, "a refused reset changes nothing");
            compare(reset.visible, true);
            compare(marker.opacity, 1);

            row.enabled = false;
            clickCenter(reset);
            compare(row.requests, 1, "a disabled row does not ask");
            row.enabled = true;

            row.policy = "accept";
            clickCenter(reset);
            compare(row.requests, 2);
            compare(row.editor.checked, true, "the editor shows the restored value");
            compare(reset.visible, false);
            compare(marker.opacity, 0);
            clickCenter(findChild(row, "iaRowResetLane"));
            compare(row.requests, 2, "the empty lane is inert");
        }
        function test_touchReset(): void {
            setAppearance({density: "touch"});
            const row = create(alertsPage, {}).row;
            row.value = false;
            frame(row);
            const reset = findChild(row, "iaRowReset");
            verify(TestProbe.touch(reset, "press", 2, 2));
            verify(TestProbe.touch(reset, "release", 2, 2));
            tryCompare(row, "requests", 1);
            compare(row.editor.checked, true);
        }
        function test_keyboardReset(): void {
            const page = create(alertsPage, {});
            const row = page.row, reset = findChild(row, "iaRowReset");
            focusByKeyboard(row.editor);
            verify(TestProbe.keyClick(row, Qt.Key_Tab));
            compare(page.next.activeFocus, true, "an unavailable reset is not a tab stop");

            row.value = false;
            row.policy = "refuse";
            focusByKeyboard(row.editor);
            verify(TestProbe.keyClick(row, Qt.Key_Tab));
            compare(reset.activeFocus, true);
            compare(TestProbe.accessibleState(reset).name, "Reset Always on top");
            compare(TestProbe.accessibleState(reset).description, "Default: on");
            verify(TestProbe.nativeKeyHostReady(reset));
            verify(TestProbe.nativeKeyClick(reset, Qt.Key_Space));
            compare(row.requests, 1);
            compare(reset.activeFocus, true, "a refused reset keeps focus");

            row.policy = "accept";
            verify(TestProbe.nativeKeyClick(reset, Qt.Key_Space));
            compare(row.requests, 2);
            compare(row.editor.checked, true);
            compare(row.editor.activeFocus, true, "focus returns to the editor");
            compare(row.editor.visualFocus, true, "with its keyboard focus frame");
            compare(row.requests, 2, "the same key press does not reach the editor");
            compare(row.value, true);
        }
        function test_delayedReset(): void {
            const page = create(alertsPage, {});
            const row = page.row, reset = findChild(row, "iaRowReset");
            row.policy = "later";
            row.value = false;
            focusByKeyboard(reset);
            verify(TestProbe.keyClick(reset, Qt.Key_Space));
            compare(row.requests, 1);
            compare(reset.activeFocus, true, "reset waits for the answer");
            row.value = true;
            compare(row.editor.activeFocus, true);

            row.value = false;
            focusByKeyboard(reset);
            verify(TestProbe.keyClick(reset, Qt.Key_Space));
            focusByKeyboard(page.next);
            row.value = true;
            compare(reset.visible, false);
            compare(page.next.activeFocus, true, "a late answer does not take focus back");
        }
        function test_defaultTip(): void {
            const row = create(alertsPage, {}).row;
            const reset = findChild(row, "iaRowReset"), label = findChild(row, "iaRowLabel");
            verify(TestProbe.activateForInput(row));
            verify(TestProbe.move(scene, 1, scene.height - 1));
            tryVerify(() => shownTip(row) === "");
            verify(TestProbe.move(label, label.width / 2, label.height / 2));
            tryVerify(() => shownTip(row) === "Default: on", 5000, "the label explains the default without a reset");
            verify(TestProbe.move(scene, 1, scene.height - 1));
            tryVerify(() => shownTip(row) === "");
            focusByKeyboard(row.editor);
            tryVerify(() => shownTip(row) === "Default: on", 5000, "so does keyboard focus on the editor");

            row.value = false;
            tryVerify(() => shownTip(row) === "", 5000, "an available reset takes over");
            verify(TestProbe.move(reset, reset.width / 2, reset.height / 2));
            tryVerify(() => shownTip(row) === "Default: on");
            verify(TestProbe.move(scene, 1, scene.height - 1));
            tryVerify(() => shownTip(row) === "");
            focusByKeyboard(reset);
            tryVerify(() => shownTip(row) === "Default: on");
        }
        function test_stackedTip_data(): var {
            return [
                {tag: "compact-ltr", width: 340, touch: false, rtl: false},
                {tag: "compact-rtl", width: 340, touch: false, rtl: true},
                {tag: "touch-ltr", width: 540, touch: true, rtl: false},
                {tag: "touch-rtl", width: 540, touch: true, rtl: true}
            ];
        }
        function test_stackedTip(data: var): void {
            setAppearance({density: data.touch ? "touch" : "compact"});
            const page = create(alertsPage, {}), row = page.row;
            const gap = IA.Appearance.metrics.spacingXS;
            row.LayoutMirroring.enabled = data.rtl;
            row.LayoutMirroring.childrenInherit = true;
            row.width = data.width;
            row.stacked = true;
            row.value = false;
            frame(row);
            const reset = findChild(row, "iaRowReset"), help = findChild(row, "iaRowHelp"),
                tip = findChild(row, "iaRowDefaultTip");
            verify(TestProbe.move(scene, 1, scene.height - 1));
            focusByKeyboard(reset);
            tryCompare(tip, "opened", true);
            frame(row);
            let at = bounds(reset, row), shown = bounds(tip.background, row);
            verify(shown.width > at.width + 4, "the edges tell trailing from centered");
            near(shown.top, at.bottom + gap, "the tip opens below reset");
            near(data.rtl ? shown.left : shown.right, data.rtl ? at.left : at.right, "level with its trailing edge");
            verify(shown.top >= bounds(help, row).bottom, "the help stays readable");

            // With no room underneath, the tip flips rather than cover the action.
            page.y += TestProbe.hostWindow(row).height - bounds(reset, scene).bottom - gap;
            frame(row);
            tryVerify(() => bounds(tip.background, row).bottom <= bounds(reset, row).top, 5000,
                "the tip flips above at the window's end");
            page.y = 80;

            row.stacked = false;
            row.width = 540;
            frame(row);
            at = bounds(reset, row);
            shown = bounds(tip.background, row);
            near(shown.bottom, at.top - gap, "an inline reset keeps its tip above");
        }
        function test_otherTipsStayAbove(): void {
            const row = create(alertsPage, {}).row;
            row.stacked = true;
            const field = create(addressRow, {y: 320, showReset: true, modified: true, defaultText: "Default: empty"});
            verify(TestProbe.move(scene, 1, scene.height - 1));
            for (const part of [{row: row, focus: row.editor, anchor: "iaRowLabel"},
                                {row: field, focus: findChild(field, "iaRowReset"), anchor: "iaRowReset"}]) {
                const tip = findChild(part.row, "iaRowDefaultTip"), anchor = findChild(part.row, part.anchor);
                focusByKeyboard(part.focus);
                tryCompare(tip, "opened", true);
                frame(part.row);
                const at = bounds(anchor, part.row), shown = bounds(tip.background, part.row);
                near(shown.bottom, at.top - IA.Appearance.metrics.spacingXS, part.anchor);
                near(shown.left + shown.width / 2, at.left + at.width / 2, part.anchor + " centered");
            }
        }
        function test_scrolledTip_data(): var {
            return [{tag: "reset", modified: true}, {tag: "label", modified: false}];
        }
        function test_scrolledTip(data: var): void {
            // The tip's own timeout must not be what closes it here.
            setAppearance({tokens: {motion: {tooltipDelay: 0, tooltipTimeout: 60000}}});
            const view = create(scrolledAlerts, {}), row = view.row;
            row.value = !data.modified;
            frame(row);
            const focused = data.modified ? findChild(row, "iaRowReset") : row.editor;
            const anchor = data.modified ? focused : findChild(row, "iaRowLabel");
            verify(TestProbe.move(scene, 1, scene.height - 1));
            focusByKeyboard(focused);
            tryVerify(() => shownTip(row) === "Default: on");

            const at = bounds(anchor, view.contentItem);
            view.contentY = at.y + at.height / 2;
            frame(row);
            compare(shownTip(row), "Default: on", "a partly visible anchor keeps its tip");

            view.contentY = row.y + row.height;
            verify(bounds(row, view).bottom <= 0, "the row is out of its viewport");
            verify(bounds(row, scene).top >= 0, "but still within the window");
            tryVerify(() => shownTip(row) === "", 5000, "the tip leaves with its anchor");
            compare(focused.activeFocus, true, "scrolling does not take focus");
        }
        function test_clippedTip_data(): var {
            return [
                {tag: "partlyVisible", y: 140, open: true},
                {tag: "unclipped", y: 170, clip: false, open: true},
                {tag: "innerClip", y: 170, open: false},
                {tag: "outerClip", innerY: 150, open: false},
                {tag: "sideways", x: -60, open: false},
                {tag: "window", x: 2000, clip: false, open: false}
            ];
        }
        function test_clippedTip(data: var): void {
            const page = create(clippedTip, {});
            const anchor = page.anchor, tip = page.tip;
            page.outer.clip = page.inner.clip = data.clip ?? true;
            tip.open();
            tryCompare(tip, "opened", true);
            frame(anchor);
            compare(tip.opened, true, "a visible anchor keeps its tip");

            anchor.x = data.x ?? 20;
            anchor.y = data.y ?? 60;
            page.inner.y = data.innerY ?? 0;
            frame(anchor);
            tryCompare(tip, "opened", data.open);

            anchor.x = 20;
            anchor.y = 60;
            page.inner.y = 0;
            tip.open();
            frame(anchor);
            compare(tip.opened, true, "the tip can open again once its anchor is back");
        }
        function test_liveEditing(): void {
            const row = create(addressRow, {showReset: true, defaultText: "Default: empty"});
            row.modified = Qt.binding(() => row.value.length > 0);
            const editor = row.field, reset = findChild(row, "iaRowReset");
            focusByKeyboard(editor);
            verify(TestProbe.keyClick(editor, Qt.Key_End));
            verify(TestProbe.typeAscii(editor, "example"));
            compare(row.value, "maya.chen@example");
            editor.select(2, 6);
            for (const change of [{scheme: "dark"}, {scheme: "dark", fontScale: 1.5}, {}]) {
                setAppearance(change);
                row.width = row.width === 340 ? 240 : 340;
                frame(row);
                compare(row.field, editor);
                compare(editor.activeFocus, true);
                compare(editor.selectedText, "ya.c");
                compare(editor.text, "maya.chen@example");
            }
            clickCenter(reset);
            compare(editor.text, "", "the editor still follows its owner");
            compare(reset.visible, false);
            compare(editor.activeFocus, true);
            verify(TestProbe.typeAscii(editor, "a"));
            compare(row.value, "a");
            compare(reset.visible, true, "a new change offers reset again");
        }
    }
}
