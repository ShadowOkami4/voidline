import QtQuick

// Material focus indicator: 3 dp in the secondary colour, 2 dp outside the
// shape it follows. Only for keyboard focus, never after a click.
Rectangle {
    required property Item target
    readonly property real gap: 2
    anchors.fill: target
    anchors.margins: -(gap + 3)
    radius: Math.min(height / 2, Math.max(target.radius ?? 0, target.topLeftRadius ?? 0) + gap + 3)
    color: "transparent"
    border.width: 3
    border.color: Md.secondary
    visible: target.activeFocus && target.keyboardFocus === true
    z: 100
}
