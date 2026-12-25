import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// macOS style: floating dock with the launcher and running windows.
PanelWindow {
    id: dock

    anchors { bottom: true; left: true; right: true }
    implicitHeight: Style.dockHeight + 10
    // Hiding itself, it keeps no room: windows reach down to the edge.
    exclusiveZone: Style.dockAutoHide ? 0 : Style.dockHeight + 6
    color: "transparent"
    WlrLayershell.namespace: "voidline-dock"
    WlrLayershell.layer: WlrLayer.Top
    // One input area that changes its size (switching the region between
    // items leaves it empty): the dock, or a thin strip at the edge.
    mask: Region { item: hit }
    BackgroundEffect.blurRegion: Region {
        x: Math.round(plate.x)
        y: Math.round(plate.y + Style.slide * (Style.dockHeight + 16) + dock.tuck)
        width: Config.dockBlur ? Math.round(plate.width) : 0
        height: plate.height
    }

    // Auto-hide: down under the edge, up when the pointer reaches it, down
    // a moment after it leaves, up while a panel is open.
    property bool reached: false
    readonly property bool tucked: Style.dockAutoHide && !reached && Shell.panel === ""
    property real tuck: tucked ? Style.dockHeight + 14 : 0
    Behavior on tuck { NumberAnimation { duration: dock.tucked ? 260 : 200; easing.type: Easing.OutCubic } }
    Timer {
        id: leave
        interval: 700
        onTriggered: dock.reached = false
    }
    function hover(on) {
        if (on) { leave.stop(); reached = true }
        else if (!plate.hovered && !edgeHover.hovered) leave.restart()
    }
    Item {
        id: hit
        x: dock.tucked ? 0 : plate.x
        y: dock.tucked ? dock.height - 3 : plate.y
        width: dock.tucked ? dock.width : plate.width
        height: dock.tucked ? 3 : plate.height
        HoverHandler { id: edgeHover; onHoveredChanged: dock.hover(hovered) }
    }

    // Where the hidden dock comes back.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: dock.height - 8
        width: 160; height: 4; radius: 2
        color: M3.Md.alpha(M3.Md.surfaceInk, 0.5)
        opacity: dock.tucked && Style.slide === 0 ? 1 : 0
        Behavior on opacity { Fade {} }
    }

    DockPlate {
        id: plate
        anchors.horizontalCenter: parent.horizontalCenter
        y: 2
        screen: dock.screen
        // Style changes slide the dock out under the screen edge and back.
        transform: Translate { y: Style.slide * (Style.dockHeight + 16) + dock.tuck }
        onHover: on => dock.hover(on)
    }
}
