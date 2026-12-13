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
        MIcon {
            anchors.centerIn: parent
            anchors.alignWhenCentered: false
            visible: hover.hovered || touch.containsMouse
            icon: dot.icon
            size: 12
            color: dot.tone.hslLightness > 0.58 ? "#171421" : "#ffffff"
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
    // The glyphs show on all three while the pointer is over the group.
    HoverHandler { id: hover }

    Dot { tone: root.buttonColour(0, Theme.error); icon: "close"; onTapped: if (root.win) Compositor.closeWindow(root.win.id) }
    Dot { tone: root.buttonColour(1, Theme.tertiary); icon: "remove"; onTapped: if (root.win) Compositor.minimize(root.win.id) }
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
