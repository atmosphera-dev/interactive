// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Templates as T
import QtTest
import InterActive
import InterActive.Components
import InterActive.Foundation as IA
import InterActive.Tests

Rectangle {
    id: scene
    width: 640
    height: 480
    color: IA.Appearance.colors.content
    Component { id: buttonComponent; IAButton { x: 40; y: 40; text: "Action" } }
    Component { id: fillReference; Rectangle { x: 320; y: 40; width: 80; height: 32 } }
    Component { id: rowComponent; IAItemDelegate { x: 40; y: 40; width: 240; text: "Field notes" } }
    Component { id: choiceComponent; IARadioButton { x: 40; y: 100; checked: true; text: "Daily" } }
    Component { id: sliderComponent; IASlider { x: 40; y: 40; value: 0.5 } }
    Component { id: bannerComponent; IAStatusBanner { x: 40; y: 40; width: 320; message: "Preferences saved" } }
    Component { id: fieldComponent; IATextField { x: 320; y: 40; text: "Field" } }
    Component {
        id: comboComponent
        IAComboBox { x: 40; y: 40; width: 200; model: ["Daily", "Weekly", "Custom"]; currentIndex: 1 }
    }
    Component { id: popupComponent; IAPopup { x: 60; y: 60; width: 160; height: 100 } }
    Component { id: menuComponent; IAMenu { x: 60; y: 60; IAMenuItem { text: "Rename"; shortcutText: "F2" } } }
    Component { id: dialogComponent; IADialog { x: 60; y: 60; title: "Edit profile"; standardButtons: T.Dialog.Cancel | T.Dialog.Apply } }
    Component { id: tipComponent; IAToolTip { x: 60; y: 60; text: "Hint"; delay: 0; timeout: -1 } }
    Component { id: tabComponent; IATabButton { x: 40; y: 40; width: 160; checked: true; text: "Page" } }
    Component { id: switchComponent; IASwitch { x: 40; y: 40; text: "Sync" } }
    TestCase {
        name: "Satin"
        when: windowShown
        function init(): void {
            failOnWarning(/.*(TypeError|ReferenceError|Binding loop|polish loop|Cannot anchor).*/);
            IA.Appearance.input = {reducedMotion: true};
        }
        function cleanup(): void {
            TestProbe.release(scene, 630, 470);
            TestProbe.move(scene, 630, 470);
            IA.Appearance.input = {};
        }
        function schemes(): var {
            return [{tag: "light", scheme: "light"}, {tag: "dark", scheme: "dark"}];
        }
        function test_raisedFace_data(): var { return schemes(); }
        function test_raisedFace(data): void {
            IA.Appearance.input = {scheme: data.scheme, reducedMotion: true};
            const button = createTemporaryObject(buttonComponent, scene) as IAButton;
            verify(TestProbe.render(button));
            verify(TestProbe.activateForInput(button));
            verify(TestProbe.move(scene, 630, 470));
            const face = button.background as IA.ControlBackground;
            const gradient = face.gradient as Gradient;
            verify(gradient !== null);
            const lift = findChild(face, "iaLift") as Rectangle;
            verify(lift !== null && lift.visible);
            compare(lift.color.a, 0, "The lift does not repaint the face interior");
            compare(lift.border.color, IA.Appearance.colors.shadow);
            const top = TestProbe.renderedPixel(face, 12, 3), bottom = TestProbe.renderedPixel(face, 12, face.height - 4);
            verify(top.hslLightness > bottom.hslLightness, "A neutral face is lit from above");
            const size = Qt.size(button.width, button.height);
            verify(TestProbe.move(button, button.width / 2, button.height / 2));
            tryCompare(button, "hovered", true);
            compare(face.gradient ?? null, null, "Hover uses a flat face");
            verify(TestProbe.press(button, button.width / 2, button.height / 2));
            compare(button.down, true);
            compare(lift.visible, false, "A pressed action sinks");
            compare(face.gradient ?? null, null);
            compare(face.color, button.pressedBackgroundColor);
            compare(Qt.size(button.width, button.height), size);
            verify(TestProbe.release(button, button.width / 2, button.height / 2));
            verify(TestProbe.move(scene, 630, 470));
            tryCompare(button, "hovered", false);
            compare(face.gradient, gradient, "Pointer movement reuses the resting gradient");
            button.enabled = false;
            compare(lift.visible, false);
            compare(face.gradient ?? null, null);
        }
        function test_exactFills_data(): var {
            return [{tag: "default", scheme: "light", colors: {}},
                    {tag: "light-blue", scheme: "light", colors: {accent: "#5c9cf5"}},
                    {tag: "dark-plum", scheme: "dark", colors: {accent: "#8644b8"}},
                    {tag: "gray", scheme: "light", colors: {accent: "#808080"}},
                    {tag: "saturated", scheme: "dark", colors: {accent: "#ff00ff"}},
                    {tag: "translucent", scheme: "dark", colors: {accent: "#8040d0f0"}},
                    {tag: "explicit", scheme: "light",
                        colors: {accent: "#ff00ff", primarySurface: "#685349", selection: "#d7e7df"}}];
        }
        function checkSolid(face: IA.ControlBackground, expected: color): void {
            verify(TestProbe.render(face));
            for (const y of [3, face.height - 4])
                compare(TestProbe.renderedPixel(face, 12, y), expected, "Solid face pixel at y=" + y);
            // Rectangle's never-set gradient is undefined; detaching gives null.
            compare(face.gradient ?? null, null);
            tryVerify(function() { return findChild(face, "iaLift") === null; });
        }
        function test_exactFills(data): void {
            IA.Appearance.input = {scheme: data.scheme, tokens: {colors: data.colors}};
            const button = createTemporaryObject(buttonComponent, scene, {tone: IA.Presentation.Primary}) as IAButton;
            verify(TestProbe.activateForInput(button));
            verify(TestProbe.move(scene, 630, 470));
            tryCompare(button, "hovered", false);
            const face = button.background as IA.ControlBackground;
            const reference = createTemporaryObject(fillReference, scene, {color: IA.Appearance.colors.primarySurface}) as Rectangle;
            verify(TestProbe.render(reference));
            compare(face.color, IA.Appearance.colors.primarySurface);
            checkSolid(face, reference.color.a === 1 ? reference.color : TestProbe.renderedPixel(reference, 12, 3));
            button.tone = IA.Presentation.Neutral;
            button.backgroundColor = "#36587a";
            checkSolid(face, "#36587a");
            button.backgroundColor = "#80c04020";
            reference.color = "#80c04020";
            verify(TestProbe.render(reference));
            compare(face.color, reference.color);
            checkSolid(face, TestProbe.renderedPixel(reference, 12, 3));
            button.resetAppearance();
            verify(face.gradient instanceof Gradient);
            IA.Appearance.input = {scheme: data.scheme, contrast: "high"};
            checkSolid(face, Qt.color(button.backgroundColor.toString()));
        }
        function test_resolvedSelectionPixels_data(): var { return test_exactFills_data(); }
        function test_resolvedSelectionPixels(data): void {
            IA.Appearance.input = {scheme: data.scheme, tokens: {colors: data.colors}};
            const row = createTemporaryObject(rowComponent, scene, {highlighted: true}) as IAItemDelegate;
            const choice = createTemporaryObject(choiceComponent, scene) as IARadioButton;
            verify(TestProbe.activateForInput(row));
            verify(TestProbe.move(scene, 630, 470));
            tryVerify(function() { return !row.hovered && !choice.hovered; });
            // Use the same renderer for fractional and translucent state colors.
            const reference = createTemporaryObject(fillReference, scene) as Rectangle;
            const dot = (choice.indicator as IA.ChoiceIndicator).mark;
            for (const local of [false, true]) {
                if (local) {
                    choice.selectedBackgroundColor = "#80604590";
                    row.selectedBackgroundColor = "#80c0d8e0";
                }
                reference.color = choice.selectedBackgroundColor;
                verify(TestProbe.render(reference));
                compare(TestProbe.renderedPixel(dot, dot.width / 2, dot.height / 2),
                    TestProbe.renderedPixel(reference, 12, 3), "Radio dot uses the finished choice pair");
                reference.color = row.selectedBackgroundColor;
                verify(TestProbe.render(reference));
                compare(TestProbe.renderedPixel(row, row.width / 2, 3),
                    TestProbe.renderedPixel(reference, 12, 3), "Row uses its own finished selection");
            }
        }
        function test_selectionMark_data(): var {
            return [{tag: "ltr", rtl: false}, {tag: "rtl", rtl: true}];
        }
        function test_selectionMark(data): void {
            const row = createTemporaryObject(rowComponent, scene) as IAItemDelegate;
            row.LayoutMirroring.enabled = data.rtl;
            const mark = row.indicator as Loader;
            verify(mark !== null);
            compare(mark.item, null, "Unselected rows create no check");
            const natural = [row.implicitWidth, row.implicitHeight];
            const label = findChild(row, "iaLabel") as Text;
            const edge = function() { return label.mapToItem(row, data.rtl ? label.width : 0, 0).x; };
            verify(TestProbe.render(row));
            verify(TestProbe.activateForInput(row));
            verify(TestProbe.move(row, row.width / 2, row.height / 2));
            tryCompare(row, "hovered", true);
            compare(mark.item, null, "Hover is not selection");
            verify(TestProbe.render(row));
            const resting = edge();
            verify(TestProbe.move(scene, 630, 470));
            tryCompare(row, "hovered", false);
            row.highlighted = true;
            verify(mark.item !== null);
            compare([row.implicitWidth, row.implicitHeight], natural, "The check and weight are already reserved");
            verify(TestProbe.render(row));
            fuzzyCompare(edge(), resting, 0.001, "Selection keeps the label edge");
            compare(label.font.weight, IA.Appearance.typography.emphasisWeight);
            row.fontWeight = 450;
            compare(label.font.weight, 450);
            row.resetAppearance();
            compare((mark.item as IA.Icon).color, row.selectedForegroundColor);
            compare((row.background as Rectangle).color, row.selectedBackgroundColor);
            compare(mark.x, data.rtl ? row.horizontalPadding : row.width - row.horizontalPadding - mark.width);
            fuzzyCompare(mark.y + mark.height / 2, row.height / 2, 0.001);
            const content = row.contentItem;
            verify(data.rtl ? content.x >= mark.x + mark.width : content.x + content.width <= mark.x,
                "The label lane ends before the check");
            row.selectionMark = false;
            compare(mark.item, null, "A composition drawing its own check opts out");
            compare(row.leftPadding, row.rightPadding);
        }
        function test_comboMatchesFieldsAndMenus(): void {
            const combo = createTemporaryObject(comboComponent, scene) as IAComboBox;
            const field = createTemporaryObject(fieldComponent, scene) as IATextField;
            verify(TestProbe.render(combo));
            verify(TestProbe.activateForInput(combo));
            verify(TestProbe.move(scene, 630, 470));
            compare(combo.height, field.height);
            compare((combo.background as Rectangle).color, (field.background as Rectangle).color);
            compare((combo.background as Rectangle).border.color, (field.background as Rectangle).border.color);
            compare((combo.background as Rectangle).radius, (field.background as Rectangle).radius);
            combo.popup.open();
            tryCompare(combo.popup, "opened", true);
            const list = combo.popup.contentItem as ListView;
            tryVerify(function() { return list.itemAtIndex(2) !== null; });
            combo.forceActiveFocus(Qt.TabFocusReason);
            verify(TestProbe.keyClick(combo, Qt.Key_Down));
            tryCompare(combo, "highlightedIndex", 2);
            const committed = list.itemAtIndex(1) as IAItemDelegate, current = list.itemAtIndex(2) as IAItemDelegate;
            compare((current.background as Rectangle).color, IA.Appearance.colors.accent, "Exact menu highlight");
            compare((current.indicator as Loader).item, null);
            verify((committed.indicator as Loader).item !== null, "Only the committed value is checked");
            const text = findChild(current, "iaLabel") as Text, x = text.mapToItem(current, 0, 0).x;
            const width = text.width;
            verify(TestProbe.keyClick(combo, Qt.Key_Up));
            tryCompare(combo, "highlightedIndex", 1);
            verify(TestProbe.render(current));
            compare([text.mapToItem(current, 0, 0).x, text.width], [x, width], "Moving the highlight never moves a label");
            compare((current.indicator as Loader).item, null);
            combo.popup.close();
        }
        function test_popupDepth_data(): var {
            const rows = [];
            for (const kind of ["popup", "menu", "dialog", "tooltip"])
                for (const native of [false, true])
                    rows.push({tag: kind + (native ? "-window" : "-item"), kind: kind, native: native,
                        component: {popup: popupComponent, menu: menuComponent, dialog: dialogComponent, tooltip: tipComponent}[kind]});
            return rows;
        }
        function test_popupDepth(data): void {
            const popup = createTemporaryObject(data.component, scene, {
                popupType: data.native ? T.Popup.Window : T.Popup.Item, parent: scene}) as T.Popup;
            verify(popup !== null);
            popup.open();
            tryCompare(popup, "opened", true);
            const shell = popup.background as IA.PopupBackground;
            verify(shell !== null, "Every floating surface shares one shell");
            const shadow = findChild(shell, "iaPopupShadow");
            compare(shadow !== null, !data.native, "A separate window never contains a cut-off shadow");
            if (shadow !== null) {
                compare(shadow.width, shell.width);
                compare(shadow.height, shell.height);
            }
            popup.close();
        }
        function test_dialogTitleAndMenuShortcut(): void {
            const dialog = createTemporaryObject(dialogComponent, scene, {parent: scene}) as IADialog;
            dialog.open();
            tryCompare(dialog, "opened", true);
            compare((findChild(dialog, "iaTitle") as IALabel).font.pixelSize, 17);
            const apply = dialog.standardButton(T.Dialog.Apply);
            compare(apply.font.weight, IA.Appearance.typography.actionWeight);
            dialog.fontWeight = 400;
            compare(apply.font.weight, 400, "An explicit dialog weight reaches its actions");
            dialog.resetAppearance();
            compare(apply.font.weight, IA.Appearance.typography.actionWeight);
            dialog.close();
            const menu = createTemporaryObject(menuComponent, scene, {parent: scene}) as IAMenu;
            menu.open();
            tryCompare(menu, "opened", true);
            const item = menu.itemAt(0) as IAMenuItem;
            const shortcut = findChild(item, "iaShortcut") as Text;
            compare(shortcut.font.pixelSize, 12);
            menu.currentIndex = -1;
            tryCompare(item, "highlighted", false);
            compare(shortcut.color, IA.Appearance.colors.secondaryText);
            item.foregroundColor = "#c04020";
            compare(shortcut.color, "#c04020", "A caller label color owns its shortcut");
            item.resetAppearance();
            item.fontPixelSize = 28;
            compare(shortcut.font.pixelSize, 24);
            menu.close();
        }
        function test_valueThumb(): void {
            const slider = createTemporaryObject(sliderComponent, scene) as IASlider;
            verify(TestProbe.render(slider));
            const thumb = slider.handle as IA.ValueThumb;
            verify(thumb !== null);
            compare(thumb.border.color, IA.Appearance.colors.accentText);
            compare(thumb.color, IA.Appearance.colors.content);
            const place = [thumb.x, thumb.y, thumb.width, thumb.height];
            const width = thumb.border.width;
            slider.forceActiveFocus(Qt.TabFocusReason);
            tryCompare(slider, "visualFocus", true);
            verify(thumb.border.width > width, "Focus is distinct from the resting edge");
            compare([thumb.x, thumb.y, thumb.width, thumb.height], place);
        }
        function contrastRatio(first: color, second: color): real {
            // Independent WCAG sRGB calculation for opaque rendered colors.
            const luminances = [];
            for (const value of [first, second]) {
                compare(value.a, 1);
                const channels = [value.r, value.g, value.b].map(function(channel) {
                    return channel <= 0.04045 ? channel / 12.92 : Math.pow((channel + 0.055) / 1.055, 2.4);
                });
                luminances.push(0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]);
            }
            return (Math.max(luminances[0], luminances[1]) + 0.05) / (Math.min(luminances[0], luminances[1]) + 0.05);
        }
        function test_tabSelectedOverrideHover(): void {
            IA.Appearance.input = {scheme: "light", reducedMotion: true};
            const tab = createTemporaryObject(tabComponent, scene) as IATabButton;
            verify(TestProbe.render(tab));
            verify(TestProbe.activateForInput(tab));
            const face = tab.background as IA.TabBackground;
            const label = tab.contentItem as IA.SelectableLabel;
            // The left interior is clear of the centered label, corners and underline.
            const fill = function() { return TestProbe.renderedPixel(face, 12, face.height / 2); };
            const hover = function(inside) {
                verify(inside ? TestProbe.move(tab, tab.width / 2, tab.height / 2) : TestProbe.move(scene, 630, 470));
                tryCompare(tab, "hovered", inside);
            };
            hover(false);
            const restFill = fill(), restText = label.color.toString();
            hover(true);
            const hoverFill = fill(), hoverText = label.color.toString();
            compare(face.color, tab.hoverBackgroundColor, "An ordinary current page keeps the neutral hover");
            verify(contrastRatio(label.color, hoverFill) >= 4.5);

            hover(false);
            tab.selectedBackgroundColor = "#743185";
            compare(fill(), "#743185");
            verify(contrastRatio(label.color, fill()) >= 4.5);
            hover(true);
            const customHover = fill();
            verify(!Qt.colorEqual(customHover, hoverFill), "Hover keeps the custom selection, not the neutral fill");
            verify(contrastRatio(label.color, customHover) >= 4.5, "The hovered custom selection stays readable");
            hover(false);
            compare(fill(), "#743185");

            tab.resetAppearance();
            compare(fill(), restFill);
            compare(label.color.toString(), restText);
            hover(true);
            compare(fill(), hoverFill);
            compare(label.color.toString(), hoverText);
        }
        function test_switchOffThumbOverride(): void {
            IA.Appearance.input = {scheme: "light", reducedMotion: true};
            const toggle = createTemporaryObject(switchComponent, scene) as IASwitch;
            verify(TestProbe.render(toggle));
            verify(TestProbe.activateForInput(toggle));
            compare(toggle.checked, false);
            const track = (toggle.indicator as IA.ChoiceIndicator).mark;
            const thumb = findChild(track, "iaThumb") as Rectangle;
            verify(thumb !== null);
            // The off thumb is at the left; sample the empty right end of its track.
            const trackPixel = function() {
                return TestProbe.renderedPixel(track, track.width - track.height / 2, track.height / 2);
            };
            const thumbPixel = function() { return TestProbe.renderedPixel(thumb, thumb.width / 2, thumb.height / 2); };
            const hover = function(inside) {
                verify(inside ? TestProbe.move(toggle, toggle.width / 2, toggle.height / 2)
                              : TestProbe.move(scene, 630, 470));
                tryCompare(toggle, "hovered", inside);
            };
            hover(false);
            const restTrack = trackPixel(), restThumb = thumbPixel();
            compare(restThumb, IA.Appearance.colors.secondaryText, "The default off thumb keeps its quiet role");
            compare(restThumb, "#616873", "The override below matches the default thumb");
            hover(true);
            const hoverTrack = trackPixel(), hoverThumb = thumbPixel();

            hover(false);
            toggle.backgroundColor = "#616873";
            compare(trackPixel(), "#616873", "The caller's track stays exact");
            verify(contrastRatio(thumbPixel(), trackPixel()) >= 3, "The off thumb stands out from a custom track");
            hover(true);
            verify(contrastRatio(thumbPixel(), trackPixel()) >= 3, "The off thumb stands out on hover");

            hover(false);
            toggle.resetAppearance();
            compare(trackPixel(), restTrack);
            compare(thumbPixel(), restThumb);
            hover(true);
            compare(trackPixel(), hoverTrack);
            compare(thumbPixel(), hoverThumb);
        }
        function test_validBanner(): void {
            const banner = createTemporaryObject(bannerComponent, scene, {validation: IA.Presentation.Valid}) as IAStatusBanner;
            compare(banner.backgroundColor, IA.Appearance.colors.successSurface);
            compare((findChild(banner, "iaBannerMessage") as IALabel).color, IA.Appearance.colors.successText);
        }
    }
}
