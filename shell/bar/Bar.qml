import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.applets
import qs.services
import qs.widgets

// One bar window per screen. The arrangement inside depends on the style.
PanelWindow {
    id: bar

    readonly property bool bottom: Style.barEdge === "bottom"
    readonly property real joins: Style.framed ? Style.frameRadius : 0

    anchors {
        top: !bottom
        bottom: bottom
        left: true
        right: true
    }
    implicitHeight: Style.barHeight + joins
    // A bar that hides itself keeps no room for itself: windows use the
    // whole screen and it comes up over them.
    exclusiveZone: Style.barAutoHide ? 0 : Style.barHeight
    color: "transparent"
    WlrLayershell.namespace: "voidline-bar"
    WlrLayershell.layer: WlrLayer.Top
    // Only the bar itself takes input; the join area below is click-through.
    // Hidden, only a thin strip at the edge notices the pointer.
    mask: Region { item: hit }
    // Leave the transparent span between the corner joins unblurred.
    // The painted surface slides independently of the input strip.
    BackgroundEffect.blurRegion: Region {
        y: Math.round(plate.y + bar.slideBy)
        width: Config.barBlur && !Style.winPills ? bar.width : 0
        height: Style.barHeight
    }

    // Auto-hide (Windows style): out of sight but for a thin line, up when
    // the pointer reaches the edge, down again a moment after it leaves,
    // and up as long as a panel from it is open.
    property bool reached: false
    readonly property bool tucked: Style.barAutoHide && !reached && Shell.panel === ""
    property real tuck: tucked ? Style.barHeight - 2 : 0
    Behavior on tuck { NumberAnimation { duration: bar.tucked ? 260 : 180; easing.type: Easing.OutCubic } }
    Timer {
        id: leave
        interval: 700
        onTriggered: bar.reached = false
    }
    function hover(on) {
        if (on) { leave.stop(); reached = true }
        else if (!content.hovered && !edgeHover.hovered) leave.restart()
    }
    // What takes input: the bar, or while it is hidden a thin strip at the edge.
    Item {
        id: hit
        y: bar.tucked ? (bar.bottom ? bar.height - 3 : 0) : plate.y
        width: parent.width
        height: bar.tucked ? 3 : Style.barHeight
        HoverHandler { id: edgeHover; onHoveredChanged: bar.hover(hovered) }
    }

    // Style changes slide the bar out over its edge and the new one in.
    readonly property real slideBy: (bar.bottom ? 1 : -1) * (Style.slide * (Style.barHeight + joins + 4) + tuck)

    BarBody {
        id: content
        anchors.fill: parent
        screen: bar.screen
        window: bar
        atBottom: bar.bottom
        joins: bar.joins
        slideBy: bar.slideBy
        onHover: on => bar.hover(on)
    }
    readonly property Item plate: content.surface

    // Voidline: the bar curves into the screen frame at both ends.
    ConcaveJoin {
        visible: Style.framed
        x: Style.frameWidth
        y: Style.barHeight
        corner: "tl"
        fill: M3.Md.barColor
        transform: Translate { y: bar.slideBy }
    }
    ConcaveJoin {
        visible: Style.framed
        x: parent.width - width - Style.frameWidth
        y: Style.barHeight
        corner: "tr"
        fill: M3.Md.barColor
        transform: Translate { y: bar.slideBy }
    }
}
