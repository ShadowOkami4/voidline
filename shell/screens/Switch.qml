import QtQuick

// Material switch: 52 x 32 track, handle 16 dp off, 24 dp on, 28 dp while
// pressed, a check mark on the handle when on. Clickable by itself; inside
// a list item the item takes the click (`interactive: false`).
Interactive {
    id: s
    property bool checked: false
    signal toggled()
    implicitWidth: 52
    implicitHeight: 32
    restRadius: 16
    color: checked ? Md.primary : Md.surfaceContainerHighest
    border.width: checked ? 0 : 2
    border.color: Md.outline
    showLayer: false
    onClicked: toggled()
    Behavior on color { ColorAnimation { duration: Md.short4 } }
    Rectangle {
        id: handle
        property real d: s.pressed ? 28 : s.checked ? 24 : 16
        width: d; height: d; radius: d / 2
        anchors.verticalCenter: parent.verticalCenter
        x: s.checked ? parent.width - 4 - d : (s.pressed ? 2 : 8)
        color: s.checked ? Md.primaryInk : Md.outline
        Behavior on x { NumberAnimation { duration: Md.medium2; easing.type: Easing.OutBack; easing.overshoot: 1.4 } }
        Behavior on d { NumberAnimation { duration: Md.short3 } }
        // Hover/press state layer around the handle (40 dp).
        Rectangle {
            anchors.centerIn: parent
            width: 40; height: 40; radius: 20
            color: s.checked ? Md.primary : Md.surfaceInk
            opacity: s.pressed ? Md.pressOpacity : s.hovered ? Md.hoverOpacity : 0
            z: -1
        }
        Icon { anchors.centerIn: parent; visible: s.checked; name: "check"; size: 16; color: Md.primaryContainerInk }
    }
}
