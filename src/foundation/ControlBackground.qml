// SPDX-License-Identifier: LGPL-3.0-or-later
pragma ComponentBehavior: Bound
import QtQuick

Rectangle {
    id: root
    required property ControlAppearance resolvedAppearance
    property bool controlEnabled: true
    property bool down: false
    property bool hovered: false
    property bool selected: false
    property bool active: true
    property bool focused: false
    property bool outlined: true
    property bool pressInset: false
    // A shallow lit face with a one pixel lift. Fields, rows and popups stay flat.
    property bool raised: false
    // Depth alone, for a flat face that still stands above its surround.
    property bool lifted: _usesFace && !selected
    // Keep the selected pair or keyboard focus pair intact. The inset, lift
    // and content displacement still respond to the held key.
    readonly property bool _insetOnly: pressInset && (selected || focused)
    readonly property bool showsPressedFill: down && !_insetOnly
    readonly property real contentShift: pressInset && down && controlEnabled ? Appearance.metrics.pressContentShift : 0
    readonly property stateColors colors: resolvedAppearance.stateTable.colors(
        ControlState.of(controlEnabled, down, hovered, selected, active, _insetOnly))
    readonly property color foregroundColor: colors.foregroundColor
    objectName: "iaBackground"
    radius: resolvedAppearance.controlRadius
    color: colors.backgroundColor
    border.color: focused ? colors.focusedBorderColor : colors.borderColor
    border.width: focused ? colors.focusedBorderWidth : outlined ? Appearance.metrics.borderWidth : colors.borderWidth
    // Allocate for the resting recipe, never for pointer transitions. Qt's
    // gradient interpolation can alter RGB8 pixels even with identical stops.
    readonly property bool _usesFace: {
        if (!raised)
            return false;
        const rest = resolvedAppearance.stateTable.colors(Presentation.Rest);
        return rest.backgroundColor.a === 1 && !Qt.colorEqual(rest.faceColor, rest.backgroundColor);
    }
    property bool _complete: false
    property Gradient _face: null
    property Item _lift: null
    gradient: _face && !Qt.colorEqual(colors.faceColor, color) ? _face : null
    function _updateRelief(): void {
        if (!_complete)
            return;
        if (_usesFace && !_face) {
            _face = faceComponent.createObject(root) as Gradient;
            if (!_face)
                throw new Error(faceComponent.errorString());
        } else if (!_usesFace && _face) {
            _face.destroy();
            _face = null;
        }
        if (lifted && !_lift) {
            _lift = liftComponent.createObject(root) as Item;
            if (!_lift)
                throw new Error(liftComponent.errorString());
        } else if (!lifted && _lift) {
            _lift.visible = false;
            _lift.destroy();
            _lift = null;
        }
    }
    on_UsesFaceChanged: _updateRelief()
    onLiftedChanged: _updateRelief()
    Component.onCompleted: { _complete = true; _updateRelief(); }
    Component {
        id: faceComponent
        Gradient {
            GradientStop { position: 0; color: root.colors.faceColor }
            GradientStop { position: 1; color: root.color }
        }
    }
    Component {
        id: liftComponent
        Rectangle {
            objectName: "iaLift"
            z: -1
            y: Appearance.metrics.hairlineWidth
            width: root.width
            height: root.height
            radius: root.radius
            // Never show through a translucent caller fill.
            visible: root.controlEnabled && !root.down && root.color.a === 1
            // Only the lower edge projects beyond the face. Leave the entire
            // interior unpainted, including behind an opaque selected segment.
            color: "transparent"
            border.width: Appearance.metrics.hairlineWidth
            border.color: Appearance.colors.shadow
            Accessible.ignored: true
        }
    }
    Rectangle {
        id: inset
        objectName: "iaPressInset"
        anchors.fill: parent
        anchors.margins: root.border.width
        radius: Math.max(0, root.radius - root.border.width)
        visible: root.pressInset && root.down && root.controlEnabled
        Accessible.ignored: true
        // Keep the named inset item for introspection, but no unused gradient/stops.
        property bool complete: false
        property Gradient pressGradient: null
        function updateGradient(): void {
            if (!complete)
                return;
            if (pressGradient) {
                gradient = null;
                pressGradient.destroy();
                pressGradient = null;
            }
            if (root.pressInset) {
                pressGradient = gradientComponent.createObject(inset) as Gradient;
                if (!pressGradient)
                    throw new Error(gradientComponent.errorString());
                gradient = pressGradient;
            }
        }
        Component.onCompleted: { complete = true; updateGradient(); }
    }
    onPressInsetChanged: inset.updateGradient()
    Component {
        id: gradientComponent
        Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, Appearance.motion.pressInsetOpacity) }
            GradientStop {
                position: Math.min(0.5, Appearance.metrics.pressInsetDepth / Math.max(1, inset.height))
                color: Appearance.colors.transparent
            }
        }
    }
}
