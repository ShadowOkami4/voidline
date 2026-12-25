pragma Singleton

import Quickshell
import QtQuick

// A style is a layout preset, not a colour theme. Every surface reads its
// geometry from here, so adding a style means adding one branch per property
// (and, if it needs a new bar arrangement, one layout file in bar/).
Singleton {
    id: style

    // The style on screen. It follows Config.style, but a change while the
    // shell runs is animated: the bar, frame and dock of the old style slide
    // out over the screen edge, the style switches, and the new ones slide in.
    property string name: ""
    Component.onCompleted: name = Config.style
    // 0 = in place, 1 = out of sight past the screen edge.
    property real slide: 0
    Connections {
        target: Config
        function onStyleChanged() {
            if (!Config.loaded || Config.reduceMotion || style.name === "") {
                shift.stop()
                style.slide = 0
                style.name = Config.style
                return
            }
            if (!shift.running) shift.start()
        }
    }
    SequentialAnimation {
        id: shift
        // Changed again while sliding in: go once more.
        onFinished: if (style.name !== Config.style) Qt.callLater(() => shift.start())
        NumberAnimation {
            target: style
            property: "slide"
            to: 1
            duration: 260
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.4, 0.0, 1.0, 1.0, 1, 1]
        }
        ScriptAction { script: style.name = Config.style }
        // A frame or two for the compositor to place the rebuilt bar.
        PauseAnimation { duration: 50 }
        NumberAnimation {
            target: style
            property: "slide"
            to: 0
            duration: 500
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.0, 0.0, 0.2, 1.0, 1, 1]
        }
    }

    readonly property bool voidline: name === "voidline"
    readonly property bool windows: name === "windows"
    readonly property bool macos: name === "macos"

    // Bar
    readonly property string barEdge: windows ? "bottom" : "top"
    // Windows: the taskbar in three sizes, with its buttons to match.
    readonly property string winSize: ["small", "normal", "big"].includes(Config.winSize) ? Config.winSize : (Config.winSmall ? "small" : "normal")
    readonly property int startSize: ({ small: 36, normal: 44, big: 54 })[winSize]
    readonly property int startIconSize: ({ small: 22, normal: 26, big: 32 })[winSize]
    readonly property int taskCell: ({ small: 36, normal: 44, big: 54 })[winSize]
    readonly property int taskIconSize: ({ small: 22, normal: 28, big: 34 })[winSize]
    // Windows: three floating pills instead of one bar.
    readonly property bool winPills: windows && Config.winVariant === "pills"
    readonly property var pillParts: ["start", "tasks", "workspaces", "clock", "tray", "status", "windows"]
    readonly property var pillDefaults: ({ left: ["workspaces"], center: ["start", "tasks"], right: ["tray", "status", "clock"] })
    // What each pill holds; a part placed twice counts where it comes first.
    readonly property var pills: {
        const seen = {}, out = {}
        const from = { left: Config.winPillsLeft, center: Config.winPillsCenter, right: Config.winPillsRight }
        for (const side of ["left", "center", "right"]) {
            out[side] = Array.from(from[side] || []).filter(p => pillParts.includes(p) && !seen[p] && (seen[p] = true))
        }
        return out
    }
    readonly property int pillGap: Math.max(0, Math.min(24, Config.winPillGap))
    // Voidline: the bar in three sizes; its content is scaled along.
    readonly property string voidSize: ["small", "normal", "big"].includes(Config.voidSize) ? Config.voidSize : "normal"
    readonly property real voidScale: ({ small: 0.84, normal: 1, big: 1.2 })[voidSize]
    readonly property int barHeight: windows ? ({ small: 42, normal: 52, big: 64 })[winSize] + (winPills ? 12 : 0) : (macos ? 34 : Math.round(44 * voidScale))
    // Windows: the taskbar can hide until the pointer reaches its edge.
    readonly property bool barAutoHide: windows && Config.winAutoHide
    // Room that bottom panels leave for a bar that keeps none for itself.
    readonly property int barRoom: barAutoHide && barEdge === "bottom" ? barHeight : 0
    readonly property color barBase: /^#[0-9a-f]{6}$/i.test(Config.barTint) ? Config.barTint : macos ? Theme.surface : Theme.surfaceContainerLow
    readonly property color barColor: Theme.alpha(barBase, Config.barOpacity < 0 ? (macos ? 0.78 : 1) : Math.min(1, Config.barOpacity / 100))

    readonly property bool protectBar: Config.barTint.length > 0 || barColor.a < 0.72
    readonly property string clockZone: Config.clockZone || (voidline ? "left" : "right")
    readonly property string workspaceZone: Config.workspaceZone || (windows ? (Config.winWorkspaces ? "left" : "off") : "center")
    readonly property string clockLayout: Config.barClockLayout || (windows ? "stacked" : macos ? "inline" : "split")

    // Voidline: the bar continues into a thin frame around the screen and
    // panels grow out of it, joined with concave curves.
    readonly property bool framed: voidline
    // The shell runs with QT_SCALE_FACTOR (Settings > size). Edges that meet
    // other surfaces are snapped to whole screen pixels, or the shared edge
    // gets a half-covered seam (6 px at 0.75 would be 4.5 screen pixels).
    readonly property real dpr: Math.max(0.5, parseFloat(Quickshell.env("QT_SCALE_FACTOR") || "1") || 1)
    function snap(v) { return Math.round(v * dpr) / dpr }
    readonly property real frameWidth: framed ? snap(6) : 0
    readonly property real frameRadius: snap(22)
    readonly property bool attachedPanels: voidline

    // macOS: floating dock at the bottom.
    readonly property bool dock: macos
    readonly property int dockHeight: 68
    // The dock can hide until the pointer reaches the bottom edge; windows
    // then reach down to the edge.
    readonly property bool dockAutoHide: dock && Config.macDockAutoHide

    // Where panels open: "top-center" | "top-right" | "bottom-center" |
    // "bottom-right" | "center"
    readonly property string launcherAnchor: voidline ? "top-center" : (windows ? "bottom-center" : "center")
    readonly property string quickAnchor: windows ? "bottom-right" : "top-right"
    // Launcher size: the Windows style gets a narrower, taller start menu.
    readonly property int launcherWidth: windows ? 560 : 700
    readonly property int launcherHeight: windows ? 680 : 640
    readonly property int launcherColumns: windows ? 5 : 6
    // The calendar opens under the clock; the workspace menu under the dots.
    readonly property string calendarAnchor: voidline ? "top-left" : quickAnchor
    readonly property string workspaceAnchor: voidline ? "top-center" : quickAnchor
    readonly property string notificationAnchor: windows ? "bottom-right" : "top-right"
    readonly property int panelGap: 10
}
