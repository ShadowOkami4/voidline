import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// Voidline style only: a thin frame on the left, right and bottom edges that
// continues the bar, with rounded inner corners at the bottom.
Scope {
    id: root
    required property var screen

    // Style changes slide each side out over its own edge.
    readonly property real slide: Style.slide * (Style.frameWidth + Style.frameRadius + 4)

    PanelWindow {
        screen: root.screen
        anchors { left: true; top: true; bottom: true }
        implicitWidth: Style.frameWidth
        exclusiveZone: Math.round(Style.frameWidth)
        color: "transparent"
        WlrLayershell.namespace: "voidline-frame"
        Rectangle { anchors.fill: parent; color: M3.Md.barColor; transform: Translate { x: -root.slide } }
    }

    PanelWindow {
        screen: root.screen
        anchors { right: true; top: true; bottom: true }
        implicitWidth: Style.frameWidth
        exclusiveZone: Math.round(Style.frameWidth)
        color: "transparent"
        WlrLayershell.namespace: "voidline-frame"
        Rectangle { anchors.fill: parent; color: M3.Md.barColor; transform: Translate { x: root.slide } }
    }

    PanelWindow {
        id: bottom
        screen: root.screen
        anchors { left: true; right: true; bottom: true }
        implicitHeight: Style.frameWidth + Style.frameRadius
        exclusiveZone: Math.round(Style.frameWidth)
        color: "transparent"
        WlrLayershell.namespace: "voidline-frame"
        mask: Region { item: strip }
        BackgroundEffect.blurRegion: Region { x: strip.x; y: strip.y; width: Config.barBlur ? strip.width : 0; height: strip.height }

        Rectangle {
            id: strip
            anchors.bottom: parent.bottom
            width: parent.width
            height: Style.frameWidth
            color: M3.Md.barColor
            transform: Translate { y: root.slide }
        }
        // Some compositors (Hyprland 0.57) place this strip between the side
        // frames, others across the whole screen: the joins sit on the inner
        // edge of the side frames either way.
        readonly property real inset: Math.max(0, Style.frameWidth - Math.max(0, ((root.screen?.width ?? width) - width) / 2))
        ConcaveJoin { x: bottom.inset; corner: "bl"; fill: M3.Md.barColor; transform: Translate { y: root.slide } }
        ConcaveJoin { x: parent.width - width - bottom.inset; corner: "br"; fill: M3.Md.barColor; transform: Translate { y: root.slide } }
    }
}
