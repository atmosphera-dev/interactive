// SPDX-License-Identifier: LGPL-3.0-or-later
import QtQuick

// A label that gains weight while current. The heavier form is always measured,
// so selecting it never resizes the control or moves its neighbors.
IconLabel {
    id: root
    required property font regularFont
    // An explicit local weight arrives here unchanged and simply adds nothing.
    required property int emphasisWeight
    property bool emphasized: false
    readonly property font emphasizedFont: withWeight(regularFont, Math.max(regularFont.weight, emphasisWeight))

    function withWeight(base: font, weight: int): font {
        if (base.weight === weight)
            return base;
        const attributes = {family: base.family, weight: weight, italic: base.italic, underline: base.underline,
            strikeout: base.strikeout, capitalization: base.capitalization, letterSpacing: base.letterSpacing,
            wordSpacing: base.wordSpacing, kerning: base.kerning, hintingPreference: base.hintingPreference};
        if (base.pixelSize > 0)
            attributes.pixelSize = base.pixelSize;
        else
            attributes.pointSize = base.pointSize;
        return Qt.font(attributes);
    }

    font: emphasized ? emphasizedFont : regularFont
    reservedTextWidth: reserve.implicitWidth
    Text {
        id: reserve
        objectName: "iaLabelReserve"
        visible: false
        text: root.text
        font: root.emphasizedFont
        textFormat: Text.PlainText
        Accessible.ignored: true
    }
}
