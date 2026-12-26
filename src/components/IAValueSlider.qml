// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick
import QtQuick.Layouts
import QtQuick.Templates as T
import InterActive
import InterActive.Foundation as IA

// A settings row with a slider and its formatted value. `value` belongs to the
// owner and is never assigned here: a user edit is a request, and the handle
// returns to the owner's value unless the owner changes it.
IASettingsRow {
    id: root
    property real value: 0
    property real from: 0
    property real to: 1
    property real stepSize: 0
    // Whether a drag requests every movement, or only its final position.
    property bool live: true
    readonly property alias pressed: slider.pressed
    readonly property alias previewValue: slider.value
    property string valueText: numberText(previewValue)
    property string accessibleName: label
    signal moved(real value)
    signal valueRequested(real value)

    // Set while this row writes to the slider. Every other change is the user's,
    // apart from the slider limiting its first value to the range.
    property bool _writing: true
    // The drag's start, then its last requested value.
    property real _published: 0
    // The layout stays as it was when the drag began.
    property bool _held: false
    property bool _heldStacked: false
    readonly property bool _hasText: label.length > 0 || description.length > 0
        || iconSource.toString().length > 0 || descriptionContent.length > 0

    function decimals(number: real): int {
        for (let digits = 0; digits < 6; ++digits) {
            const scaled = number * Math.pow(10, digits);
            if (Math.abs(scaled - Math.round(scaled)) < 1e-6)
                return digits;
        }
        return 6;
    }
    function numberText(number: real): string {
        return number.toLocaleString(Qt.locale(), "f", Math.max(decimals(stepSize), Math.min(2, decimals(number))));
    }
    // Digits differ in width in some fonts, and 8 is among the widest.
    function wideDigits(text: string): string {
        return wideDigitsIn(text, Qt.locale());
    }
    // A caller's text can use plain digits in any locale, next to localized numbers.
    function wideDigitsIn(text: string, locale: var): string {
        const plain = text.replace(/[0-9]/g, "8");
        if (locale.zeroDigit === "0")
            return plain;
        // Unicode decimal digits form runs of ten. Iterate by code point so
        // digits outside the BMP stay intact on Qt's JavaScript engine.
        const zero = locale.zeroDigit.codePointAt(0);
        const eight = (8).toLocaleString(locale, "f", 0);
        let result = "";
        for (const character of plain) {
            const digit = character.codePointAt(0) - zero;
            result += digit >= 0 && digit <= 9 ? eight : character;
        }
        return result;
    }
    // One end of the range with every decimal that a value between them can show.
    function endText(end: real): string {
        return wideDigits(end.toLocaleString(Qt.locale(), "f", stepSize > 0 ? decimals(stepSize) : 2));
    }
    // Snapping to a step can miss the owner's number by a rounding error.
    function sameValue(first: real, second: real): bool {
        return Math.abs(first - second) <= 1e-9 * Math.abs(to - from);
    }
    // The range goes first, as the slider limits its value to it.
    function _write(withValue: bool): void {
        const nested = _writing;
        _writing = true;
        slider.from = from;
        slider.to = to;
        if (withValue)
            slider.value = value;
        _writing = nested;
    }
    function _followOwner(): void {
        _write(!slider.dragging);
    }
    // Pointer, key, wheel and accessibility input all arrive as a native change.
    function _propose(): void {
        if (_writing)
            return;
        // The rest of a press that was finished early.
        if (slider.gestureSettled) {
            _followOwner();
            return;
        }
        const proposal = slider.value;
        if (!slider.dragging || live) {
            _published = proposal;
            valueRequested(proposal);
        }
        moved(proposal);
        _followOwner();
    }
    function _startGesture(): void {
        _write(true);
        _published = slider.value;
        readout.heldWidth = readout.reservedWidth;
        _heldStacked = stacked;
        _held = true;
    }
    // A handler may already have begun another drag.
    function _endGesture(): void {
        _held = slider.dragging;
        _followOwner();
    }
    function _finishGesture(): void {
        const proposal = slider.value;
        if (!sameValue(proposal, _published)) {
            _published = proposal;
            valueRequested(proposal);
        }
        _endGesture();
    }

    focusTarget: slider
    onValueChanged: _followOwner()
    onFromChanged: _followOwner()
    onToChanged: _followOwner()
    Component.onCompleted: {
        _writing = false;
        _followOwner();
    }

    IASlider {
        id: slider
        objectName: "iaValueSlider"
        // The whole lane when stacked. Beside the label, a share of the row that
        // does not depend on the label's text, so new help never moves the track.
        readonly property real inlineWidth: Math.max(implicitWidth, Math.floor(root.width / 3))
        Layout.fillWidth: true
        Layout.preferredWidth: inlineWidth
        Layout.maximumWidth: root.stacked || !root._hasText ? Number.POSITIVE_INFINITY : inlineWidth
        // Room to move the handle when the row is narrow.
        Layout.minimumWidth: 3 * implicitHandleWidth
        stepSize: root.stepSize
        snapMode: T.Slider.SnapAlways
        // Always live natively, so a canceled drag can return to the owner's value.
        live: true
        // Turning live on requests nothing, so an earlier movement stays unpublished.
        publishesLive: root.live && root.sameValue(slider.value, root._published)
        Accessible.name: root.accessibleName
        Accessible.description: [root.valueText, root.accessibleDescription].filter(part => part.length > 0).join("\n")
        onValueChanged: root._propose()
        onGestureStarted: root._startGesture()
        onGestureFinished: root._finishGesture()
        onGestureCanceled: root._endGesture()
    }
    IALabel {
        id: readout
        objectName: "iaValueReadout"
        property real heldWidth: 0
        // What the caller puts around the number, plus the wider end of the range.
        readonly property real reservedWidth: Math.ceil(Math.max(implicitWidth,
            Math.max(0, wholeText.advanceWidth - numberPart.advanceWidth)
                + Math.max(fromText.advanceWidth, toText.advanceWidth))) + 1
        readonly property real laneWidth: Math.min(root._held ? heldWidth : reservedWidth, root.width / 2)
        Layout.preferredWidth: laneWidth
        Layout.minimumWidth: laneWidth
        Layout.maximumWidth: laneWidth
        text: root.valueText
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignRight
        // Text that outgrows its lane during a drag wraps: it neither moves the
        // track nor gets cut off. It has its full width again after the drag.
        wrapMode: Text.Wrap
        fontPixelSize: IA.Appearance.typography.controlSize
        // The slider's description already reads it.
        Accessible.ignored: true
        TextMetrics { id: wholeText; font: readout.font; text: root.wideDigits(root.valueText) }
        TextMetrics { id: numberPart; font: readout.font; text: root.wideDigits(root.numberText(root.previewValue)) }
        TextMetrics { id: fromText; font: readout.font; text: root.endText(root.from) }
        TextMetrics { id: toText; font: readout.font; text: root.endText(root.to) }
    }
    // Shorter or longer help must not restack the row under the pointer.
    Binding {
        target: root
        property: "stacked"
        value: root._heldStacked
        when: root._held
    }
}
