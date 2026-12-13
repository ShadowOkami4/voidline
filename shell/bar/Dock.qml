import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.compositor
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
        else if (!plateHover.hovered && !edgeHover.hovered) leave.restart()
    }
    Item {
        id: hit
        x: dock.tucked ? 0 : plate.x
        y: dock.tucked ? dock.height - 3 : plate.y
        width: dock.tucked ? dock.width : plate.width
        height: dock.tucked ? 3 : plate.height
        HoverHandler { id: edgeHover; onHoveredChanged: dock.hover(hovered) }
    }

    Rectangle {
        id: plate
        anchors.horizontalCenter: parent.horizontalCenter
        y: 2
        width: row.implicitWidth + 20
        height: Style.dockHeight
        radius: Theme.cornerXL
        color: Theme.alpha(Theme.surfaceContainer, Math.max(0, Math.min(100, Config.dockOpacity)) / 100)
        border.width: 1
        border.color: Theme.alpha(Theme.outlineVariant, 0.6)
        Behavior on width { Spring {} }
        // Style changes slide the dock out under the screen edge and back.
        transform: Translate { y: Style.slide * (Style.dockHeight + 16) + dock.tuck }
        HoverHandler { id: plateHover; onHoveredChanged: dock.hover(hovered) }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 6

            IconBtn {
                id: apps
                anchors.verticalCenter: parent.verticalCenter
                icon: Config.startIcon === "symbol" ? "apps" : ""
                size: 48
                iconSize: 28
                tonal: true
                restRadius: Theme.cornerL
                selected: Shell.panel === "launcher"
                label: Lang.t("Apps")
                onClicked: Shell.toggle("launcher", dock.screen)
                LogoMark {
                    anchors.centerIn: parent
                    visible: Config.startIcon !== "symbol"
                    mono: Config.startIcon === "mono"
                    size: 34
                }
            }

            Rectangle {
            visible: Compositor.taskWindows.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 32
                color: Theme.outlineVariant
            }

            TaskList {
                anchors.verticalCenter: parent.verticalCenter
                iconSize: 38
                cell: 52
                indicator: "dot"
            }
        }
    }
}
