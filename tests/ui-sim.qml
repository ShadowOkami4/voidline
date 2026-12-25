//@ pragma UseQApplication
// A self-running UI check, loaded by tests/ui-sim.sh in place of shell.qml
// in an offscreen Quickshell (no window on your desktop, no compositor).
// It opens every Settings page at two sizes, draws every widget variant and
// bar chip, simulates clicks and wheel turns with QtTest's TestEvent, saves
// a picture of each step and looks for drawing faults:
//   overflow  a painted child (fill, text, image, canvas) reaching past the
//             rounded, filled container it sits in, with nothing clipping it
//   text      a single-line text wider than its box, neither elided nor wrapped
// Findings go to OUT/report.txt, pictures to OUT/*.png.
import Quickshell
import Quickshell.Io
import QtQuick
import QtTest
import qs.core
import qs.services
import qs.settings
import qs.applets
import qs.m3 as M3
import "ui-sim.js" as S

ShellRoot {
    id: root
    readonly property string out: Quickshell.env("UI_SIM_OUT") || "/tmp/ui-sim"
    readonly property string only: Quickshell.env("UI_SIM_ONLY") || ""
    property var lines: []
    property int faults: 0
    function log(s) { lines.push(s); console.log("ui-sim: " + s) }

    TestEvent { id: ev }
    FileView { id: report; path: root.out + "/report.txt" }

    SettingsWindow { id: win; width: 1080; height: 760 }

    // The lab: one widget or chip at a time, on a plain surface.
    FloatingWindow {
        id: lab
        implicitWidth: 900; implicitHeight: 700
        color: M3.Md.surface
        visible: true
        Item { id: stage; anchors.fill: parent }
    }
    Component { id: viewC
        Rectangle {
            property alias kind: v.kind
            property alias options: v.options
            // As the desktop sizes it: the view's own size.
            width: v.item ? v.item.implicitWidth : 0
            height: v.item ? v.item.implicitHeight : 0
            radius: v.bare ? 0 : Math.min(v.cardRadius, height / 2)
            color: v.bare ? "transparent" : M3.Md.surfaceContainer
            WidgetView { id: v; anchors.fill: parent; live: true }
        }
    }
    Component { id: chipC
        Rectangle {
            property alias kind: c.kind
            property alias ch: c.ch
            property alias sample: c.sample
            width: c.implicitWidth + 24; height: c.ch + 16
            radius: M3.Md.cornerM; color: M3.Md.surfaceContainer
            BarChip { id: c; x: 12; anchors.verticalCenter: parent.verticalCenter; live: true }
        }
    }

    // ---- helpers ------------------------------------------------------------------
    Component { id: timerC; Timer {} }
    function wait(ms) {
        return new Promise(done => {
            const t = timerC.createObject(root, { interval: ms })
            t.triggered.connect(() => { t.destroy(); done() })
            t.start()
        })
    }
    function shot(item, name) {
        return new Promise(done => {
            if (!item || item.width <= 0 || item.height <= 0) { log("shot " + name + ": nothing to draw"); done(); return }
            if (!item.grabToImage(r => { r.saveToFile(root.out + "/" + name + ".png"); done() })) { log("shot " + name + ": grab failed"); done() }
        })
    }
    function typeOf(o) { return String(o).replace(/\(0x[0-9a-f]+.*$/, "").replace(/_QML(TYPE)?_\d+/, "").replace(/^QQuick/, "") }
    function where(o) {
        const parts = []
        for (let p = o, i = 0; p && i < 4; p = p.parent, i++) parts.push(typeOf(p) + (p.objectName ? "#" + p.objectName : ""))
        return parts.join(" < ")
    }
    function alphaOf(c) { return c === undefined || c === null ? 0 : (c.a !== undefined ? c.a : 0) }
    function painted(o) {
        const t = typeOf(o)
        if (o.text !== undefined && o.contentWidth !== undefined) return String(o.text).length > 0
        if (t === "Image" || t === "Canvas" || t.indexOf("Blob") >= 0 || t.indexOf("Shape") >= 0) return true
        if (o.color !== undefined && o.radius !== undefined) return alphaOf(o.color) > 0.05 || (o.border && o.border.width > 0)
        return false
    }
    function isContainer(o) {
        return o.radius !== undefined && o.radius > 2 && o.color !== undefined && alphaOf(o.color) > 0.05
            && o.width > 0 && o.height > 0 && typeOf(o).indexOf("ClippingRectangle") < 0
    }
    // Walk the visible tree under `top`; report what spills.
    function inspect(top, label) {
        const found = []
        const winItem = top
        function visit(o, container, clipped) {
            if (!o || o.visible === false || o.opacity === 0) return
            if (o.z !== undefined && o.z >= 100) return          // tooltips, popups
            const t = typeOf(o)
            if (container && !clipped && o !== container && painted(o) && o.width > 0 && o.height > 0) {
                const r = o.mapToItem(container, 0, 0, o.width, o.height)
                const over = Math.max(-r.x, -r.y, r.x + r.width - container.width, r.y + r.height - container.height)
                if (over > 2) {
                    const at = o.mapToItem(winItem, 0, 0)
                    found.push("overflow " + Math.round(over) + "px  " + where(o) + "  in " + typeOf(container)
                        + "  at " + Math.round(at.x) + "," + Math.round(at.y) + " " + Math.round(o.width) + "x" + Math.round(o.height))
                }
            }
            if (o.contentWidth !== undefined && o.text !== undefined && o.elide === Text.ElideNone && o.wrapMode === Text.NoWrap
                    && o.width > 0 && String(o.text).length > 0 && o.contentWidth > o.width + 3 && o.horizontalAlignment !== undefined
                    && o.clip !== true && o.lineCount <= 1) {
                // Only when something sized the box, not a text left at its natural width.
                const at = o.mapToItem(winItem, 0, 0)
                found.push("text " + Math.round(o.contentWidth - o.width) + "px past  \"" + String(o.text).slice(0, 40) + "\"  " + where(o)
                    + "  at " + Math.round(at.x) + "," + Math.round(at.y))
            }
            // Something between the container and the child that clips hides
            // the spill; a new container starts afresh.
            const selfClips = o.clip === true || t.indexOf("ClippingRectangle") >= 0 || t.indexOf("Flickable") >= 0
                || t.indexOf("ListView") >= 0 || t.indexOf("GridView") >= 0
            const next = isContainer(o) ? o : container
            const childClipped = next === container ? (clipped || selfClips) : selfClips
            const kids = o.children || []
            for (let i = 0; i < kids.length; i++) visit(kids[i], next, childClipped)
        }
        visit(top, null, false)
        // Same fault reported for each repeated tile: keep it once.
        const uniq = [...new Set(found)]
        for (const f of uniq) { log("FAULT [" + label + "] " + f); faults++ }
        return uniq.length
    }
    function want(name) { return !root.only || name.indexOf(root.only) >= 0 }
    function check(cond, what) { if (cond) log("ok    " + what); else { log("FAIL  " + what); faults++ } }

    // ---- the suite (tests/ui-sim.js) ----------------------------------------------
    function findType(top, name, pred) {
        const kids = top.children || []
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i]
            if (k.visible !== false && typeOf(k).indexOf(name) >= 0 && (!pred || pred(k))) return k
            const r = findType(k, name, pred)
            if (r) return r
        }
        return null
    }
    function findBy(top, pred) {
        const kids = top.children || []
        for (let i = 0; i < kids.length; i++) {
            const k = kids[i]
            if (k.visible !== false && pred(k)) return k
            const r = findBy(k, pred)
            if (r) return r
        }
        return null
    }
    function fail() { faults++ }
    readonly property var ctx: ({ win: win, wait: wait, shot: shot, inspect: inspect, log: log, check: check, want: want,
        findBy: findBy, findType: findType, typeOf: typeOf, ev: ev, stage: stage, viewC: viewC, chipC: chipC,
        Widgets: Widgets, Pages: Pages, Lang: Lang, Md: M3.Md, fail: fail })
    function drive(g, done) {
        let r
        try { r = g.next() } catch (e) { log("FAIL  harness: " + e + " " + (e.stack || "")); faults++; done(); return }
        if (r.done) { done(); return }
        Promise.resolve(r.value).then(() => drive(g, done))
    }
    function run() {
        const steps = [S.pages, S.wheel, S.widgets, S.game]
        const next = i => {
            if (i >= steps.length) {
                log("done: " + faults + " finding(s)")
                report.setText(lines.join("\n") + "\n")
                wait(500).then(() => Qt.quit())
                return
            }
            drive(steps[i](ctx), () => next(i + 1))
        }
        wait(2500).then(() => next(0))
    }
    Component.onCompleted: run()
}