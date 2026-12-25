//@ pragma UseQApplication
// Voidline Settings prototype (Material 3 Expressive for the desktop).
// Started by prototype/settings-m3/run.sh in a separate Quickshell
// instance; the running shell and its settings are not touched.
import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.m3

ShellRoot {
    AppWindow { id: win }

    // For screenshots and the recorded drag (run.sh shot / demo).
    IpcHandler {
        target: "proto"
        function page(id: string): void { Proto.page = id }
        function size(w: int, h: int): void { win.width = w; win.height = h }
        function intensity(v: real): void { Proto.intensity = v }
        function style(s: string, variant: string): void { Proto.style = s; if (variant) Proto.setVariant(s, variant) }
        function dark(on: bool): void { Proto.dark = on }
        function bar(tone: string, a: real): void { Proto.barTone = tone; Proto.barAlpha = a }
        function winsize(s: string): void { Proto.winSize = s }
        function panel(which: string): void { Proto.deskPanel = which }
        function desk(view: string, gone: string): void { Proto.deskView = view; Proto.deskGone = gone ? gone.split(",") : [] }
        function chooseWidget(id: string): void { Proto.widgetPick = ""; Proto.widgetPick = id }
        function screen(which: string): void { Proto.screen = which }
        function intro(t: real): void { Proto.introT = t }
        function ask(on: bool): void { Proto.loginAsk = on }
        function art(on: bool): void { Proto.gameArt = on }
        function walltab(t: string): void { Proto.wallTab = t }
        function seed(hex: string): void { if (hex === "") { Proto.colorSource = "wallpaper"; return } Proto.colorSource = "custom"; Proto.accent = hex }
        function look(l: string): void { Proto.glassLab = l === "liquid"; Proto.widgetLook = l }
        function pick(id: string): void { Proto.widgetPick = id }
        function capture(): void { Proto.captureEngine(Proto.wallpaperKey) }
        function opt(o: string): void { Proto.widgetOpt = o }
        function variant(v: string): void { Proto.widgetVar = v }
        function rec(on: string): void { Proto.recording = on === "1"; Proto.recSince = Date.now() - 754000 }
        function search(text: string): void { Proto.page = "home"; search.text = text; search.restart() }
        function ready(): string { return win.pageItem ? "yes" : "no" }
        function grab(path: string): void { win.body.grabToImage(r => r.saveToFile(path)) }
        function size2(): string { return win.width + "x" + win.height }
                // Walk the Tab order n steps (as pressing Tab would), for focus-ring checks.
        function tab(n: int): string {
            win.requestActivate()
            let it = win.activeFocusItem ?? win.body
            for (let i = 0; i < n; ++i) { it = it.nextItemInFocusChain(true); }
            it.forceActiveFocus(Qt.TabFocusReason)
            return String(win.activeFocusItem) + " " + (win.activeFocusItem.headline ?? win.activeFocusItem.text ?? win.activeFocusItem.modelData?.label ?? "")
        }
        function colors(): string { return Proto.wallpaper + " :: " + JSON.stringify(Proto.quant.colors.map(c => String(c))) + " :: " + JSON.stringify(Proto.wallColors.map(c => String(c))) }
        function wall(name: string, pick: int, style: string): void {
            const w = win.pageItem?.walls?.find(x => x.name === name)
            if (w) { Proto.wallpaper = w.thumb; Proto.wallpaperName = w.name }
            Proto.wallPick = pick; if (style) Proto.schemeStyle = style
        }
        function scrollY(): real { return win.pageItem?.contentY ?? -1 }
        function scrollTo(y: real): void { if (win.pageItem) win.pageItem.contentY = Math.min(y, Math.max(0, win.pageItem.contentHeight - win.pageItem.height)) }
        // Drag DP-2 around DP-3 with a drawn pointer, saving frames to dir.
        function demo(dir: string): void { demo.dir = dir; demo.t = 0; demo.frame = 0; demo.start() }
        function demoDone(): bool { return !demo.running && demo.frame > 0 }
    }

    Timer { id: search; property string text; interval: 400; onTriggered: win.pageItem?.query?.(text) }
    Timer {
        id: demo
        property string dir: ""
        property real t: 0
        property int frame: 0
        property var arr: null
        property point grab: Qt.point(0, 0)
        // Proposed top-left of DP-2 over time (logical), with pauses.
        readonly property var keys: [
            [0.00, 2560, 360], [0.10, 2560, 360], [0.28, 2620, 40], [0.36, 2600, 10],
            [0.55, 2300, 1100], [0.75, 700, 1480], [0.86, 330, 1450], [0.92, 330, 1450], [1.0, 330, 1450]
        ]
        interval: 40
        repeat: true
        onTriggered: {
            if (!arr) {
                arr = win.pageItem?.arranger ?? null
                if (!arr) return
            }
            const i = 1   // DP-2
            const s = arr.sizes[i]
            grab = Qt.point(s.w * arr.k / 2, s.h * arr.k / 2)
            let k0 = keys[0], k1 = keys[keys.length - 1]
            for (let n = 0; n < keys.length - 1; ++n) if (t >= keys[n][0] && t <= keys[n + 1][0]) { k0 = keys[n]; k1 = keys[n + 1]; break }
            const f = k1[0] > k0[0] ? (t - k0[0]) / (k1[0] - k0[0]) : 1
            const e = f < 0.5 ? 2 * f * f : 1 - Math.pow(-2 * f + 2, 2) / 2
            const x = k0[1] + (k1[1] - k0[1]) * e, y = k0[2] + (k1[2] - k0[2]) * e
            arr.showPointer = true
            if (t >= 0.08 && arr.dragging < 0 && t < 0.9) arr.begin(i)
            if (arr.dragging >= 0) arr.moveTo(i, x, y)
            arr.pointerDown = arr.dragging >= 0
            arr.pointer = Qt.point(arr.ox + x * arr.k + grab.x, arr.oy + y * arr.k + grab.y)
            if (t >= 0.9 && arr.dragging >= 0) arr.end()
            const name = dir + "/f" + String(frame).padStart(4, "0") + ".png"
            win.body.grabToImage(r => r.saveToFile(name))
            frame++
            t += 0.006
            if (t > 1.12) { stop(); arr.showPointer = false; arr = null }
        }
    }
}
