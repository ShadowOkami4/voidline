import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Spiele (Super + G): the game library full screen on the screen in use,
// made for the sofa as much as for the desk. The game in focus fills the
// background with its hero art; its logo, when it was played and the start
// profile (Settings > Games) sit on the left with a large "Play". The
// library runs along the bottom as a carousel, the game in focus as the
// large item. Arrows or a controller move, Enter or A starts, Esc or B
// closes. The picture button chooses art: Steam's own, your own file or
// SteamGridDB (with its API key), written to Steam's own grid folder so
// Steam shows the same (see gridart.py).
PanelWindow {
    id: win

    readonly property bool open: Shell.panel === "games"
    property real progress: open ? 1 : 0
    // Opens as frosted glass (Hyprland blurs this layer, see WmConfig) that
    // grows a little into place and turns solid; its parts arrive one after
    // the other (GameBoard.intro). Closing fades it back, quicker. Only a
    // scale and a fade move the screen: nothing is drawn into a full-screen
    // texture first, so the frames stay cheap on a 4K screen too.
    Behavior on progress {
        NumberAnimation {
            duration: win.open ? Motion.spatialSlow : Motion.effectsSlow
            easing.type: Easing.BezierSpline
            easing.bezierCurve: win.open ? Motion.spatialCurve : Motion.effectsSlowCurve
        }
    }

    onVisibleChanged: if (!visible) board.reset()
    screen: Shell.screen || Shell.mainScreen
    visible: open || progress > 0.001
    anchors { top: true; bottom: true; left: true; right: true }
    // Over the bar and the frame too (see Shell.coverZone).
    exclusiveZone: Shell.coverZone
    color: "transparent"
    WlrLayershell.namespace: "voidline-games"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Drawn for 1920 × 1200 and scaled; wider screens get more room to the side.
    readonly property real k: width / height >= 1.6 ? height / 1200 : width / 1920

    Item {
        id: sheet
        width: win.width; height: win.height
        // from 94 % and a little below; the spring's overshoot is let through
        // on the scale only, so the edges never leave the screen by much
        scale: 0.94 + 0.06 * Math.min(1.01, win.progress)
        y: Math.max(0, 1 - win.progress) * 48 * win.k
        opacity: Math.min(1, win.progress * 2.2)
    GameBoard {
        id: board
        open: win.open
        width: win.width / win.k
        height: win.height / win.k
        scale: win.k
        transformOrigin: Item.TopLeft
        intro: win.progress
    }
    }
}
