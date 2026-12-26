<!-- SPDX-License-Identifier: LGPL-3.0-or-later -->
# Using InterActive in a Qt Quick app

Import `InterActive` and use `IAButton`, `IATextField` and other IA controls
in a regular Qt Quick `Window`. They use Qt's interaction semantics and
InterActive's Satin appearance. You can introduce them one screen at a time:
ordinary Qt controls keep their own style.

[Setup](#add-the-library) | [First form](#build-a-profile-form) |
[Control guide](#choose-a-control) | [Appearance](#set-the-application-appearance) |
[Dialogs](#edit-a-draft-in-a-dialog) | [Colors](#let-users-pick-a-color) |
[Troubleshooting](#troubleshooting)

## Add the library

This guide covers the source tree on `main`. The API is still in preview.
Pin the revision you build against and check the [changelog](CHANGELOG.md)
before upgrading. Use an [installed package](#use-an-installed-package) or
[build from the source tree](#build-from-the-source-tree).

Use CMake 3.21+, C++17 and Qt 6.12.0+ with Core, Gui, Qml, Quick,
QuickControls2, Svg and ShaderTools. Keep the matching Qt plugins and
`QtQuick.Shapes` available at runtime. See [build requirements](README.md#build-and-test)
for SDK selection and the optional test dependencies.

### Use an installed package

[Install the library](README.md#install-the-library), then add this after Qt
setup and creation of the `my_app` executable:

```cmake
find_package(InterActive CONFIG REQUIRED)
target_link_libraries(my_app PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick
    InterActive::Foundation InterActive::Controls InterActive::Components)
```

A system package in Qt's own QML directory needs nothing else. For a custom
prefix, configure your application with `-DCMAKE_PREFIX_PATH=<prefix>` and give
the engine the package's QML directory:

```cmake
target_compile_definitions(my_app PRIVATE
    "INTERACTIVE_QML_ROOT=\"${InterActive_QML_IMPORT_PATH}\"")
```

```cpp
QQmlApplicationEngine engine;
engine.addImportPath(QStringLiteral(INTERACTIVE_QML_ROOT));
```

Also pass `IMPORT_PATH "${InterActive_QML_IMPORT_PATH}"` to `qt_add_qml_module()`
so QML tooling finds the modules. [tests/installed](tests/installed) is a
complete small application built this way.

### Build from the source tree

Place the complete source tree in `vendor/interactive`. In your application's
`CMakeLists.txt`, after Qt setup and creation of the `my_app` executable:

```cmake
set(INTERACTIVE_BUILD_PLAYGROUND OFF)
set(INTERACTIVE_BUILD_TESTS OFF)
set(ia_build "${CMAKE_CURRENT_BINARY_DIR}/interactive")
add_subdirectory(vendor/interactive "${ia_build}")

target_link_libraries(my_app PRIVATE
    Qt6::Core Qt6::Gui Qt6::Qml Qt6::Quick
    InterActive::Foundation InterActive::Controls InterActive::Components)
target_compile_definitions(my_app PRIVATE
    "INTERACTIVE_QML_ROOT=\"${ia_build}/qml\"")
```

Linking makes the build depend on the libraries. The QML engine also needs
the directory **containing** the generated `InterActive` module. In `main.cpp`,
add it before the existing call to `load()` or `loadFromModule()`:

```cpp
QQmlApplicationEngine engine;
engine.addImportPath(QStringLiteral(INTERACTIVE_QML_ROOT));
```

Use your existing engine if you already have one. This path points into the
build tree. For a development launcher you can instead add the same directory
to `QML_IMPORT_PATH`, preserving the SDK's other paths. See
[source integration](README.md#use-from-source) for details.

| # | QML import | CMake target | Use it for |
|---|---|---|---|
| 1 | `import InterActive` | `InterActive::Controls` | Buttons, fields, choices, menus, dialogs and other controls |
| 2 | `import InterActive.Components` | `InterActive::Components` | Labeled rows, banners, empty states and color editors |
| 3 | `import InterActive.Foundation as IA` | `InterActive::Foundation` | `IA.Appearance` tokens and `IA.Presentation` enums |

`InterActive.Playground` contains example data and application logic. Your
app supplies its own data and does not need that module.

## Build a profile form

Use this as the root QML file of the app above. Clear the name to see the
validation message, then enter a new name and select **Save**. The saved
label changes only when you commit the draft.

```qml
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import InterActive
import InterActive.Components
import InterActive.Foundation as IA

Window {
    id: root
    visible: true
    width: 420
    height: 320
    title: qsTr("Profile")
    color: IA.Appearance.colors.canvas

    property string savedName: "Avery"
    property string draftName: ""
    readonly property string trimmedName: draftName.trim()
    Component.onCompleted: root.draftName = root.savedName

    ColumnLayout {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: IA.Appearance.metrics.spacingL
        spacing: IA.Appearance.metrics.spacingM

        IAFieldRow {
            id: nameRow
            Layout.fillWidth: true
            label: qsTr("Display name")
            description: qsTr("Shown to other members.")
            validation: root.trimmedName.length === 0
                ? IA.Presentation.Invalid : IA.Presentation.None
            message: validation === IA.Presentation.Invalid
                ? qsTr("Enter a display name.") : ""

            IATextField {
                Layout.fillWidth: true
                Accessible.name: nameRow.label
                Accessible.description: nameRow.accessibleDescription
                validation: nameRow.validation
                text: root.draftName
                onTextEdited: root.draftName = text
            }
        }
        IAButton {
            text: qsTr("Save")
            tone: IA.Presentation.Primary
            enabled: root.trimmedName.length > 0 && root.trimmedName !== root.savedName
            onClicked: {
                root.savedName = root.trimmedName
                root.draftName = root.savedName
            }
        }
        IALabel {
            Layout.fillWidth: true
            textFormat: Text.PlainText
            text: qsTr("Saved name: %1").arg(root.savedName)
        }
    }
}
```

The example saves in memory. In an application, keep the draft separate
from persisted data and update the saved value when the write succeeds.
`IAFieldRow` places its children in the editor lane. Its `message` appears
below `description`, so the help stays visible with an error. Bind the row and field to the same validation
result so the explanation and outline agree. IA does not validate your data.

## Choose a control

| # | User intent | Control and usage |
|---|---|---|
| 1 | Run a command | `IAButton` for a labeled action. Use `IAToolButton` in a compact toolbar; give icon-only actions meaningful `text` and `Accessible.name`. |
| 2 | Edit a value | `IAFieldRow` with an `IATextField` or `IAComboBox`. Use `IASettingsRow` for a preference with a separate label, description and control. |
| 3 | Toggle a setting | `IASwitch` for an immediate change. Use `IACheckBox` for independent choices in a form, such as items to include in an export. |
| 4 | Choose one value | `IARadioButton` for visible alternatives, `IASegmentedControl` for a short set of peers, or `IAComboBox` for a longer list. |
| 5 | Change pages | `IATabBar` with `IATabButton` children. Bind a `StackLayout`'s `currentIndex` to the bar's `currentIndex`. |
| 6 | Select an item | `IAItemDelegate` in a `ListView`. Bind `highlighted` to the selection; use `selectionMark` when the committed choice differs from the navigation highlight. |
| 7 | Adjust or display a number | `IASlider` for input, `IAValueSlider` for a setting with a label and formatted value, `IAProgressBar` for a readout. Set `from`, `to` and `value` in the same units. |
| 8 | Explain an outcome | `IAStatusBanner` for feedback within a populated page. `IAEmptyState` for an empty collection. Set `actionText` and handle `onActionRequested` for a next step. |
| 9 | Show more actions or request a decision | `IAMenu` for commands, `IAPopup` for custom transient content, `IADialog` for a decision or editing task. |

See [control coverage](docs/control-coverage.md) for the complete inventory
and [FoundationsPage.qml](examples/playground/FoundationsPage.qml) for live
examples using the same library.

### Write back on interaction

Bind values from the application model. Use interaction signals to write
back, so loading preferences or resetting a form does not trigger a save.
For example, place this row in a `ColumnLayout` using the form's imports:

```qml
IAFieldRow {
    id: schedule
    Layout.fillWidth: true
    label: qsTr("Delivery")
    property string frequency: "weekly"

    IAComboBox {
        Layout.fillWidth: true
        Accessible.name: schedule.label
        model: [
            { label: qsTr("Daily"), key: "daily" },
            { label: qsTr("Weekly"), key: "weekly" }
        ]
        textRole: "label"
        valueRole: "key"
        currentValue: schedule.frequency
        onActivated: schedule.frequency = currentValue
    }
}
```

Store the stable key, not the translated label or row number. A string
model needs no roles. For an editable combo, handle acceptance and add
custom values to your model. See [combo boxes](docs/appearance.md#combo-box).

For text use `onTextEdited`, for a slider use `onMoved`, and for a switch
use `onClicked` with `checked`. For segments, handle `activated(index)`
and use `setCurrentIndex(index)` when changing selection from code without
breaking an existing binding. [Segment and switch behavior](docs/appearance.md#segmented-choices-and-switch-rows)
also covers keyboard navigation and right-to-left layouts.

### Let the application decide

By default a choice changes itself, then reports it. When your application can
refuse, correct or delay a change, show its value instead:

```qml
IASwitch {
    text: qsTr("Always on top")
    controlled: true
    checked: settings.alwaysOnTop
    onCheckedRequested: value => settings.requestAlwaysOnTop(value)
}
```

Here `settings` is your own object. A tap, key, drag or accessible action asks
once. The switch keeps showing `checked` until your value changes, so ignoring a
request needs no code to undo it.

- `IACheckBox` and `IARadioButton` work the same way. For a `tristate` checkbox,
  bind `checkState` and handle `onCheckStateRequested`.
- Bind each radio to the same value, such as `checked: settings.delivery === "daily"`.
  A selected radio does not ask again. Set `autoExclusive: false` on one that can
  be turned off, including in a `ButtonGroup` that is not exclusive.
- Leave `checkable`, and a checkbox's `nextCheckState`, to the control. Read
  `checked` rather than a switch's `position`, which can keep a refused drag.
- A checkable `Action` keeps its own state. Use it or `controlled`, not both.

For an ordinary combo, set `keyed`, bind `selectedKey` and handle `onKeyRequested`:

```qml
IAComboBox {
    Accessible.name: qsTr("Position")
    model: [
        { label: qsTr("Top right"), key: "top-right" },
        { label: qsTr("Bottom right"), key: "bottom-right" }
    ]
    textRole: "label"
    valueRole: "key"
    keyed: true
    selectedKey: settings.position
    placeholderText: qsTr("Choose a position")
    onKeyRequested: key => settings.requestPosition(key)
}
```

The selection follows its key when rows move or reload. The placeholder shows
while no row has the key; an empty string is a key like any other. Give every row
a unique key, and use one type for all keys and `selectedKey`: Qt compares them,
and can treat values of different types as equal. Do not also assign `currentIndex`
or `currentValue`.

`onKeyRequested` runs once per choice, even of the row already selected. A choice
from the popup is reported after the popup has closed, so the handler may replace
the model; a key press on a closed combo is reported at once. Use its `key`
argument, not `currentValue`, which still holds your value. Editable combos ignore
`keyed`.

Keep the request handler tied to the same setting through dismissal. If you
reuse the combo for another setting in a popup close handler, a pending choice
can reach the new setting. Use a separate instance for each setting instead.

`IAValueSlider`, from `InterActive.Components`, is a settings row with a slider and
its value as text:

```qml
IAValueSlider {
    Layout.fillWidth: true
    label: qsTr("Auto-hide after")
    from: 500
    to: 5000
    stepSize: 100
    live: false
    value: settings.hideDelay
    valueText: qsTr("%1 s").arg((previewValue / 1000).toLocaleString(Qt.locale(), "f", 1))
    onValueRequested: value => settings.requestHideDelay(value)
}
```

With `live: false` a drag asks once, on release, and only if it ends at a different
value than it started from. Keys, and the wheel if you enable it, ask at each step.
`moved(value)` follows the handle in both modes. A canceled drag returns to your
value without a request; live changes you already accepted stay. The row's reset
options work as [described below](#show-changed-settings-and-offer-a-reset). Before
closing or applying, call `commitEdit(true)` on the row's `focusTarget`, which is
its slider, to finish a drag. If you switch to live mode during a deferred
drag, `commitEdit(false)` still reports an unpublished preview until the
next live change or the end of the drag.

Keep the row and its request handler tied to the same setting during a drag.
Finish the drag before reusing the row for a different setting. Updating
the value alone preserves the user's preview and does not cancel the drag.

### Act on a finished text edit

`onTextEdited` runs for every edit: typing, pasting, undo or Clear, but not keys
that leave the text alone. To save only finished edits, handle `onEditCommitted`
instead. This row goes in the form's `ColumnLayout`:

```qml
IAFieldRow {
    id: folder
    Layout.fillWidth: true
    label: qsTr("Download folder")
    property string path: "Downloads"

    IATextField {
        id: folderField
        Layout.fillWidth: true
        Accessible.name: folder.label
        text: folder.path
        showClear: true
        clearText: qsTr("Clear download folder")
        onEditCommitted: value => folder.path = value
    }
}
```

- Enter and focus loss publish an edit once. Leaving the field after Enter does
  not publish it again.
- Assigning different text to `text`, or calling `clear()`, replaces an edit in
  progress and is not published. This includes assignments in `onTextEdited`;
  use `onEditCommitted` to correct a finished value.
- `insert()`, `remove()`, `undo()` and `redo()` are native edits, even when your
  code calls them: they emit `textEdited` and are published like typing.
- Setting or removing `inputMask` can rewrite the text. Qt emits `textEdited` for
  that too, so `onTextEdited` runs, but the change is not published.
- Text that `validator` or `inputMask` does not accept yet, or that is still being
  composed with an input method, stays pending. `validation` only changes the look.
- Before closing, navigating or applying, call `folderField.commitEdit(true)`. It
  returns `true` when nothing is left unpublished. On `false`, keep the editor
  open: the draft is unfinished, or your handler started another edit.
- `commitEdit` reports on the user's edit, not on your data. Invalid text that your
  application supplied is not a pending edit, so before applying check
  `folderField.acceptableInput` as well.

`showClear` adds an undoable Clear, and `iconSource` a leading icon. Put your own
actions, such as Reveal for a password, in `trailingContent`. Set
`focusPolicy: Qt.NoFocus` on them, or pressing one takes focus and finishes the
edit.

### Show changed settings and offer a reset

`IASettingsRow` and `IAFieldRow` can mark a changed value and offer to reset
it. The row only asks: your application restores the value and decides when
the setting counts as modified. This row goes in the form's `ColumnLayout`:

```qml
IASettingsRow {
    id: alerts
    Layout.fillWidth: true
    label: qsTr("Always on top")
    description: qsTr("Display above fullscreen windows.")
    property bool value: true

    modified: value !== true
    showReset: true
    defaultText: qsTr("Default: on")
    focusTarget: alertsSwitch
    onResetRequested: value = true

    IASwitch {
        id: alertsSwitch
        Accessible.name: alerts.label
        Accessible.description: alerts.accessibleDescription
        checked: alerts.value
        onClicked: alerts.value = checked
    }
}
```

- `modified` shows a dot beside the label and, with `showReset`, the reset
  action. Keep `showReset` set for a resettable setting so its lane stays
  reserved and the editor doesn't move.
- `defaultText` is the whole tooltip, already translated. It appears for the
  reset action, and for the label or a keyboard-focused `focusTarget` while
  there is nothing to reset.
- Leave the value alone to refuse a reset. The marker, action and focus stay.
  To answer later, update the value when your operation completes.
- `focusTarget` receives focus when the action disappears while focused. Focus
  that has already moved elsewhere is left there.
- `accessibleDescription` combines help, default and validation for the editor.
  `resetText` replaces the accessible name "Reset <label>".

Both rows also take an `iconSource`, `descriptionContent` in place of plain
help, and `trailingContent` for your own action. Keep `description` set with
custom content: it still supplies the accessible text.

To try these rows, open the playground and scroll to **On-Screen Display**. The
**Choice handling** options there make the example decline changes or resets.

### Distinguish actions from validation

Use `tone: IA.Presentation.Primary` for the main action in a group. Leave
ordinary actions neutral. `Caution` calls attention to a consequential
action; `Destructive` suits a final deletion. Use `QuietDestructive` for
a secondary removal action alongside a primary one.

Use `validation` to describe the **result**: `IA.Presentation.None`,
`Valid`, `Warning` or `Invalid`. Give users text explaining the problem
and how to fix it. A warning about an input is different from a button
that performs a risky operation. See [status banners](docs/appearance.md#status-banner).

## Set the application appearance

With no input, controls use the light, compact profile. Give each
`QQmlEngine` one writer for `IA.Appearance.input`. For example, add these
members to the example `Window` and bind `darkMode` to your preference:

```qml
property bool darkMode: false
Binding {
    target: IA.Appearance
    property: "input"
    value: ({
        schemaVersion: 1,
        scheme: root.darkMode ? "dark" : "light",
        tokens: { colors: { accent: "#8657b8" } }
    })
}
```

Each update **replaces** the input. Include every preference you want to
keep. Omit `accent` to resume the profile accent; supply `{}` to reset all
application overrides. If C++ owns the input, send replacements there
instead of adding a second QML writer. Your app reads and persists system
preferences. See [application input](docs/appearance.md#application-input)
for the C++ example, supported fields and validation rules.

Let the palette derive text, outlines, hover, pressed and selected colors.
For custom surrounding content, read the finished roles such as
`IA.Appearance.colors.canvas` and `IA.Appearance.colors.text`. Avoid copying
resolved colors back into the input: that makes them explicit choices and
can prevent them from adapting to later changes.

For one exceptional control, use its IA properties, such as
`backgroundColor`, `fontPixelSize` or `controlRadius`. An explicit value
stays local even if it equals today's default. Assign `undefined` to reset
one supported override, or call `resetAppearance()` on the control to clear
all its local overrides. Neither changes the application profile. Use
[local appearance](docs/appearance.md#local-appearance) rather than Qt's
global palette or font to customize IA controls.

## Edit a draft in a dialog

Add `import QtQuick.Templates as T` to the form's imports. Put this dialog
inside the `Window` and call `renameDialog.open()` from a button. The
editor gets a fresh draft each time. Only **OK** writes it back.

```qml
IADialog {
    id: renameDialog
    parent: root.contentItem
    anchors.centerIn: parent
    title: qsTr("Rename folder")
    modal: true
    focus: true
    standardButtons: T.Dialog.Ok | T.Dialog.Cancel
    property string folderName: "Research"
    onAboutToShow: folderField.text = folderName
    onAccepted: folderName = folderField.text

    ColumnLayout {
        width: parent.width
        IATextField {
            id: folderField
            Layout.fillWidth: true
            Accessible.name: qsTr("Folder name")
        }
    }
}
```

Give the body one layout with a natural height. The dialog owns the
scrolling viewport, header and footer. Replacing `contentItem` or anchoring
the body's height to the viewport defeats that sizing. For a save that
can fail, use `T.Dialog.Apply`, handle `onApplied`, and call `accept()`
only after success. See [dialog composition](docs/appearance.md#dialog-composition).

For a menu, handle `IAMenuItem.onTriggered`. `shortcutText` displays a hint;
register the real shortcut in your app. Use `popupType: T.Popup.Item` for
an in-scene popup or `T.Popup.Window` to request a separate window. For a
combo box set `popup.popupType`. See [floating surfaces](docs/appearance.md#floating-surfaces).

## Let users pick a color

`IAColorWell` requests a change. The app owns `colorValue` and decides
what **Default** means. This example stores a folder color separately
from the application accent. Place the row in the form's `ColumnLayout`:

```qml
IASettingsRow {
    id: folder
    Layout.fillWidth: true
    label: qsTr("Folder color")
    property color tint: IA.Appearance.colors.accent

    IAColorWell {
        label: folder.label
        colorValue: folder.tint
        presets: [{ name: qsTr("Plum"), hex: "#8657b8" }]
        onColorSelected: value => folder.tint = value
        onDefaultRequested: folder.tint = Qt.binding(() => IA.Appearance.colors.accent)
        onCustomColorRequested: picker.open()
    }
    IAColorDialog {
        id: picker
        parentWindow: root
        title: folder.label
        colorValue: folder.tint
        onColorEdited: value => folder.tint = value
    }
}
```

Restoring the binding makes **Default** follow future accent changes.
The dialog edits live; closing keeps edits. For a transactional picker,
bind `IAColorEditor` to a draft in your own `IADialog` and commit on
acceptance. Set `customColors: false` to offer just presets and **Default**.
See [color well ownership](docs/appearance.md#color-well-ownership) and
the [playground picker adapter](examples/playground/PaletteColorPicker.qml).

## Layout and accessibility

- Let layouts allocate width and controls report their implicit height.
  Use `IA.Appearance.metrics.spacingS` or `spacingL` for gaps. A fixed
  32 px height can clip larger fonts and touch targets.
- Let `IASettingsRow` stack the control below its label at narrow widths, or
  when a wide editor leaves too little room for the text. Set `stacked` to
  choose yourself.
  For long forms, put the layout in an `IAScrollView` with a bounded
  viewport. Keep the same editors alive across reflow and theme changes.
- Give unlabeled controls an `Accessible.name`. Keep native keyboard and
  pointer handling intact. Check Tab order, visible focus, and whether a
  focused editor remains reachable after resizing.
- Use `LayoutMirroring` with `childrenInherit` on the source window for
  right-to-left layouts. Prefer `IA.Presentation.Trailing` for a switch at
  the logical end of a row. Avoid reversing its position a second time.

Try a narrow window, touch density, high contrast, reduced motion, larger
text and both popup hosts. The [playground options](docs/playground.md#running-the-playground)
and [live palette calibration](docs/playground.md#live-palette-calibration)
let you explore these settings. See [metrics](docs/appearance.md#metrics),
[typography](docs/appearance.md#typography) and [popup direction](docs/appearance.md#popup-direction)
for the underlying behavior.

## Troubleshooting

| # | Symptom | Check |
|---|---|---|
| 1 | `module "InterActive" is not installed` | Add the generated `qml` directory, or `InterActive_QML_IMPORT_PATH` for an installed package, to the engine **before** loading QML. Point at the parent of `InterActive`, not `src/controls`. |
| 2 | A type is unknown | Check the [module imports](#add-the-library) and [implemented controls](docs/control-coverage.md). For example, `IAFieldRow` needs `InterActive.Components`. |
| 3 | A theme update loses other preferences | Send a complete replacement map from one writer. Check `IA.Appearance.diagnostics`; a rejected envelope leaves the previous snapshot active. |
| 4 | One control ignores a new color | Check explicit overrides and `appearanceDiagnostics` on that control. Clear the override to follow the current profile. |
| 5 | A selection changes back | Update the model that supplies the binding in the user interaction handler. For colors, feed the accepted value back through `colorValue`. |

For the division of responsibilities between your application, Qt and IA,
see [architecture](docs/ARCHITECTURE.md#controls-and-ownership). Check
[known limits](README.md#known-limits) and [test coverage](docs/playground.md#test-coverage)
when evaluating a particular platform or interaction.
