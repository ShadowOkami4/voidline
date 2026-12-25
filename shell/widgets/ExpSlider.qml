import QtQuick
import qs.core

// M3 Expressive slider: thick track, inset icon, a thin handle that narrows
// while dragging, and a gap between the active and inactive track.
Item {
    id: root

    property real value: 0
    property string icon: ""
    property color accent: Theme.primary
    // What a screen reader says; empty: the row's title, else the symbol.
    property string label: ""
    // Read by screen readers as the slider's range.
    readonly property real from: 0
    readonly property real to: 1
    readonly property real stepSize: 0.05
    signal moved(real value)

    // Arrow keys move it 5 %, Page keys 20 %, Home and End to the ends.
    function nudge(by) { moved(Math.max(0, Math.min(1, value + by))) }
    activeFocusOnTab: visible
    Keys.onLeftPressed: nudge(-0.05)
    Keys.onRightPressed: nudge(0.05)
    Keys.onDownPressed: nudge(-0.05)
    Keys.onUpPressed: nudge(0.05)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_PageUp) nudge(0.2)
        else if (event.key === Qt.Key_PageDown) nudge(-0.2)
        else if (event.key === Qt.Key_Home) moved(0)
        else if (event.key === Qt.Key_End) moved(1)
        else return
        event.accepted = true
    }
    Accessible.role: Accessible.Slider
    Accessible.name: label.length > 0 ? label : (A11y.contextOf(root) || (/^volume/.test(icon) ? Lang.t("Volume")
        : /^mic/.test(icon) ? Lang.t("Microphone") : /brightness/.test(icon) ? Lang.t("Brightness") : icon.replace(/_/g, " ")))
    Accessible.focusable: true
    Accessible.focused: activeFocus
    onActiveFocusChanged: if (activeFocus) A11y.reveal(this)
    Accessible.onIncreaseAction: nudge(0.05)
    Accessible.onDecreaseAction: nudge(-0.05)

    implicitHeight: 44
    implicitWidth: 240

    // On glass (Theme.glassContext): a see-through track.
    property Item glassContext: null
    function findGlass() { glassContext = Theme.glassContext(this) }
    onParentChanged: findGlass()
    readonly property bool glass: !!glassContext && glassContext.widgetGlass.length > 0

    readonly property real handleW: area.pressed ? 2 : 4
    readonly property real gap: 6
    readonly property real pos: Math.max(0, Math.min(1, value)) * (width - handleW)

    Rectangle {
        id: active
        height: parent.height
        width: Math.max(0, root.pos - root.gap)
        radius: Theme.cornerL
        topRightRadius: Theme.cornerXS
        bottomRightRadius: Theme.cornerXS
        color: root.accent
    }

    Rectangle {
        id: inactive
        x: root.pos + root.handleW + root.gap
        width: Math.max(0, parent.width - x)
        height: parent.height
        radius: Theme.cornerL
        topLeftRadius: Theme.cornerXS
        bottomLeftRadius: Theme.cornerXS
        color: root.glass ? Theme.alpha(Theme.ink, 0.1) : Theme.secondaryContainer
        border.width: root.glass ? 1 : 0
        border.color: Theme.alpha("#ffffff", 0.12)
    }

    // Place the icon entirely on one side of the handle, even at zero.
    MIcon {
        visible: root.icon.length > 0
        readonly property bool onFill: active.width >= 40 || active.width > inactive.width
        readonly property Item track: onFill ? active : inactive
        width: size
        height: size
        x: track.x + Math.min(onFill ? 12 : 8, Math.max(0, (track.width - width) / 2))
        anchors.verticalCenter: parent.verticalCenter
        icon: root.icon
        size: Math.max(1, Math.min(20, Math.floor(track.width), root.height))
        color: Theme.symbolInk(track.color)
    }

    Rectangle {
        x: root.pos
        y: -4
        width: root.handleW
        height: parent.height + 8
        radius: 2
        color: root.accent
        Behavior on width { Spring {} }
    }

    Rectangle {
        visible: root.activeFocus
        anchors.fill: parent
        anchors.margins: -4
        radius: Theme.cornerL + 4
        color: "transparent"
        border.width: 2
        border.color: Theme.primary
    }

    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function apply(mouseX) { root.moved(Math.max(0, Math.min(1, mouseX / width))) }
        onPressed: mouse => apply(mouse.x)
        onPositionChanged: mouse => { if (pressed) apply(mouse.x) }
        // In a page that scrolls the wheel scrolls the page: a slider passed
        // on the way must not catch it. Elsewhere (quick settings, the bar's
        // popups) the wheel moves it 5 % per notch; a touchpad sends many
        // small steps, which are added up to notches first.
        property real wheelSum: 0
        onWheel: wheel => {
            if (root.inScroller) { wheel.accepted = false; return }
            wheelSum += wheel.angleDelta.y
            const notches = Math.trunc(wheelSum / 120)
            if (notches === 0) return
            wheelSum -= notches * 120
            root.moved(Math.max(0, Math.min(1, root.value + notches * 0.05)))
        }
    }

    // Inside something that scrolls (a settings page).
    property bool inScroller: false
    Component.onCompleted: {
        findGlass()
        for (let p = parent; p; p = p.parent)
            if (p.contentY !== undefined && p.flickableDirection !== undefined) { inScroller = true; break }
    }
}
