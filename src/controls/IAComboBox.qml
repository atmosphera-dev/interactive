// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Templates as T
import InterActive.Foundation as IA

T.ComboBox {
    id: control
    property bool inherited: false
    property color leadingColor: "transparent"
    property real popupMargins: IA.Appearance.metrics.spacingS
    readonly property real _sourceWindowHeight: Window.height
    property alias backgroundColor: appearance.backgroundColor
    property alias foregroundColor: appearance.foregroundColor
    property alias hoverBackgroundColor: appearance.hoverBackgroundColor
    property alias pressedBackgroundColor: appearance.pressedBackgroundColor
    property alias disabledBackgroundColor: appearance.disabledBackgroundColor
    property alias disabledForegroundColor: appearance.disabledForegroundColor
    property alias borderColor: appearance.borderColor
    property alias disabledBorderColor: appearance.disabledBorderColor
    property alias focusColor: appearance.focusColor
    property alias controlRadius: appearance.controlRadius
    property alias fontFamily: appearance.fontFamily
    property alias fontPixelSize: appearance.fontPixelSize
    property alias fontWeight: appearance.fontWeight
    property alias minimumHeight: appearance.minimumHeight
    readonly property alias appearanceDiagnostics: appearance.diagnostics
    function resetAppearance(): void { appearance.resetOverrides(); }

    // Opt-in for ordinary combos: the application owns the choice. Bind
    // selectedKey, leave currentIndex and currentValue alone, and answer
    // keyRequested. Every row needs valueRole, with a unique value.
    property bool keyed: false
    property var selectedKey
    // Shown while no row holds selectedKey. An empty key or caption is a choice.
    property string placeholderText
    // The user's proposal. It follows dismissal, so the handler may replace
    // the model or this control.
    signal keyRequested(var key)

    // Settled only once complete: a passing keyed state during creation would
    // leave an editable combo selecting by value.
    property bool _complete: false
    readonly property bool _keyed: _complete && keyed && !editable
    readonly property bool _keyMissing: _keyed && (currentIndex < 0 || currentIndex >= count)
    readonly property AbstractItemModel _rows: _keyed ? (model as AbstractItemModel) : null
    // highlightedIndex keeps its row number when rows change under it.
    property var _highlightedKey
    property bool _requestPending: false
    property var _requestedKey
    // The popup in use, learned without creating a deferred one.
    property T.Popup _openPopup: null
    // A touched row has no highlight until it is released.
    property Item _heldRow: null
    property int _heldIndex: -1
    property var _heldKey
    property Item _popupContent: null
    property bool _cancelingPress: false

    function _reconcileSelection(): void {
        if (!_keyed)
            return;
        // Qt skips an equal value, which would keep an index without a key.
        if (selectedKey === undefined && currentIndex >= 0)
            currentValue = null;
        currentValue = selectedKey;
    }
    function _captureHighlight(): void {
        const open = _keyed && highlightedIndex >= 0;
        _highlightedKey = open ? valueAt(highlightedIndex) : undefined;
        if (open)
            _openPopup = popup;
    }
    function _holdRow(row: Item, index: int): void {
        const held = _keyed && row !== null;
        _heldRow = held ? row : null;
        _heldIndex = held ? index : -1;
        _heldKey = held ? valueAt(index) : undefined;
        if (held)
            _openPopup = popup;
    }
    function _rowReplaced(index: int, key: var): bool {
        // Qt's lookup covers values which JavaScript wraps anew on each read.
        return index >= 0 && valueAt(index) !== key && indexOfValue(key) !== index;
    }
    function _dismissReplacedChoice(): void {
        if (_keyed && _openPopup && (_rowReplaced(highlightedIndex, _highlightedKey)
                || (_heldRow !== null && _rowReplaced(_heldIndex, _heldKey))))
            _openPopup.close();
    }
    // Qt takes a closing popup out of its window before hiding it, so a pressed
    // row keeps its grab and its release would still activate. Disabling the
    // rows while they are in the window cancels a mouse or touch press.
    function _cancelRowPress(): void {
        if (!_keyed || !_openPopup)
            return;
        _popupContent = _openPopup.contentItem;
        _cancelingPress = true;
        _cancelingPress = false;
    }
    function _requestActivated(index: int): void {
        if (!_keyed)
            return;
        // Closed combos have no highlight, and should not create their popup here.
        const fromPopup = highlightedIndex >= 0 && popup !== null && popup.visible;
        const valid = index >= 0 && index < count && !(fromPopup && _rowReplaced(highlightedIndex, _highlightedKey));
        const key = valid ? valueAt(index) : undefined;
        _reconcileSelection();
        if (!valid)
            return;
        if (!fromPopup) {
            keyRequested(key);
            return;
        }
        _requestedKey = key;
        _requestPending = true;
    }
    function _deliverRequest(): void {
        if (!_requestPending)
            return;
        const key = _requestedKey;
        _requestPending = false;
        _requestedKey = undefined;
        // Last: the handler may discard this control.
        keyRequested(key);
    }

    on_KeyedChanged: {
        _reconcileSelection();
        _captureHighlight();
    }
    onSelectedKeyChanged: _reconcileSelection()
    onHighlightedIndexChanged: _captureHighlight()
    onModelChanged: _dismissReplacedChoice()
    onValueRoleChanged: _dismissReplacedChoice()
    onActivated: index => _requestActivated(index)
    Component.onCompleted: _complete = true

    Connections {
        target: control._rows
        function onRowsInserted(): void { control._dismissReplacedChoice(); }
        function onRowsRemoved(): void { control._dismissReplacedChoice(); }
        function onRowsMoved(): void { control._dismissReplacedChoice(); }
        function onLayoutChanged(): void { control._dismissReplacedChoice(); }
        function onDataChanged(): void { control._dismissReplacedChoice(); }
        function onModelReset(): void { control._dismissReplacedChoice(); }
    }
    Connections {
        target: control._openPopup
        function onAboutToHide(): void { control._cancelRowPress(); }
        function onClosed(): void { control._deliverRequest(); }
    }
    Binding {
        target: control._popupContent
        property: "enabled"
        value: false
        when: control._cancelingPress
        restoreMode: Binding.RestoreBindingOrValue
    }
    IA.ControlAppearance { id: appearance; source: IA.Appearance; family: "field" }
    implicitWidth: Math.max(IA.Appearance.metrics.fieldWidth,
        implicitContentWidth + leftPadding + rightPadding)
    implicitHeight: Math.max(implicitContentHeight + topPadding + bottomPadding, minimumHeight)
    leftPadding: mirrored ? (indicator && indicator.visible ? indicator.width : 0) : appearance.horizontalPadding
    rightPadding: mirrored ? appearance.horizontalPadding : (indicator && indicator.visible ? indicator.width : 0)
    topPadding: appearance.verticalPadding
    bottomPadding: appearance.verticalPadding
    spacing: appearance.spacing
    font: appearance.resolvedFont
    hoverEnabled: true

    indicator: Item {
        objectName: "iaComboIndicatorSlot"
        width: control.height
        height: control.height
        LayoutMirroring.enabled: control.mirrored
        anchors.alignWhenCentered: false
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        IA.Icon {
            objectName: "iaComboChevron"
            anchors.alignWhenCentered: false
            anchors.centerIn: parent
            width: IA.Appearance.metrics.iconSize
            height: IA.Appearance.metrics.iconSize
            source: IA.Appearance.icons.chevronDown
            color: surface.foregroundColor
        }
    }
    contentItem: T.TextField {
        id: editor
        objectName: "iaComboEditor"
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true
        readonly property real swatchLane: swatch.visible ? swatch.width + control.spacing : 0
        implicitWidth: Math.max(contentWidth, label.implicitWidth) + leftPadding + rightPadding
        implicitHeight: Math.max(contentHeight, swatch.visible ? swatch.implicitHeight : 0)
        leftPadding: control.mirrored ? 0 : swatchLane
        rightPadding: control.mirrored ? swatchLane : 0
        topPadding: 0
        bottomPadding: 0
        text: control.editable ? control.editText : ""
        font: control.font
        enabled: control.editable
        autoScroll: control.editable
        readOnly: control.down
        inputMethodHints: control.inputMethodHints
        validator: control.validator
        selectByMouse: control.selectTextByMouse
        color: control.enabled && control.inherited ? IA.Appearance.colors.secondaryText : surface.foregroundColor
        selectionColor: appearance.stateTable.selectionColor
        selectedTextColor: appearance.stateTable.selectedTextColor
        verticalAlignment: TextInput.AlignVCenter
        horizontalAlignment: control.mirrored ? TextInput.AlignRight : TextInput.AlignLeft
        clip: true
        background: null
        Text {
            id: label
            objectName: "iaComboLabel"
            visible: !control.editable
            anchors.fill: parent
            anchors.leftMargin: editor.leftPadding
            anchors.rightMargin: editor.rightPadding
            text: control._keyMissing ? control.placeholderText : control.displayText
            textFormat: Text.PlainText
            font: control.font
            color: control._keyMissing ? surface.colors.placeholderTextColor : editor.color
            elide: Text.ElideRight
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: editor.horizontalAlignment
        }
        Rectangle {
            id: swatch
            objectName: "iaComboSwatch"
            visible: control.leadingColor.a > 0
            implicitWidth: IA.Appearance.metrics.indicatorSize
            implicitHeight: implicitWidth
            width: implicitWidth
            height: implicitHeight
            LayoutMirroring.enabled: control.mirrored
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            color: control.leadingColor
            radius: IA.Appearance.metrics.choiceCenterRadius
            border.width: IA.Appearance.metrics.hairlineWidth / Screen.devicePixelRatio
            border.color: IA.Appearance.colors.outline
        }
    }
    background: IA.ControlBackground {
        id: surface
        resolvedAppearance: appearance
        controlEnabled: control.enabled
        down: control.down
        hovered: control.hovered
        active: control.Window.active
        focused: control.visualFocus || (control.editable && control.activeFocus)
        visible: !control.flat || control.down || control.visualFocus
    }
    delegate: IAItemDelegate {
        required property var model
        required property int index
        width: ListView.view ? ListView.view.width : 0
        text: model[control.textRole || "modelData"]
        highlighted: control.highlightedIndex === index
        menuHighlight: true
        selectionMark: control.currentIndex === index
        hoverEnabled: control.hoverEnabled
        onPressedChanged: control._holdRow(pressed ? this : null, index)
        fontFamily: appearance.fontFamily
        fontPixelSize: appearance.fontPixelSize
        fontWeight: appearance.fontWeight
    }
    popup: IAPopup {
        y: control.height + IA.Appearance.metrics.spacingXS
        width: control.width
        height: Math.min(implicitHeight,
            Math.max(0, control._sourceWindowHeight - topMargin - bottomMargin))
        margins: control.popupMargins
        padding: IA.Appearance.metrics.spacingXS
        fontFamily: appearance.fontFamily
        fontPixelSize: appearance.fontPixelSize
        fontWeight: appearance.fontWeight
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: control.delegateModel
            currentIndex: control.highlightedIndex
            highlightMoveDuration: 0
            boundsBehavior: Flickable.StopAtBounds
            T.ScrollBar.vertical: IAScrollBar { }
        }
    }
}
