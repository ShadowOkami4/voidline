import QtQuick

// Expressive slider (medium size): a 40 dp track split at a narrow handle,
// stop indicators, and a value label above the handle while it is dragged
// or focused. Mouse wheel and arrow keys step it; value 0..1.
Item {
    id: s
    property real value: 0.5
    property int stops: 0          // > 1: stop indicators
    property real step: 0.05
    property var labelOf: v => Math.round(v * 100) + " %"
    property int trackHeight: 40
    property bool keyboardFocus: false
    signal moved(real v)
    implicitHeight: trackHeight + 16
    implicitWidth: 300
    activeFocusOnTab: true
    function set(v) { v = Math.max(0, Math.min(1, Math.round(v * 100) / 100)); if (v !== value) moved(v) }
    Keys.onPressed: e => {
        const d = e.key === Qt.Key_Left || e.key === Qt.Key_Down ? -step : e.key === Qt.Key_Right || e.key === Qt.Key_Up ? step : 0
        if (d) { keyboardFocus = true; set(value + d); e.accepted = true }
        else if (e.key === Qt.Key_Home) { set(0); e.accepted = true }
        else if (e.key === Qt.Key_End) { set(1); e.accepted = true }
    }
    onFocusChanged: if (focus && !area.pressed) keyboardFocus = true
    onActiveFocusChanged: if (!activeFocus) keyboardFocus = false

    readonly property real hx: 2 + value * (width - 4)
    readonly property real gap: 6
    readonly property real r: trackHeight * 0.3

    Rectangle {   // active part
        x: 0; width: Math.max(r, s.hx - s.gap - 2); height: s.trackHeight
        anchors.verticalCenter: parent.verticalCenter
        radius: s.r
        topRightRadius: 4; bottomRightRadius: 4
        color: Md.primary
    }
    Rectangle {   // inactive part
        x: s.hx + s.gap + 2; width: Math.max(0, s.width - x); height: s.trackHeight
        anchors.verticalCenter: parent.verticalCenter
        radius: s.r
        topLeftRadius: 4; bottomLeftRadius: 4
        color: Md.secondaryContainer
        visible: width > 2
    }
    Repeater {
        model: s.stops > 1 ? s.stops : 0
        Rectangle {
            readonly property real at: index / (s.stops - 1)
            readonly property real px: 2 + at * (s.width - 4)
            visible: Math.abs(px - s.hx) > s.gap + 6
            x: Math.max(s.r / 2, Math.min(s.width - s.r / 2 - 4, px - 2)); width: 4; height: 4; radius: 2
            anchors.verticalCenter: parent.verticalCenter
            color: px < s.hx ? Md.primaryInk : Md.secondaryContainerInk
        }
    }
    Rectangle {   // handle
        id: handle
        x: s.hx - width / 2
        width: area.pressed ? 2 : 4
        height: s.trackHeight + 16
        anchors.verticalCenter: parent.verticalCenter
        radius: 2
        color: Md.primary
        Behavior on width { NumberAnimation { duration: Md.short2 } }
    }
    Rectangle {   // focus ring around the handle
        visible: s.activeFocus && s.keyboardFocus
        anchors.centerIn: handle
        width: 14; height: handle.height + 10; radius: 7
        color: "transparent"; border.width: 3; border.color: Md.secondary
    }
    Rectangle {   // value indicator
        readonly property bool shown: area.pressed || (s.activeFocus && s.keyboardFocus)
        opacity: shown ? 1 : 0
        scale: shown ? 1 : 0.6
        Behavior on opacity { NumberAnimation { duration: Md.short3 } }
        Behavior on scale { NumberAnimation { duration: Md.short3; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
        transformOrigin: Item.Bottom
        x: Math.max(0, Math.min(s.width - width, s.hx - width / 2))
        y: handle.y - height - 4
        width: valueT.implicitWidth + 24; height: 44; radius: 22
        color: Md.inverseSurface
        Txt { id: valueT; anchors.centerIn: parent; role: "labelLarge"; text: s.labelOf(s.value); color: Md.inverseSurfaceInk }
    }
    MouseArea {
        id: area
        anchors.fill: parent
        anchors.topMargin: -4; anchors.bottomMargin: -4
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: e => { s.keyboardFocus = false; s.forceActiveFocus(Qt.MouseFocusReason); s.set((e.x - 2) / (s.width - 4)) }
        onPositionChanged: e => { if (pressed) s.set((e.x - 2) / (s.width - 4)) }
        onWheel: e => s.set(s.value + ((e.angleDelta.y || -e.angleDelta.x) > 0 ? s.step : -s.step))
    }
}
