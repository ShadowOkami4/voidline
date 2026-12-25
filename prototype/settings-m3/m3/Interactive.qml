import QtQuick

// Base of every interactive element: a container with a state layer
// (hover 8 %, focus 10 %, press 10 % of `ink`), the Expressive shape morph
// on press (`pressedRadius`), the focus ring, Space/Enter, and a hit area of
// at least 48 dp even where the container is smaller.
Rectangle {
    id: root
    property color ink: Md.surfaceInk
    property real restRadius: height / 2
    property real pressedRadius: restRadius
    property bool keyboardFocus: false
    property bool interactive: true
    property bool showLayer: true
    property string tip: ""
    readonly property bool hovered: area.containsMouse
    readonly property bool pressed: area.pressed
    property alias cursorShape: area.cursorShape
    property alias area: area
    signal clicked()
    signal pressedAt(real x, real y)

    color: "transparent"
    radius: pressed ? pressedRadius : restRadius
    Behavior on radius { NumberAnimation { duration: Md.short3; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    activeFocusOnTab: interactive && visible && enabled
    opacity: enabled ? 1 : 0.38
    onActiveFocusChanged: if (!activeFocus) keyboardFocus = false
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { clicked(); e.accepted = true }
    }
    // Focus that arrives other than by a click (Tab, arrows, code) shows the ring.
    onFocusChanged: if (focus && !area.pressed) keyboardFocus = true

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        topLeftRadius: root.topLeftRadius; topRightRadius: root.topRightRadius
        bottomLeftRadius: root.bottomLeftRadius; bottomRightRadius: root.bottomRightRadius
        color: root.ink
        visible: root.showLayer
        opacity: !root.interactive ? 0 : root.pressed ? Md.pressOpacity : (root.activeFocus && root.keyboardFocus) ? Md.focusOpacity : root.hovered ? Md.hoverOpacity : 0
        Behavior on opacity { NumberAnimation { duration: Md.short2 } }
    }
    MouseArea {
        id: area
        enabled: root.interactive
        anchors.fill: parent
        anchors.margins: Math.min(0, (Math.min(parent.width, parent.height) - 48) / 2)
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: e => { root.keyboardFocus = false; root.forceActiveFocus(Qt.MouseFocusReason); root.pressedAt(e.x, e.y) }
        onClicked: root.clicked()
    }
    FocusRing { target: root }
    Tooltip { text: root.tip; shown: root.tip !== "" && root.hovered && !root.pressed }
}
