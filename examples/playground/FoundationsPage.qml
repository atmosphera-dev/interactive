// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import InterActive
import InterActive.Components
import InterActive.Foundation as IA

Item {
    id: root
    objectName: "foundationsPage"
    property PlaygroundState fixtureState: PlaygroundState
    property bool windowPopups: false
    property var accentPresets: []
    signal accentPickerRequested()
    signal accentResetRequested()
    readonly property var collection: fixtureState.collections[fixtureState.collectionIndex]
    readonly property int previewCount: Math.min(collection.count,
        fixtureState.previewLimitIndex === 0 ? 10 : fixtureState.previewLimitIndex === 1 ? 50 : collection.count)
    readonly property real gutter: IA.Appearance.metrics.spacingXL + IA.Appearance.metrics.spacingM
    readonly property real inset: width < 2 * IA.Appearance.metrics.fieldWidth ? IA.Appearance.metrics.spacingL
        : IA.Appearance.metrics.spacingXL + IA.Appearance.metrics.spacingS
    readonly property real laneMinimum: Math.max(IA.Appearance.metrics.fieldWidth,
        21 * IA.Appearance.typography.controlSize, limit.implicitWidth, menuButton.implicitWidth)
    readonly property int columnCount: Math.max(1, Math.min(3,
        Math.floor((overview.width + gutter) / (laneMinimum + gutter))))
    readonly property bool menuOpen: mixedMenu.opened
    readonly property bool dialogOpen: editDialog.opened
    readonly property Item activePopupContent: editDialog.opened ? editDialog.contentItem
        : deliveryMenu.opened ? deliveryMenu.contentItem : mixedMenu.opened ? mixedMenu.contentItem : null
    readonly property list<Item> openPopupContents: {
        const contents = [];
        if (mixedMenu.opened)
            contents.push(mixedMenu.contentItem);
        if (deliveryMenu.opened)
            contents.push(deliveryMenu.contentItem);
        if (editDialog.opened)
            contents.push(editDialog.contentItem);
        if (deliveryCombo.popup.opened)
            contents.push(deliveryCombo.popup.contentItem);
        if (settingsExamples.openPopupContent)
            contents.push(settingsExamples.openPopupContent);
        return contents;
    }

    property bool reflowPending: false

    function isInOverview(item: Item): bool {
        let ancestor = item;
        while (ancestor && ancestor !== overview)
            ancestor = ancestor.parent;
        return ancestor !== null;
    }

    function scrollTo(position: real): void {
        scroller.contentY = Math.max(0, Math.min(position, scroller.contentHeight - scroller.height));
    }

    // Move only far enough to bring the item into view.
    function reveal(item: Item): void {
        if (!item || !item.visible || !isInOverview(item))
            return;
        const margin = IA.Appearance.metrics.spacingL;
        const top = item.mapToItem(scroller.contentItem, 0, 0).y;
        const bottom = top + item.height;
        if (top < scroller.contentY)
            scrollTo(top - margin);
        else if (bottom > scroller.contentY + scroller.height)
            scrollTo(Math.min(top - margin, bottom + margin - scroller.height));
    }

    // A clipped menu opener moves to the top, leaving room for the menu below.
    function revealMenuOpener(item: Item): void {
        const top = item.mapToItem(scroller.contentItem, 0, 0).y;
        if (top < scroller.contentY || top + item.height > scroller.contentY + scroller.height)
            scrollTo(top - IA.Appearance.metrics.spacingL);
    }

    function hasKeyboardFocus(item: Item): bool {
        const field = item as T.TextField;
        const control = item as T.Control;
        const reason = field ? field.focusReason : control ? control.focusReason : Qt.OtherFocusReason;
        return reason === Qt.TabFocusReason || reason === Qt.BacktabFocusReason
            || reason === Qt.ShortcutFocusReason;
    }

    // Pointer focus arrives on press: scrolling then would move the control
    // away from the pointer before release.
    function revealKeyboardFocus(): void {
        const item = root.Window.window ? root.Window.window.activeFocusItem : null;
        if (hasKeyboardFocus(item))
            reveal(item);
    }

    function revealActiveFocus(): void {
        if (root.Window.window)
            reveal(root.Window.window.activeFocusItem);
    }

    function revealAfterReflow(): void {
        reflowPending = false;
        revealActiveFocus();
    }

    Connections {
        target: root.Window.window
        function onActiveFocusItemChanged(): void { Qt.callLater(root.revealKeyboardFocus); }
    }

    // afterAnimating follows the window's polish pass, so item positions
    // reflect the new columns and wrapped text.
    Connections {
        target: root.Window.window
        enabled: root.reflowPending
        function onAfterAnimating(): void { root.revealAfterReflow(); }
    }

    onColumnCountChanged: reflowPending = true

    function selectCollection(index: int): void {
        fixtureState.collectionIndex = index;
        fixtureState.rowSelected = true;
    }

    function inspectCollection(): void {
        fixtureState.rowSelected = true;
        fixtureState.selectedTab = 1;
    }

    function openMenu(): void {
        revealMenuOpener(menuButton);
        mixedMenu.open();
    }
    function openDialog(): void {
        if (!editDialog.visible) {
            fixtureState.beginDialog();
            editDialog.open();
        }
    }

    IAScrollView {
        id: scrollView
        anchors.fill: parent
        backgroundColor: IA.Appearance.colors.content
        clip: true
        Flickable {
            id: scroller
            objectName: "overviewScroll"
            contentWidth: width
            contentHeight: overview.implicitHeight + 2 * IA.Appearance.metrics.spacingXL
            onWidthChanged: root.reflowPending = true
            onHeightChanged: root.reflowPending = true
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: overview
                x: root.inset
                y: IA.Appearance.metrics.spacingXL
                width: Math.max(0, scroller.width - 2 * root.inset)
                spacing: IA.Appearance.metrics.spacingXL
                GridLayout {
                    objectName: "board"
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    columns: root.columnCount
                    uniformCellWidths: true
                    columnSpacing: root.gutter
                    rowSpacing: IA.Appearance.metrics.spacingXL
                    ColumnLayout {
                        objectName: "profileLane"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignTop
                        spacing: IA.Appearance.metrics.spacingXL
                        Specimen {
                            divided: false
                            title: "Buttons"
                            Flow {
                                Layout.fillWidth: true
                                spacing: IA.Appearance.metrics.spacingS
                                IAButton {
                                    objectName: "editProfile"
                                    text: "Edit"
                                    Accessible.name: "Edit profile"
                                    icon.source: "icons/edit.svg"
                                    highlighted: true
                                    onClicked: root.openDialog()
                                }
                                IAButton {
                                    objectName: "pinButton"
                                    text: root.fixtureState.pinned ? "Unpin" : "Pin"
                                    Accessible.name: text + " collection"
                                    enabled: root.fixtureState.collectionVisible
                                    onClicked: root.fixtureState.pinned = !root.fixtureState.pinned
                                }
                                IAButton {
                                    objectName: "removeButton"
                                    text: root.fixtureState.collectionVisible ? "Remove" : "Restore"
                                    Accessible.name: text + " preview"
                                    tone: root.fixtureState.collectionVisible ? IA.Presentation.QuietDestructive : IA.Presentation.Neutral
                                    onClicked: root.fixtureState.collectionVisible = !root.fixtureState.collectionVisible
                                }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: IA.Appearance.metrics.spacingS
                                IAButton {
                                    objectName: "applyButton"
                                    text: "Apply"
                                    highlighted: true
                                    enabled: root.fixtureState.validDraft && root.fixtureState.dirty
                                    onClicked: root.fixtureState.applyDraft()
                                }
                                IAButton {
                                    objectName: "resetButton"
                                    text: "Reset"
                                    enabled: root.fixtureState.dirty
                                    onClicked: root.fixtureState.resetDraft()
                                }
                                GalleryLabel {
                                    objectName: "draftStatus"
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                    Layout.alignment: Qt.AlignVCenter
                                    text: root.fixtureState.dirty ? "Unapplied changes" : "Up to date"
                                    wrapMode: Text.Wrap
                                    fontPixelSize: IA.Appearance.typography.supportingSize
                                    foregroundColor: IA.Appearance.colors.secondaryText
                                }
                            }
                        }
                        Specimen {
                            title: "Text fields"
                            IAFieldRow {
                                Layout.fillWidth: true
                                label: "Display name"
                                IATextField {
                                    objectName: "nameField"
                                    Layout.fillWidth: true
                                    text: root.fixtureState.draftName
                                    selectByMouse: true
                                    Accessible.name: "Display name"
                                    onTextEdited: root.fixtureState.draftName = text
                                }
                            }
                            IAFieldRow {
                                Layout.fillWidth: true
                                label: "Email address"
                                validation: emailField.validation
                                message: emailField.validation === IA.Presentation.Invalid ? "Use a name@example.test address." : ""
                                IATextField {
                                    id: emailField
                                    objectName: "emailField"
                                    Layout.fillWidth: true
                                    text: root.fixtureState.draftEmail
                                    selectByMouse: true
                                    Accessible.name: "Example address"
                                    validation: text.endsWith("@example.test") && text.indexOf("@") > 0
                                        ? IA.Presentation.None : IA.Presentation.Invalid
                                    onTextEdited: root.fixtureState.draftEmail = text
                                }
                            }
                        }
                        Specimen {
                            title: "Choices"
                            IACheckBox {
                                objectName: "choiceCheck"
                                Layout.fillWidth: true
                                text: "Include research notes"
                                checked: root.fixtureState.optIn
                                onClicked: root.fixtureState.optIn = checked
                            }
                            IASettingsRow {
                                Layout.fillWidth: true
                                label: "Notifications"
                                stacked: false
                                IASwitch {
                                    objectName: "choiceSwitch"
                                    Accessible.name: "Notifications"
                                    checked: root.fixtureState.notifications
                                    onClicked: root.fixtureState.notifications = checked
                                }
                            }
                            IAFieldRow {
                                Layout.fillWidth: true
                                label: "Delivery schedule"
                                IAComboBox {
                                    id: deliveryCombo
                                    objectName: "deliveryCombo"
                                    Layout.fillWidth: true
                                    Accessible.name: "Delivery schedule"
                                    textRole: "text"
                                    valueRole: "value"
                                    model: [{text:"Daily",value:"daily"},{text:"Weekly",value:"weekly"}]
                                    currentValue: root.fixtureState.delivery
                                    popup.popupType: root.windowPopups ? T.Popup.Window : T.Popup.Item
                                    onActivated: root.fixtureState.delivery = currentValue
                                }
                            }
                            Flow {
                                Layout.fillWidth: true
                                spacing: IA.Appearance.metrics.spacingL
                                IARadioButton {
                                    objectName: "dailyRadio"
                                    text: "Daily"
                                    checked: root.fixtureState.delivery === "daily"
                                    onClicked: root.fixtureState.delivery = "daily"
                                }
                                IARadioButton {
                                    objectName: "weeklyRadio"
                                    text: "Weekly"
                                    checked: root.fixtureState.delivery === "weekly"
                                    onClicked: root.fixtureState.delivery = "weekly"
                                }
                            }
                        }
                    }
                    ColumnLayout {
                        objectName: "previewLane"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignTop
                        spacing: IA.Appearance.metrics.spacingXL
                        Specimen {
                            divided: root.columnCount === 1
                            title: "Tabs and segmented choices"
                            IATabBar {
                                objectName: "previewTabs"
                                property bool initialized: false
                                Layout.fillWidth: true
                                currentIndex: root.fixtureState.selectedTab
                                Component.onCompleted: initialized = true
                                onCurrentIndexChanged: {
                                    if (initialized && currentIndex >= 0)
                                        root.fixtureState.selectedTab = currentIndex;
                                }
                                // The native list consumes the arrow press and moves focus with
                                // OtherFocusReason; the release still reaches the tab bar.
                                Keys.onReleased: event => {
                                    if (event.key === Qt.Key_Left || event.key === Qt.Key_Right)
                                        root.revealActiveFocus();
                                    event.accepted = false;
                                }
                                IATabButton { text: "Collection" }
                                IATabButton { text: "Details" }
                            }
                            IASegmentedControl {
                                id: limit
                                objectName: "previewLimit"
                                Layout.fillWidth: true
                                Accessible.name: "Preview limit"
                                currentIndex: root.fixtureState.previewLimitIndex
                                onActivated: index => root.fixtureState.previewLimitIndex = index
                                IASegmentedButton { text: "10" }
                                IASegmentedButton { text: "50" }
                                IASegmentedButton { text: "All" }
                            }
                            GalleryLabel {
                                objectName: "previewCount"
                                Layout.fillWidth: true
                                text: root.fixtureState.collectionVisible ? "Previewing " + root.previewCount
                                    + " of " + root.collection.count + " items" : "No items to preview"
                                fontPixelSize: IA.Appearance.typography.supportingSize
                                foregroundColor: IA.Appearance.colors.secondaryText
                                wrapMode: Text.Wrap
                            }
                        }
                        Specimen {
                            title: "Values"
                            RowLayout {
                                Layout.fillWidth: true
                                GalleryLabel { objectName: "valueLabel"; Layout.fillWidth: true; text: "Preview level" }
                                GalleryLabel {
                                    objectName: "valueReadout"
                                    text: Math.round(root.fixtureState.previewValue) + "%"
                                    fontWeight: IA.Appearance.typography.emphasisWeight
                                }
                            }
                            IASlider {
                                objectName: "valueSlider"
                                Layout.fillWidth: true
                                from: 0
                                to: 100
                                stepSize: 1
                                value: root.fixtureState.previewValue
                                Accessible.name: "Preview level"
                                onMoved: root.fixtureState.previewValue = value
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                GalleryLabel { objectName: "progressLabel"; Layout.fillWidth: true; text: "Progress" }
                                GalleryLabel {
                                    objectName: "progressReadout"
                                    text: root.fixtureState.collectionVisible
                                        ? Math.round(root.previewCount * root.fixtureState.previewValue / 100) + " of " + root.previewCount
                                        : "No collection"
                                    fontPixelSize: IA.Appearance.typography.supportingSize
                                    foregroundColor: IA.Appearance.colors.secondaryText
                                }
                            }
                            IAProgressBar {
                                objectName: "progressPreview"
                                Layout.fillWidth: true
                                from: 0
                                to: 100
                                value: root.fixtureState.previewValue
                                Accessible.name: "Preview progress"
                            }
                            IASettingsRow {
                                Layout.fillWidth: true
                                label: "Accent color"
                                stacked: false
                                IAColorWell {
                                    objectName: "previewAccentWell"
                                    label: "Accent color"
                                    presets: root.accentPresets
                                    colorValue: IA.Appearance.colors.accent
                                    onColorSelected: value => root.fixtureState.setAppearanceToken("colors", "accent", value)
                                    onDefaultRequested: root.accentResetRequested()
                                    onCustomColorRequested: root.accentPickerRequested()
                                }
                            }
                        }
                        Specimen {
                            title: root.fixtureState.selectedTab === 0 ? "Toolbar and list rows" : "Collection details"
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: IA.Appearance.metrics.spacingXS
                                visible: root.fixtureState.collectionVisible
                                IAToolButton {
                                    objectName: "inspectTool"
                                    text: root.fixtureState.selectedTab === 0 ? "Inspect collection" : "Show collections"
                                    Accessible.name: text
                                    icon.source: root.fixtureState.selectedTab === 0 ? IA.Appearance.icons.search : "icons/folder.svg"
                                    display: T.AbstractButton.IconOnly
                                    onClicked: {
                                        if (root.fixtureState.selectedTab === 0)
                                            root.inspectCollection();
                                        else
                                            root.fixtureState.selectedTab = 0;
                                    }
                                }
                                IAToolButton {
                                    objectName: "pinTool"
                                    text: root.fixtureState.pinned ? "Unpin collection" : "Pin collection"
                                    Accessible.name: text
                                    icon.source: "icons/pin.svg"
                                    display: T.AbstractButton.IconOnly
                                    checkable: true
                                    checked: root.fixtureState.pinned
                                    onClicked: root.fixtureState.pinned = checked
                                }
                                IAToolButton {
                                    objectName: "removeTool"
                                    text: "Remove preview"
                                    Accessible.name: text
                                    icon.source: "icons/remove.svg"
                                    display: T.AbstractButton.IconOnly
                                    onClicked: root.fixtureState.collectionVisible = false
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: IA.Appearance.metrics.spacingXS
                                visible: root.fixtureState.collectionVisible && root.fixtureState.selectedTab === 0
                                Repeater {
                                    model: root.fixtureState.collections
                                    IAItemDelegate {
                                        required property int index
                                        required property var modelData
                                        objectName: index === 1 ? "listRow" : "collectionRow" + index
                                        Layout.fillWidth: true
                                        icon.source: "icons/folder.svg"
                                        text: modelData.name
                                        Accessible.name: modelData.name + ", " + modelData.count + " items"
                                        highlighted: root.fixtureState.rowSelected && index === root.fixtureState.collectionIndex
                                        onClicked: root.selectCollection(index)
                                    }
                                }
                            }
                            GalleryLabel {
                                Layout.fillWidth: true
                                objectName: "selectionInspector"
                                visible: root.fixtureState.collectionVisible
                                text: root.fixtureState.selectedTab === 1
                                    ? root.collection.name + "\n" + root.collection.count + " reference items. Delivery: " + root.fixtureState.delivery + "."
                                    : root.fixtureState.rowSelected ? "Selected: " + root.collection.name + " (" + root.collection.count + " items)"
                                        : "Select a collection to inspect it."
                                foregroundColor: IA.Appearance.colors.secondaryText
                                fontPixelSize: IA.Appearance.typography.supportingSize
                                wrapMode: Text.Wrap
                            }
                            IAEmptyState {
                                objectName: "removedPreview"
                                Layout.fillWidth: true
                                visible: !root.fixtureState.collectionVisible
                                title: "Preview removed"
                                description: "Restore to preview " + root.collection.name + " again."
                                actionText: "Restore preview"
                                onActionRequested: root.fixtureState.collectionVisible = true
                            }
                        }
                    }
                    ColumnLayout {
                        objectName: "actionsLane"
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignTop
                        spacing: IA.Appearance.metrics.spacingXL
                        Specimen {
                            divided: root.columnCount < 3
                            title: "Menu"
                            IAButton {
                                id: menuButton
                                objectName: "menuButton"
                                text: "Collection actions"
                                icon.source: "icons/folder.svg"
                                onClicked: root.openMenu()
                            }
                            GalleryLabel {
                                objectName: "collectionSummary"
                                Layout.fillWidth: true
                                text: root.collection.name + (root.fixtureState.collectionVisible
                                    ? " / " + root.collection.count + " items" + (root.fixtureState.pinned ? " / Pinned" : "")
                                    : " / Preview removed")
                                foregroundColor: IA.Appearance.colors.secondaryText
                                wrapMode: Text.Wrap
                            }
                        }
                        Specimen {
                            title: "Dialog"
                            IAToolButton {
                                id: dialogButton
                                objectName: "dialogButton"
                                text: "Edit profile"
                                icon.source: "icons/edit.svg"
                                display: T.AbstractButton.TextBesideIcon
                                onClicked: root.openDialog()
                            }
                            IAStatusBanner {
                                Layout.fillWidth: true
                                title: "Committed profile"
                                message: root.fixtureState.committedSummary
                                objectName: "committedSummary"
                            }
                        }
                        Specimen {
                            title: "Feedback"
                            IAStatusBanner {
                                objectName: "profileFeedback"
                                Layout.fillWidth: true
                                iconSource: !root.fixtureState.dirty ? IA.Appearance.icons.check : "icons/edit.svg"
                                validation: !root.fixtureState.validDraft ? IA.Presentation.Invalid
                                    : root.fixtureState.dirty ? IA.Presentation.Warning : IA.Presentation.Valid
                                message: !root.fixtureState.validDraft ? "Check your name and email address."
                                    : root.fixtureState.dirty ? "Profile changes pending" : "Preferences saved"
                            }
                        }
                    }
                }
                GridLayout {
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    columns: root.columnCount
                    uniformCellWidths: true
                    columnSpacing: root.gutter
                    rowSpacing: IA.Appearance.metrics.spacingXL
                        Specimen {
                            Layout.alignment: Qt.AlignTop
                            title: "Type and surfaces"
                            IAPane {
                                Layout.fillWidth: true
                                backgroundColor: IA.Appearance.colors.content
                                contentItem: ColumnLayout {
                                    spacing: IA.Appearance.metrics.spacingM
                                    GalleryLabel {
                                        Layout.fillWidth: true
                                        text: "A place for the details"
                                        fontPixelSize: IA.Appearance.typography.headingSize
                                        wrapMode: Text.Wrap
                                    }
                                    GalleryLabel {
                                        Layout.fillWidth: true
                                        text: "Quiet type, fine separators and flat surfaces. The controls do the talking."
                                        wrapMode: Text.Wrap
                                    }
                                    GalleryLabel {
                                        Layout.fillWidth: true
                                        text: "Supporting text / 0, 1, 128, 12860\nCaf\u0065\u0301 / \u65e5\u672c\u8a9e / \u0627\u0644\u0639\u0631\u0628\u064a\u0629 / ID-128"
                                        fontPixelSize: IA.Appearance.typography.supportingSize
                                        foregroundColor: IA.Appearance.colors.secondaryText
                                        wrapMode: Text.Wrap
                                    }
                                }
                            }
                            IAFrame {
                                Layout.fillWidth: true
                                contentItem: GalleryLabel {
                                    text: "Frame\nA boundary when the content needs one."
                                    wrapMode: Text.Wrap
                                }
                            }
                            IAPane {
                                Layout.fillWidth: true
                                backgroundColor: IA.Appearance.colors.inverseSurface
                                contentItem: GalleryLabel {
                                    text: "Inverse surface\nA local surface, not a second theme."
                                    foregroundColor: IA.Appearance.colors.inverseText
                                    wrapMode: Text.Wrap
                                }
                            }
                        }
                        Specimen {
                            Layout.alignment: Qt.AlignTop
                            title: "Solid semantic buttons"
                            description: "Solid fills from the shared palette. Click a sample to compare."
                            Flow {
                                objectName: "opencodeReferenceRow"
                                Layout.fillWidth: true
                                spacing: IA.Appearance.metrics.spacingS
                                Repeater {
                                    model: [
                                        {key: "blue", name: "Primary", tone: IA.Presentation.Primary},
                                        {key: "amber", name: "Caution", tone: IA.Presentation.Caution},
                                        {key: "rose", name: "Danger", tone: IA.Presentation.Destructive}
                                    ]
                                    ColumnLayout {
                                        id: reference
                                        required property var modelData
                                        readonly property color effectiveColor: sample.backgroundColor
                                        width: implicitWidth
                                        height: implicitHeight
                                        spacing: IA.Appearance.metrics.spacingXS
                                        IAButton {
                                            id: sample
                                            objectName: "opencode-" + reference.modelData.key
                                            Layout.alignment: Qt.AlignHCenter
                                            text: "Sample"
                                            tone: reference.modelData.tone
                                            Accessible.name: "Select " + reference.modelData.name + " semantic sample"
                                            onClicked: root.fixtureState.colorReference = reference.modelData.name + " " + String(reference.effectiveColor).toUpperCase()
                                        }
                                        GalleryLabel {
                                            Layout.alignment: Qt.AlignHCenter
                                            text: reference.modelData.name
                                            fontPixelSize: IA.Appearance.typography.supportingSize
                                        }
                                        GalleryLabel {
                                            objectName: "opencode-color-" + reference.modelData.key
                                            Layout.alignment: Qt.AlignHCenter
                                            text: String(reference.effectiveColor).toUpperCase()
                                            fontPixelSize: IA.Appearance.typography.supportingSize
                                            foregroundColor: IA.Appearance.colors.secondaryText
                                        }
                                    }
                                }
                            }
                            IAPane {
                                objectName: "semanticSuccessPreview"
                                Layout.fillWidth: true
                                backgroundColor: IA.Appearance.colors.successSurface
                                contentItem: ColumnLayout {
                                    spacing: IA.Appearance.metrics.spacingXS
                                    GalleryLabel {
                                        objectName: "semanticSuccessText"
                                        Layout.fillWidth: true
                                        text: "Saved successfully"
                                        foregroundColor: IA.Appearance.colors.successText
                                        wrapMode: Text.Wrap
                                    }
                                    RowLayout {
                                        objectName: "semanticSuccessSwatchRow"
                                        Layout.fillWidth: true
                                        spacing: IA.Appearance.metrics.spacingS
                                        Rectangle {
                                            objectName: "semanticSuccessSwatch"
                                            Layout.fillHeight: true
                                            Layout.preferredWidth: IA.Appearance.metrics.iconSize
                                            Layout.preferredHeight: IA.Appearance.metrics.iconSize
                                            color: IA.Appearance.colors.success
                                        }
                                        GalleryLabel {
                                            objectName: "semanticSuccessReadout"
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            verticalAlignment: Text.AlignVCenter
                                            text: "Success " + String(IA.Appearance.colors.success).toUpperCase()
                                            foregroundColor: IA.Appearance.colors.successText
                                            fontPixelSize: IA.Appearance.typography.supportingSize
                                            wrapMode: Text.Wrap
                                        }
                                    }
                                }
                            }
                            GalleryLabel {
                                objectName: "opencodeSelection"
                                Layout.fillWidth: true
                                text: root.fixtureState.colorReference.length > 0
                                    ? "Selected: " + root.fixtureState.colorReference : "No color selected"
                                foregroundColor: IA.Appearance.colors.secondaryText
                                wrapMode: Text.Wrap
                            }
                        }
                        Specimen {
                            Layout.alignment: Qt.AlignTop
                            title: "State shelf"
                            Flow {
                                Layout.fillWidth: true
                                spacing: IA.Appearance.metrics.spacingS
                                IAButton { text: "Disabled"; enabled: false }
                                IAButton {
                                    text: "Primary"
                                    tone: IA.Presentation.Primary
                                    enabled: root.fixtureState.collectionVisible
                                    onClicked: {
                                        root.fixtureState.rowSelected = true;
                                        root.fixtureState.selectedTab = 0;
                                    }
                                }
                                IAButton {
                                    text: "Remove"
                                    Accessible.name: "Remove preview"
                                    tone: IA.Presentation.Destructive
                                    enabled: root.fixtureState.collectionVisible
                                    onClicked: root.fixtureState.collectionVisible = false
                                }
                            }
                            IATextField {
                                Layout.fillWidth: true
                                text: "Read-only reference"
                                readOnly: true
                                selectByMouse: true
                                Accessible.name: "Read-only reference"
                            }
                            IAFieldRow {
                                Layout.fillWidth: true
                                label: "Invalid specimen"
                                message: "An example of application-supplied validation."
                                validation: IA.Presentation.Invalid
                                IATextField {
                                    Layout.fillWidth: true
                                    text: "not-an-address"
                                    validation: IA.Presentation.Invalid
                                    Accessible.name: "Invalid specimen"
                                }
                            }
                            IAButton {
                                id: customButton
                                objectName: "customPurpleButton"
                                text: "Local purple"
                                enabled: root.fixtureState.collectionVisible
                                backgroundColor: IA.Appearance.contrast === "high" ? "#6A3D99" : "#8657B8"
                                controlRadius: 9
                                fontPixelSize: 15
                                onClicked: root.fixtureState.pinned = !root.fixtureState.pinned
                            }
                            GalleryLabel {
                                Layout.fillWidth: true
                                text: "A local color, radius and type size. Reset removes those overrides and resumes application defaults."
                                foregroundColor: IA.Appearance.colors.secondaryText
                                wrapMode: Text.Wrap
                            }
                            IAButton {
                                objectName: "resetLocalAppearance"
                                text: "Reset local appearance"
                                onClicked: customButton.resetAppearance()
                            }
                            IAToolButton {
                                id: tipButton
                                text: "About this shelf"
                                Accessible.description: "Hover or focus for a tooltip."
                                IAToolTip {
                                    parent: tipButton
                                    visible: tipButton.hovered || tipButton.visualFocus
                                    text: "These are real IA controls, not painted state replicas."
                                }
                            }
                        }
                }
                SettingsExamples {
                    id: settingsExamples
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    columns: root.columnCount
                    columnSpacing: root.gutter
                    windowPopups: root.windowPopups
                }
            }
        }
    }

    Shortcut {
        sequence: "Ctrl+E"
        context: Qt.ApplicationShortcut
        enabled: !root.dialogOpen
        onActivated: root.openDialog()
    }

    IAMenu {
        id: mixedMenu
        objectName: "mixedMenu"
        parent: menuButton
        y: menuButton.height
        width: Math.min(280, root.width - 2 * IA.Appearance.metrics.spacingS)
        margins: IA.Appearance.metrics.spacingS
        popupType: root.windowPopups ? T.Popup.Window : T.Popup.Item
        IAMenuItem {
            objectName: "menuInspectCollection"
            text: "Inspect collection"
            icon.source: IA.Appearance.icons.search
            enabled: root.fixtureState.collectionVisible
            onTriggered: root.inspectCollection()
        }
        IAMenuItem {
            objectName: "menuEditProfile"
            text: "Edit profile"
            icon.source: "icons/edit.svg"
            shortcutText: "Ctrl+E"
            onTriggered: root.openDialog()
        }
        IAMenuItem {
            objectName: "menuPinCollection"
            text: "Pin collection"
            enabled: root.fixtureState.collectionVisible
            checkable: true
            checked: root.fixtureState.pinned
            onTriggered: root.fixtureState.pinned = checked
        }
        IAMenu {
            id: deliveryMenu
            objectName: "deliverySubmenu"
            title: "Delivery"
            popupType: root.windowPopups ? T.Popup.Window : T.Popup.Item
            IAMenuItem {
                text: "Daily"
                checkable: true
                autoExclusive: true
                checked: root.fixtureState.delivery === "daily"
                onTriggered: root.fixtureState.delivery = "daily"
            }
            IAMenuItem {
                text: "Weekly"
                checkable: true
                autoExclusive: true
                checked: root.fixtureState.delivery === "weekly"
                onTriggered: root.fixtureState.delivery = "weekly"
            }
        }
        IAMenuSeparator {}
        IAMenuItem { text: "Export (unavailable)"; enabled: false }
        IAMenuItem {
            objectName: "menuRemoveCollection"
            text: root.fixtureState.collectionVisible ? "Remove preview" : "Restore preview"
            icon.source: root.fixtureState.collectionVisible ? "icons/remove.svg" : "icons/restore.svg"
            tone: root.fixtureState.collectionVisible ? IA.Presentation.Destructive : IA.Presentation.Neutral
            onTriggered: root.fixtureState.collectionVisible = !root.fixtureState.collectionVisible
        }
    }

    IADialog {
        id: editDialog
        objectName: "editDialog"
        parent: root
        anchors.centerIn: parent
        width: Math.min(440, root.width - 2 * IA.Appearance.metrics.spacingS)
        margins: IA.Appearance.metrics.spacingS
        title: "Edit profile"
        modal: true
        focus: true
        popupType: root.windowPopups ? T.Popup.Window : T.Popup.Item
        standardButtons: T.Dialog.Apply | T.Dialog.Cancel
        onApplied: {
            if (root.fixtureState.applyDialog())
                accept();
        }
        onRejected: root.fixtureState.cancelDialog()
        ColumnLayout {
            id: dialogForm
            width: parent.width
            spacing: IA.Appearance.metrics.spacingL
            GalleryLabel {
                Layout.fillWidth: true
                text: "Apply saves these details and your current preferences."
                foregroundColor: IA.Appearance.colors.secondaryText
                wrapMode: Text.Wrap
            }
            IAFieldRow {
                Layout.fillWidth: true
                label: "Display name"
                IATextField {
                    objectName: "dialogNameField"
                    Layout.fillWidth: true
                    text: root.fixtureState.dialogName
                    selectByMouse: true
                    Accessible.name: "Dialog display name"
                    onTextEdited: root.fixtureState.dialogName = text
                }
            }
            IAFieldRow {
                Layout.fillWidth: true
                label: "Email address"
                IATextField {
                    objectName: "dialogEmailField"
                    Layout.fillWidth: true
                    text: root.fixtureState.dialogEmail
                    selectByMouse: true
                    Accessible.name: "Dialog example address"
                    onTextEdited: root.fixtureState.dialogEmail = text
                }
            }
            GalleryLabel {
                Layout.fillWidth: true
                visible: !root.fixtureState.validDialog
                text: "Enter a display name and a name@example.test address to apply."
                foregroundColor: IA.Appearance.colors.errorText
                wrapMode: Text.Wrap
            }
        }
    }
}
