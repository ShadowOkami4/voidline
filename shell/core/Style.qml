pragma Singleton

import Quickshell
import QtQuick

// A style is a layout preset, not a colour theme. Every surface reads its
// geometry from here, so adding a style means adding one branch per property
// (and, if it needs a new bar arrangement, one layout file in bar/).
Singleton {
    id: style

    // The style on screen. It follows Config.style, but when the style
    // changes while the shell runs, it waits until every screen has a
    // picture of the old look (StyleShift), so the new one can be revealed
    // over it instead of popping in.
    property string name: ""
    Component.onCompleted: name = Config.style
    property int shifters: 0        // StyleShift overlays that want a picture first
    property int shotsReady: 0
    property string from: ""        // the style being left, during a change
    signal shiftAsked()             // overlays: take the picture now
    signal shiftDone()              // overlays: the new style is on, reveal it
    function shotReady() { if (++shotsReady >= shifters) commit() }
    function commit() {
        if (name === Config.style) return
        shiftTimeout.stop()
        name = Config.style
        shiftDone()
    }
    Connections {
        target: Config
        function onStyleChanged() {
            if (!Config.loaded || style.shifters === 0 || Config.reduceMotion || style.name === "") {
                style.name = Config.style
                return
            }
            style.from = style.name
            style.shotsReady = 0
            shiftTimeout.restart()
            style.shiftAsked()
        }
    }
    // A screen that cannot take a picture (no screencopy) must not hold the
    // change up for long.
    Timer { id: shiftTimeout; interval: 600; onTriggered: style.commit() }

    readonly property bool voidline: name === "voidline"
    readonly property bool windows: name === "windows"
    readonly property bool macos: name === "macos"

    // Bar
    readonly property string barEdge: windows ? "bottom" : "top"
    readonly property int barHeight: windows ? 52 : (macos ? 34 : 44)
    readonly property color barColor: macos ? Theme.alpha(Theme.surface, 0.78) : Theme.surfaceContainerLow

    // Voidline: the bar continues into a thin frame around the screen and
    // panels grow out of it, joined with concave curves.
    readonly property bool framed: voidline
    readonly property int frameWidth: framed ? 6 : 0
    readonly property int frameRadius: 22
    readonly property bool attachedPanels: voidline

    // macOS: floating dock at the bottom.
    readonly property bool dock: macos
    readonly property int dockHeight: 68

    // Where panels open: "top-center" | "top-right" | "bottom-center" |
    // "bottom-right" | "center"
    readonly property string launcherAnchor: voidline ? "top-center" : (windows ? "bottom-center" : "center")
    readonly property string quickAnchor: windows ? "bottom-right" : "top-right"
    // Launcher size: the Windows style gets a narrower, taller start menu.
    readonly property int launcherWidth: windows ? 560 : 700
    readonly property int launcherHeight: windows ? 680 : 640
    readonly property int launcherColumns: windows ? 5 : 6
    readonly property string calendarAnchor: voidline ? "top-center" : quickAnchor
    readonly property string notificationAnchor: windows ? "bottom-right" : "top-right"
    readonly property int panelGap: 10
}
