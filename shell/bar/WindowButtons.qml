import QtQuick
import qs.core
import qs.compositor
import qs.widgets

// Close, minimise and fill-the-screen for the active window, in the bar.
// Apps under a tiling window manager usually have no title bar buttons of
// their own, so these give the mouse a way to do it. A right click on the
// last one opens the snap layouts.
Row {
    id: root

    readonly property var win: Compositor.focusedWindow
    visible: Config.windowButtons && !!win
    spacing: 6
    function buttonColour(i, fallback) {
        const c = Config.windowTones[i]
        return c && /^#[a-f0-9]{6}$/i.test(c) ? c : fallback
    }

    component Dot: Rectangle {
        id: dot
        property color tone: Theme.primary
        property string icon: ""
        signal tapped(var mouse)
        width: 16
        height: 16
        radius: touch.pressed ? 5 : 8
        color: tone
        Behavior on radius { Spring {} }
        // A fixed centre avoids font bearings and baseline rounding at small scales.
        // Hover emphasises the symbol without changing its layout or visibility.
        Item {
            anchors.centerIn: parent
            width: 10
            height: 10
            opacity: touch.containsMouse || touch.pressed ? 1 : 0.82
            readonly property color ink: Theme.symbolInk(dot.tone)
            Rectangle {
                anchors.centerIn: parent
                width: dot.icon === "close" ? 11 : 9
                height: dot.icon === "open_in_full" ? 9 : 1.6
                anchors.alignWhenCentered: false
                radius: 1
                color: dot.icon === "open_in_full" ? "transparent" : parent.ink
                border.width: dot.icon === "open_in_full" ? 1.5 : 0
                border.pixelAligned: false
                border.color: parent.ink
                rotation: dot.icon === "close" ? 45 : 0
                antialiasing: true
            }
            Rectangle {
                visible: dot.icon === "close"
                anchors.centerIn: parent
                anchors.alignWhenCentered: false
                width: 11
                height: 1.6
                radius: 1
                color: parent.ink
                rotation: -45
                antialiasing: true
            }
        }
        MouseArea {
            id: touch
            anchors.fill: parent
            anchors.margins: -3
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => dot.tapped(mouse)
        }
    }
    Dot { tone: root.buttonColour(0, Theme.error); icon: "close"; onTapped: if (root.win) Compositor.closeWindow(root.win.id) }
    Dot { tone: root.buttonColour(1, Theme.tertiary); icon: "remove"; visible: Config.experimentalMinimize; onTapped: if (root.win) Compositor.minimize(root.win.id) }
    Dot {
        tone: root.buttonColour(2, Theme.primary)
        icon: "open_in_full"
        visible: Compositor.canSnap
        onTapped: mouse => {
            if (!root.win) return
            if (mouse.button === Qt.RightButton) Shell.toggle("snap", null)
            else Compositor.toggleMaximize(root.win.id)
        }
    }
}
