import QtQuick
import qs.core

// Base for everything clickable: a shaped container with an M3 state layer.
// Expressive detail: the shape tightens while pressed (shape morph).
// Reachable with Tab, pressed with Space or Enter, and named for screen
// readers: `label`, else the text inside it (see A11y).
Rectangle {
    id: root

    property color tint: Theme.ink
    property int restRadius: Theme.cornerFull
    property int pressedRadius: Theme.cornerM
    property bool selected: false
    property bool enabledInput: true
    // Off by default so lists underneath keep scrolling.
    property bool wheelEnabled: false
    readonly property bool hovered: area.containsMouse
    readonly property bool pressed: area.pressed
    property alias acceptedButtons: area.acceptedButtons
    property alias cursorShape: area.cursorShape
    // What a screen reader says; empty: the text or symbol inside.
    property string label: ""
    property int role: Accessible.Button
    // Buttons that stand for an on/off state say so.
    property bool checkable: false

    signal clicked(var mouse)
    signal wheel(var wheel)

    // A press from the keyboard or a screen reader, like a left click in the middle.
    function press() {
        if (!enabledInput || !visible) return
        clicked({ button: Qt.LeftButton, buttons: Qt.NoButton, modifiers: Qt.NoModifier, x: width / 2, y: height / 2, wasHeld: false, accepted: true })
    }

    activeFocusOnTab: enabledInput && visible
    Keys.onSpacePressed: event => { press(); event.accepted = true }
    Keys.onReturnPressed: event => { press(); event.accepted = true }
    Keys.onEnterPressed: event => { press(); event.accepted = true }

    Accessible.role: role
    Accessible.name: A11y.nameOf(root, label)
    Accessible.focusable: enabledInput
    Accessible.focused: activeFocus
    onActiveFocusChanged: if (activeFocus) A11y.reveal(this)
    Accessible.checkable: checkable
    Accessible.checked: checkable && selected
    Accessible.selected: selected
    Accessible.onPressAction: press()
    Accessible.onToggleAction: press()

    color: "transparent"
    radius: Math.min(height / 2, pressed ? pressedRadius : restRadius)
    Behavior on radius { Spring {} }

    // Inside a glass widget (Theme.glassContext) a filled control is glass
    // tinted with its own colour: GlassSlab under its content, its fill
    // cleared (a gradient wins over the colour). `glassable: false` keeps it
    // as it is.
    property bool glassable: true
    property Item glassContext: null
    function findGlass() { glassContext = Theme.glassContext(this) }
    Component.onCompleted: findGlass()
    onParentChanged: findGlass()
    readonly property bool glassy: glassable && !!glassContext && glassContext.widgetGlass.length > 0 && color.a > 0.02
    gradient: glassy ? clearFill : null
    Gradient { id: clearFill; GradientStop { position: 0; color: "transparent" } }
    Loader {
        anchors.fill: parent
        active: root.glassy
        sourceComponent: GlassSlab {
            context: root.glassContext
            tint: root.color
            radius: root.radius
            hot: root.hovered
            down: root.pressed
            strength: root.selected ? 1.5 : 1
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: root.tint
        opacity: !root.enabledInput ? 0 : (root.pressed ? 0.14 : (root.hovered ? 0.08 : 0))
        Behavior on opacity { Fade { duration: Motion.effectsFast } }
    }

    // Where the keyboard is: a ring around the focused control.
    Rectangle {
        visible: root.activeFocus
        anchors.fill: parent
        anchors.margins: -3
        radius: root.radius + 3
        color: "transparent"
        border.width: 2
        border.color: Theme.primary
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.enabledInput
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => root.clicked(mouse)
        onWheel: wheel => { if (root.wheelEnabled) root.wheel(wheel); else wheel.accepted = false }
    }
}
