import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Displays. Chips pick a screen; the picture of how the screens sit next to
// each other is the main pane (click one to select it, drag it to where it
// really stands), the selected screen's settings the pane beside it.
// A new mode is applied first and saved only once confirmed, so a mode the
// screen cannot show never locks you out. Moving screens needs no confirmation.
ColumnLayout {
    id: page
    spacing: 24

    // Not readonly: tests/page-shot.sh shows sample layouts with it.
    property var outputs: Compositor.outputs
    property string selected: ""
    readonly property var current: outputs.find(o => o.name === selected) ?? (outputs[0] ?? null)
    readonly property bool several: outputs.length > 1

    Component.onCompleted: Compositor.refreshOutputs()

    // ---- mode changes: apply, then keep or revert ----------------------------------------
    // Pending confirmation: { name, mode, scale, oldMode, oldScale }
    property var pending: null
    property int secondsLeft: 0

    function resolutionOf(mode) { return mode.split("@")[0] }
    function rateOf(mode) { return parseFloat(mode.split("@")[1]) }
    // transform: 0-3 quarter turns; hdr: "hdr", "sdr" or "" (not chosen).
    function saveMode(name, mode, scale, transform, hdr) {
        const entry = [name, mode, scale, transform ?? 0, hdr ?? ""].join("|")
        Config.displays = Config.displays.filter(e => e.split("|")[0] !== name).concat([entry])
    }
    function savedOf(name) { return WmConfig.displays.find(d => d.name === name) ?? null }
    // Every screen needs its mode written down before it can be placed,
    // mirrored or switched off. A screen that is off reports no mode, so its
    // best one is used.
    function rememberModes() {
        for (const o of outputs) {
            if (Config.displays.some(e => e.split("|")[0] === o.name)) continue
            const mode = /^[1-9]\d*x[1-9]\d*@/.test(o.mode) ? o.mode : (o.modes[0] ?? "")
            if (mode) saveMode(o.name, mode, o.scale > 0 ? o.scale : 1, o.transform ?? 0, "")
        }
    }

    // ---- how the screens are used: extend, duplicate, or only one -----------------------
    function nice(o) { return o.name.startsWith("eDP") || o.name.startsWith("LVDS") ? Lang.t("Laptop screen") : o.name }
    function stateOf(o) { return o.disabled ? "off" : (o.mirror ? "mirror" : "on") }
    // "extend" | "duplicate" | "only:<name>" | "custom"
    readonly property string layout: {
        if (outputs.length < 2) return "extend"
        const on = outputs.filter(o => stateOf(o) === "on"), off = outputs.filter(o => stateOf(o) === "off")
        if (on.length === outputs.length) return "extend"
        if (on.length === 1 && off.length === outputs.length - 1) return "only:" + on[0].name
        if (on.length === 1 && off.length === 0) return "duplicate"
        return "custom"
    }
    readonly property var layouts: {
        const list = [
            { value: "extend", icon: "view_column_2", label: Lang.t("Extend"), hint: Lang.t("One big desktop across all screens") },
            { value: "duplicate", icon: "content_copy", label: Lang.t("Duplicate"), hint: Lang.t("The same picture on every screen") }
        ]
        for (const o of outputs)
            list.push({ value: "only:" + o.name, icon: nice(o) === o.name ? "desktop_windows" : "laptop_chromebook",
                label: Lang.t("Only %1", nice(o) === o.name ? o.name : Lang.t("laptop")), hint: Lang.t("Other screens are switched off") })
        return list
    }

    // The size a screen has on the desktop, also while it is off (from its
    // saved mode and scale).
    function sizeOf(o) {
        if (o.w > 1 && o.h > 1 && !o.disabled) return { w: o.w, h: o.h }
        const saved = WmConfig.displays.find(d => d.name === o.name)
        const m = (saved ? saved.mode : (o.modes[0] ?? "1920x1080@60")).match(/^(\d+)x(\d+)/)
        const s = saved ? saved.scale : (o.scale > 0 ? o.scale : 1)
        return m ? { w: Math.round(parseInt(m[1]) / s), h: Math.round(parseInt(m[2]) / s) } : { w: 1920, h: 1080 }
    }
    // Where a screen sits now or sat last: { x, y } or null.
    function spotOf(o) {
        const p = WmConfig.places[o.name]
        if (p && typeof p === "object") return p
        if (WmConfig.spots[o.name]) return WmConfig.spots[o.name]
        return stateOf(o) === "on" ? { x: o.x, y: o.y } : null
    }

    // Writes one state per screen: { name: "on" | "mirror" | "off" }. Every
    // screen that is on gets a fixed place: the one it has, or the one it had
    // before it went off; a screen that goes off keeps its place written down
    // for when it comes back. Asks to be confirmed, like a new mode.
    function useScreens(states) {
        if (!Object.values(states).includes("on")) return        // never all off
        rememberModes()
        const old = Config.displayPlaces.slice()
        const entries = [], taken = []
        const free = (x, y, sz) => !taken.some(t => x < t.x + t.w && x + sz.w > t.x && y < t.y + t.h && y + sz.h > t.y)
        // Screens that stay on first, then the ones that come back.
        const ordered = outputs.slice().sort((a, b) => (stateOf(a) === "on" ? 0 : 1) - (stateOf(b) === "on" ? 0 : 1))
        for (const o of ordered) {
            const want = states[o.name] ?? stateOf(o)
            const spot = spotOf(o)
            if (want === "mirror" || want === "off") {
                entries.push(o.name + "=" + want + (spot ? "@" + spot.x + "," + spot.y : ""))
                continue
            }
            const sz = sizeOf(o)
            let at = spot && free(spot.x, spot.y, sz) ? spot : null
            // No place, or it is taken now: right of everything else.
            if (!at) at = { x: taken.reduce((m, t) => Math.max(m, t.x + t.w), 0), y: 0 }
            taken.push({ x: at.x, y: at.y, w: sz.w, h: sz.h })
            entries.push(o.name + "=" + at.x + "," + at.y)
        }
        Config.displayPlaces = entries
        pending = { layout: true, old: old }
        secondsLeft = 15
        countdown.restart()
        reread.restart()
    }
    function setLayout(kind) {
        const states = {}
        const main = kind.startsWith("only:") ? kind.slice(5) : (outputs.find(o => nice(o) !== o.name) ?? outputs[0]).name
        for (const o of outputs)
            states[o.name] = kind === "extend" ? "on" : (o.name === main ? "on" : (kind === "duplicate" ? "mirror" : "off"))
        useScreens(states)
    }
    function setState(name, state) {
        const states = {}
        for (const o of outputs) states[o.name] = o.name === name ? state : stateOf(o)
        // The screen the others copy cannot disappear: they go back to normal.
        if (state !== "on" && !Object.values(states).includes("on")) return
        useScreens(states)
    }

    // hdr: "hdr", "sdr" or "" (leave the colours as they are).
    function apply(output, mode, scale, transform, hdr) {
        const saved = savedOf(output.name)
        pending = { name: output.name, mode: mode, scale: scale, transform: transform, hdr: hdr,
            oldMode: output.mode, oldScale: output.scale, oldTransform: output.transform ?? 0,
            oldHdr: saved ? saved.hdr : "", wasHdr: !!output.hdr }
        secondsLeft = 15
        Compositor.applyOutput(output.name, mode, scale, transform, hdr === "" ? undefined : hdr === "hdr")
        countdown.restart()
    }
    function keep() {
        countdown.stop()
        if (!pending.layout) saveMode(pending.name, pending.mode, pending.scale, pending.transform, pending.hdr)
        pending = null
    }
    function revert() {
        countdown.stop()
        if (pending && pending.layout) { Config.displayPlaces = pending.old; reread.restart() }
        else if (pending) Compositor.applyOutput(pending.name, pending.oldMode, pending.oldScale, pending.oldTransform,
            pending.hdr === pending.oldHdr ? undefined : pending.wasHdr)
        pending = null
    }
    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: { page.secondsLeft -= 1; if (page.secondsLeft <= 0) page.revert() }
    }

    // ---- arrangement ---------------------------------------------------------------------
    // Positions just set by dragging, shown until the compositor reports them back.
    property var draft: ({})
    onOutputsChanged: draft = ({})
    Timer { id: reread; interval: 1200; onTriggered: Compositor.refreshOutputs() }

    function rectOf(o) {
        const d = draft[o.name]
        return { x: d ? d.x : o.x, y: d ? d.y : o.y, w: Math.max(1, o.w), h: Math.max(1, o.h) }
    }
    readonly property var placed: outputs.filter(o => !o.mirror && !o.disabled)
    // The compositor's list is a new one after every look. The picture and
    // the lists below are built from names, which stay the same, so a look
    // does not tear down and rebuild what is on screen.
    readonly property string placedNames: placed.map(o => o.name).join("\n")
    readonly property string otherNames: outputs.filter(o => o.mirror || o.disabled).map(o => o.name).join("\n")
    readonly property var nobody: ({ name: "", description: "", mode: "0x0@0", scale: 1, modes: [], x: 0, y: 0, w: 1, h: 1, mirror: false, disabled: false })
    function byName(name) { return outputs.find(o => o.name === name) ?? nobody }
    readonly property bool mirrorable: Compositor.name === "hyprland" && several

    // Finds the nearest spot where screen `name` touches another one without
    // overlapping any, lining its edges up when they are close. Also says
    // where that is: side (left, right, above, below) of screen `to`, and
    // which edges line up (`line`: top, middle, bottom, left, center, right).
    function snap(name, x, y) {
        const me = rectOf(byName(name))
        const others = placed.filter(o => o.name !== name)
        if (others.length === 0) return { x: 0, y: 0, side: "", to: "", line: "" }
        const pull = Math.max(40, 28 / Math.max(0.01, desk.k))
        const overlaps = (cx, cy) => others.some(o => {
            const q = rectOf(o)
            return cx < q.x + q.w - 0.5 && cx + me.w > q.x + 0.5 && cy < q.y + q.h - 0.5 && cy + me.h > q.y + 0.5
        })
        const lineUp = (want, spots, kinds) => {
            let best = null
            spots.forEach((c, n) => { if (Math.abs(c - want) < pull && (!best || Math.abs(c - want) < Math.abs(best.at - want))) best = { at: c, kind: kinds[n] } })
            return best
        }
        let best = null
        const consider = t => {
            t.x = Math.round(t.x); t.y = Math.round(t.y)
            if (overlaps(t.x, t.y)) return
            t.d = Math.hypot(t.x - x, t.y - y)
            if (!best || t.d < best.d) best = t
        }
        for (const o of others) {
            const q = rectOf(o)
            for (const cx of [q.x + q.w, q.x - me.w]) {
                let cy = Math.max(q.y - me.h + 60, Math.min(q.y + q.h - 60, y))
                const l = lineUp(cy, [q.y, q.y + (q.h - me.h) / 2, q.y + q.h - me.h], ["top", "middle", "bottom"])
                if (l) cy = l.at
                consider({ x: cx, y: cy, side: cx > q.x ? "right" : "left", to: o.name, line: l ? l.kind : "" })
            }
            for (const cy of [q.y + q.h, q.y - me.h]) {
                let cx = Math.max(q.x - me.w + 60, Math.min(q.x + q.w - 60, x))
                const l = lineUp(cx, [q.x, q.x + (q.w - me.w) / 2, q.x + q.w - me.w], ["left", "center", "right"])
                if (l) cx = l.at
                consider({ x: cx, y: cy, side: cy > q.y ? "below" : "above", to: o.name, line: l ? l.kind : "" })
            }
        }
        if (best) return best
        const q = rectOf(others[0])
        return { x: q.x + q.w, y: q.y, side: "right", to: others[0].name, line: "top" }
    }
    function snapWords(s) {
        if (!s || !s.to) return ""
        const o = byName(s.to)
        const where = ({ right: Lang.t("right of %1"), left: Lang.t("left of %1"), above: Lang.t("above %1"), below: Lang.t("below %1") })[s.side] ?? "%1"
        const line = ({ top: Lang.t("tops line up"), middle: Lang.t("centred"), bottom: Lang.t("bottoms line up"),
            left: Lang.t("left edges line up"), center: Lang.t("centred"), right: Lang.t("right edges line up") })[s.line]
        return Lang.t("Snaps in") + " · " + where.replace("%1", shortName(o)) + (line ? " · " + line : "")
    }

    // While a screen is dragged: where it would land. name "" clears it.
    property var landing: null
    function preview(name, x, y) {
        if (!name) { landing = null; return }
        const me = rectOf(byName(name))
        const spot = snap(name, x, y)
        landing = { x: spot.x, y: spot.y, w: me.w, h: me.h, side: spot.side, to: spot.to, line: spot.line }
    }
    // Arrow keys: the next spot in that direction.
    function nudge(name, dx, dy) {
        if (placed.length < 2 || (pending && !pending.layout)) return
        const r = rectOf(byName(name))
        for (let step = 60; step < 8000; step *= 1.6) {
            const s = snap(name, r.x + dx * step, r.y + dy * step)
            if ((s.x !== r.x || s.y !== r.y) && Math.sign(s.x - r.x) !== -dx && Math.sign(s.y - r.y) !== -dy) { place(name, s.x, s.y); return }
        }
    }
    // Lines the selected screen up with the start, middle or end of the
    // edge of its nearest neighbour.
    function nearestTo(name) {
        const m = rectOf(byName(name))
        let best = null, bd = 1e12
        for (const o of placed) {
            if (o.name === name) continue
            const q = rectOf(o)
            const d = Math.hypot(q.x + q.w / 2 - m.x - m.w / 2, q.y + q.h / 2 - m.y - m.h / 2)
            if (d < bd) { bd = d; best = q }
        }
        return best
    }
    function sideways(name) {
        const m = rectOf(byName(name)), q = nearestTo(name)
        return !q || m.x >= q.x + q.w - 1 || m.x + m.w <= q.x + 1
    }
    function align(name, kind) {
        const m = rectOf(byName(name)), q = nearestTo(name)
        if (!q) return
        let x = m.x, y = m.y
        if (sideways(name)) y = kind === "start" ? q.y : kind === "middle" ? q.y + (q.h - m.h) / 2 : q.y + q.h - m.h
        else x = kind === "start" ? q.x : kind === "middle" ? q.x + (q.w - m.w) / 2 : q.x + q.w - m.w
        place(name, Math.round(x), Math.round(y))
    }

    // The model without the maker's company words: "Lenovo L24i-10".
    function shortName(o) {
        if (isLaptop(o)) return Lang.t("Laptop screen")
        const m = modelOf(o).replace(/\b(Group|Limited|Ltd\.?|Inc\.?|Co\.?|Corporation|Corp\.?|Technology|Electronics)(?=\s|$)/gi, "").replace(/\s+/g, " ").trim()
        return m || o.name
    }
    // The screen's wallpaper (the preview of a live one), for its tile.
    function paperOf(name) {
        const engine = Config.engineOf(Config.entryFor(name))
        if (engine) { const it = Wallpapers.engineItem(engine); return it && it.preview ? "file://" + it.preview : "" }
        const s = Quickshell.screens.find(x => x.name === name)
        return Config.wallpaper.length > 0 && s ? "file://" + Config.wallpaperFor(s) : ""
    }

    // Saves where every screen sits (top-left screen at 0,0) and applies it.
    // Asks to be kept like any other display change; Revert goes back to the
    // layout before the first move.
    function place(name, x, y) {
        const spot = snap(name, x, y)
        const next = {}
        for (const o of placed) { const r = rectOf(o); next[o.name] = { x: r.x, y: r.y } }
        next[name] = { x: spot.x, y: spot.y }
        const minX = Math.min(...Object.values(next).map(p => p.x)), minY = Math.min(...Object.values(next).map(p => p.y))
        const entries = []
        for (const n of Object.keys(next)) {
            next[n] = { x: next[n].x - minX, y: next[n].y - minY }
            entries.push(n + "=" + next[n].x + "," + next[n].y)
        }
        // Screens that are off or mirrored keep their entry, with the place
        // they had before.
        for (const o of outputs) {
            if (!o.disabled && !o.mirror) continue
            const saved = Config.displayPlaces.find(e => e.startsWith(o.name + "=") && /=(off|mirror)/.test(e))
            entries.push(saved ?? (o.name + (o.disabled ? "=off" : "=mirror")))
        }
        rememberModes()
        const before = pending && pending.layout ? pending.old : Config.displayPlaces.slice()
        draft = next
        Config.displayPlaces = entries
        pending = { layout: true, old: before }
        secondsLeft = 15
        countdown.restart()
        reread.restart()
    }
    // ---- keep or go back --------------------------------------------------------------
    M3.Dialog {
        parent: page.Window.window ? page.Window.window.contentItem : page
        open: !!page.pending
        icon: "desktop_windows"
        title: page.pending && page.pending.layout ? Lang.t("Keep this screen setup?") : Lang.t("Keep these display settings?")
        text: Lang.t("Reverting in ") + page.secondsLeft + Lang.t(" seconds.")
        M3.Button { variant: "text"; text: Lang.t("Revert"); onClicked: page.revert() }
        M3.Button { variant: "text"; text: Lang.t("Keep"); onClicked: page.keep() }
    }

    // ---- the screens: a picture of the desk, and how they are used ----------------------
    readonly property string mainName: Config.mainScreen.length > 0 && Quickshell.screens.some(s => s.name === Config.mainScreen)
        ? Config.mainScreen : (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    function isLaptop(o) { return /^(eDP|LVDS|DSI)/.test(o.name) }
    function modelOf(o) {
        const s = Quickshell.screens.find(x => x.name === o.name)
        return s && s.model ? s.model : (o.description || "")
    }
    function facts(o) {
        const rate = Math.round(rateOf(o.mode) || 0)
        return resolutionOf(o.mode).replace("x", " × ") + (rate > 0 ? "  ·  " + rate + " Hz" : "") + "  ·  " + Math.round((o.scale || 1) * 100) + " %"
    }

    // Which screen: also the keyboard way to pick one.
    Flow {
        visible: page.outputs.length > 1
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: page.outputs
            M3.Chip {
                required property var modelData
                required property int index
                text: (index + 1) + "  " + page.shortName(modelData)
                icon: modelData.disabled ? "desktop_access_disabled" : modelData.mirror ? "content_copy" : (modelData.transform ?? 0) % 2 === 1 ? "crop_portrait" : "crop_landscape"
                selected: !!page.current && page.current.name === modelData.name
                onClicked: page.selected = modelData.name
            }
        }
    }

    GridLayout {
        id: split
        Layout.fillWidth: true
        columns: page.width >= 1000 ? 2 : 1
        columnSpacing: 24
        rowSpacing: 24

    // The desk takes the room the window gives it. Screens keep their real
    // proportions (logical size, so scale and rotation count) and places.
    ColumnLayout {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        spacing: 16

    Rectangle {
        id: desk
        Layout.fillWidth: true
        readonly property real room: Window.height > 0 ? Window.height - 250 : 460
        implicitHeight: Math.round(Math.max(page.several ? 480 : 320, Math.min(room, 860, width * 0.72)))
        radius: M3.Md.cornerXL
        color: M3.Md.surfaceContainerLow
        clip: true

        // Bounding box of all screens; `k` maps desktop pixels to the
        // picture. Fit is zoom 1 with no panning.
        readonly property var box: {
            let x0 = 0, y0 = 0, x1 = 1, y1 = 1, first = true
            for (const o of page.placed) {
                const r = page.rectOf(o)
                if (first) { x0 = r.x; y0 = r.y; x1 = r.x + r.w; y1 = r.y + r.h; first = false }
                else { x0 = Math.min(x0, r.x); y0 = Math.min(y0, r.y); x1 = Math.max(x1, r.x + r.w); y1 = Math.max(y1, r.y + r.h) }
            }
            return { x: x0, y: y0, w: Math.max(1, x1 - x0), h: Math.max(1, y1 - y0) }
        }
        // Room above for the hint, below for the toolbar.
        readonly property int topRoom: 48
        readonly property int bottomRoom: 88
        readonly property real fitK: Math.max(0.01, Math.min((width - 96) / box.w, (height - topRoom - bottomRoom) / box.h, 0.5))
        property real zoom: 1
        property real panX: 0
        property real panY: 0
        // Wheel, pinch and panning move the view at once; buttons animate it.
        property bool direct: false
        readonly property real k: fitK * zoom
        readonly property real ox: (width - box.w * k) / 2 - box.x * k + panX
        readonly property real oy: topRoom + (height - topRoom - bottomRoom - box.h * k) / 2 - box.y * k + panY
        Behavior on zoom { enabled: !desk.direct; NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
        Behavior on panX { enabled: !desk.direct; NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
        Behavior on panY { enabled: !desk.direct; NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }

        function fit() { zoom = 1; panX = 0; panY = 0 }
        // Zooms around a point of the picture, which stays where it is.
        function zoomAt(factor, px, py) {
            const next = Math.max(0.4, Math.min(3, zoom * factor))
            const r = next / zoom
            panX = px - width / 2 - (px - width / 2 - panX) * r
            panY = py - (height + topRoom - bottomRoom) / 2 - (py - (height + topRoom - bottomRoom) / 2 - panY) * r
            zoom = next
        }
        // One screen fills most of the desk, for fine adjustments.
        function focusOn(o) {
            if (!o) return
            const r = page.rectOf(o)
            const next = Math.max(1, Math.min(3, Math.min(width * 0.7 / r.w, (height - topRoom - bottomRoom) * 0.7 / r.h) / fitK))
            const k2 = fitK * next
            zoom = next
            panX = width / 2 - (r.x + r.w / 2) * k2 - ((width - box.w * k2) / 2 - box.x * k2)
            panY = topRoom + (height - topRoom - bottomRoom) / 2 - (r.y + r.h / 2) * k2 - (topRoom + (height - topRoom - bottomRoom - box.h * k2) / 2 - box.y * k2)
        }

        // Dotted canvas; the dots move with the view.
        Canvas {
            anchors.fill: parent
            readonly property real step: 32
            readonly property real offX: ((desk.ox % step) + step) % step
            readonly property real offY: ((desk.oy % step) + step) % step
            readonly property color dot: M3.Md.outlineVariant
            onOffXChanged: requestPaint()
            onOffYChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onDotChanged: requestPaint()
            onPaint: {
                const c = getContext("2d")
                c.reset()
                c.fillStyle = dot
                for (let x = offX; x < width; x += step)
                    for (let y = offY; y < height; y += step) { c.beginPath(); c.arc(x, y, 1.3, 0, 6.3); c.fill() }
            }
        }

        M3.Txt {
            visible: page.outputs.length === 0
            anchors.centerIn: parent
            role: "bodyLarge"
            text: Compositor.supported ? Lang.t("Looking for displays…") : Lang.t("No supported window manager is running.")
            color: M3.Md.surfaceVariantInk
        }

        // Empty canvas: drag to move the view, Ctrl + wheel or pinch to zoom.
        MouseArea {
            id: panner
            anchors.fill: parent
            property point last
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: mouse => { last = Qt.point(mouse.x, mouse.y); desk.direct = true }
            onReleased: desk.direct = false
            onCanceled: desk.direct = false
            onPositionChanged: mouse => {
                if (!pressed) return
                desk.panX += mouse.x - last.x
                desk.panY += mouse.y - last.y
                last = Qt.point(mouse.x, mouse.y)
            }
            onDoubleClicked: desk.fit()
            onWheel: wheel => {
                if (!(wheel.modifiers & Qt.ControlModifier)) { wheel.accepted = false; return }
                desk.direct = true
                desk.zoomAt(wheel.angleDelta.y > 0 ? 1.12 : 1 / 1.12, wheel.x, wheel.y)
                desk.direct = false
            }
        }
        PinchHandler {
            target: null
            property real base: 1
            onActiveChanged: { desk.direct = active; if (active) base = desk.zoom }
            onActiveScaleChanged: if (active) desk.zoomAt(base * activeScale / desk.zoom, centroid.position.x, centroid.position.y)
        }

        // The edge the dragged screen lines up with.
        Rectangle {
            readonly property var s: page.landing
            readonly property var o: s && s.line ? page.rectOf(page.byName(s.to)) : null
            readonly property bool vertical: !!s && (s.side === "above" || s.side === "below")
            readonly property real at: !o ? 0 : !vertical
                ? (s.line === "top" ? o.y : s.line === "bottom" ? o.y + o.h : o.y + o.h / 2)
                : (s.line === "left" ? o.x : s.line === "right" ? o.x + o.w : o.x + o.w / 2)
            visible: !!o
            z: 1
            x: vertical ? desk.ox + at * desk.k - 1 : 0
            y: vertical ? 0 : desk.oy + at * desk.k - 1
            width: vertical ? 2 : desk.width
            height: vertical ? desk.height : 2
            color: M3.Md.tertiary
        }
        // Where the screen lands when it is let go.
        Rectangle {
            visible: !!page.landing
            z: 2
            x: page.landing ? desk.ox + page.landing.x * desk.k + 3 : 0
            y: page.landing ? desk.oy + page.landing.y * desk.k + 3 : 0
            width: page.landing ? page.landing.w * desk.k - 6 : 0
            height: page.landing ? page.landing.h * desk.k - 6 : 0
            radius: M3.Md.cornerLI
            color: M3.Md.alpha(M3.Md.primary, 0.14)
            border.width: 3
            border.color: M3.Md.primary
            Behavior on x { NumberAnimation { duration: M3.Md.short3; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
            Behavior on y { NumberAnimation { duration: M3.Md.short3; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
        }
        // What the snap means, in words.
        Rectangle {
            z: 30
            visible: !!page.landing && page.landing.to !== ""
            readonly property real gx: page.landing ? desk.ox + page.landing.x * desk.k : 0
            readonly property real gy: page.landing ? desk.oy + page.landing.y * desk.k : 0
            readonly property real gw: page.landing ? page.landing.w * desk.k : 0
            readonly property real gh: page.landing ? page.landing.h * desk.k : 0
            x: Math.max(8, Math.min(desk.width - width - 8, gx + (gw - width) / 2))
            y: gy + gh + 12 + height < desk.height - desk.bottomRoom ? gy + gh + 12 : Math.max(8, gy - height - 12)
            width: snapRow.implicitWidth + 24
            height: 32
            radius: M3.Md.cornerS
            color: M3.Md.primary
            Row {
                id: snapRow
                anchors.centerIn: parent
                spacing: 6
                MIcon { icon: "push_pin"; size: 18; filled: true; color: M3.Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                M3.Txt { role: "labelLarge"; color: M3.Md.primaryInk; anchors.verticalCenter: parent.verticalCenter; text: page.snapWords(page.landing) }
            }
        }

        Repeater {
            model: page.placedNames.length > 0 ? page.placedNames.split("\n") : []

            M3.Interactive {
                id: screen
                required property int index
                readonly property string name: page.placedNames.split("\n")[index] ?? ""
                readonly property var modelData: page.byName(name)
                readonly property var r: page.rectOf(modelData)
                readonly property bool chosen: !!page.current && page.current.name === modelData.name
                readonly property bool held: grip.pressed && (Math.abs(dx) + Math.abs(dy) > 6)
                readonly property int number: page.outputs.findIndex(o => o.name === name) + 1
                property real dx: 0
                property real dy: 0

                x: desk.ox + r.x * desk.k + 3 + dx
                y: desk.oy + r.y * desk.k + 3 + dy
                width: Math.max(8, r.w * desk.k - 6)
                height: Math.max(8, r.h * desk.k - 6)
                z: grip.pressed ? 10 : chosen ? 5 : 3
                restRadius: M3.Md.cornerLI
                pressedRadius: M3.Md.cornerL
                color: chosen ? M3.Md.primaryContainer : M3.Md.surfaceContainerHighest
                ink: chosen ? M3.Md.primaryContainerInk : M3.Md.surfaceInk
                border.width: chosen ? 3 : 0
                border.color: M3.Md.primary
                opacity: held ? 0.85 : 1
                scale: held ? 1.03 : 1
                Behavior on scale { NumberAnimation { duration: M3.Md.short3 } }
                Behavior on x { enabled: !grip.pressed && !desk.direct; NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
                Behavior on y { enabled: !grip.pressed && !desk.direct; NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
                Keys.onLeftPressed: page.nudge(name, -1, 0)
                Keys.onRightPressed: page.nudge(name, 1, 0)
                Keys.onUpPressed: page.nudge(name, 0, -1)
                Keys.onDownPressed: page.nudge(name, 0, 1)
                onActiveFocusChanged: if (activeFocus) page.selected = name

                // The panel: the screen's wallpaper inset in the bezel.
                Rectangle {
                    id: panel
                    anchors.fill: parent
                    anchors.margins: 8
                    radius: M3.Md.cornerM
                    color: M3.Md.surfaceContainerHigh
                    layer.enabled: paper.status === Image.Ready
                    layer.effect: M3.RoundMask { radius: panel.radius }
                    Image {
                        id: paper
                        anchors.fill: parent
                        source: page.paperOf(screen.name)
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 480
                        asynchronous: true
                        opacity: screen.chosen ? 0.6 : 0.35
                    }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 4
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 48
                        height: 48
                        radius: screen.chosen ? M3.Md.cornerL : 24
                        color: screen.chosen ? M3.Md.primary : M3.Md.alpha(M3.Md.surface, 0.9)
                        Behavior on radius { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                        M3.Txt { anchors.centerIn: parent; role: "titleLarge"; emphasized: true; text: screen.number; color: screen.chosen ? M3.Md.primaryInk : M3.Md.surfaceInk }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: screen.height > 120
                        width: Math.min(info.width + 16, screen.width - 24)
                        height: info.height + 8
                        radius: M3.Md.cornerS
                        color: M3.Md.alpha(M3.Md.surface, 0.9)
                        Column {
                            id: info
                            anchors.centerIn: parent
                            M3.Txt { width: Math.min(implicitWidth, screen.width - 40); anchors.horizontalCenter: parent.horizontalCenter; role: "titleSmall"; elide: Text.ElideRight
                                text: page.shortName(screen.modelData) + (page.several && page.mainName === screen.name ? "  ★" : "") }
                            M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; color: M3.Md.surfaceVariantInk; visible: screen.width > 120
                                text: screen.held && page.landing ? page.landing.x + ", " + page.landing.y : page.resolutionOf(screen.modelData.mode).replace("x", " × ") }
                        }
                    }
                }
                // The pen's screen, no bar.
                Row {
                    anchors { top: parent.top; right: parent.right; margins: 12 }
                    spacing: 4
                    Repeater {
                        model: [
                            { on: Config.tabletScreen === screen.name, icon: "stylus" },
                            { on: Config.barHidden.includes(screen.name), icon: "toolbar" }
                        ].filter(b => b.on)
                        Rectangle {
                            required property var modelData
                            width: 26
                            height: 26
                            radius: 13
                            color: M3.Md.alpha(M3.Md.surface, 0.9)
                            MIcon { anchors.centerIn: parent; icon: parent.modelData.icon; filled: true; size: 15; color: M3.Md.surfaceVariantInk }
                        }
                    }
                }

                // Grab anywhere on the screen.
                MouseArea {
                    id: grip
                    anchors.fill: parent
                    enabled: !page.pending || !!page.pending.layout
                    cursorShape: page.several ? (screen.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.PointingHandCursor
                    preventStealing: true
                    property point start
                    onPressed: mouse => {
                        screen.keyboardFocus = false
                        screen.forceActiveFocus(Qt.MouseFocusReason)
                        page.selected = screen.name
                        start = mapToItem(desk, mouse.x, mouse.y)
                    }
                    onPositionChanged: mouse => {
                        if (!pressed || !page.several) return
                        const now = mapToItem(desk, mouse.x, mouse.y)
                        screen.dx = now.x - start.x
                        screen.dy = now.y - start.y
                        if (screen.held) page.preview(screen.name, screen.r.x + screen.dx / desk.k, screen.r.y + screen.dy / desk.k)
                    }
                    onReleased: {
                        const moved = screen.held
                        const x = screen.r.x + screen.dx / desk.k, y = screen.r.y + screen.dy / desk.k
                        screen.dx = 0
                        screen.dy = 0
                        page.preview("", 0, 0)
                        if (moved && page.several) page.place(screen.name, x, y)
                    }
                    onCanceled: { screen.dx = 0; screen.dy = 0; page.preview("", 0, 0) }
                    onDoubleClicked: desk.focusOn(screen.modelData)
                }
            }
        }

        M3.Txt {
            z: 40
            visible: page.outputs.length > 0
            anchors { left: parent.left; leftMargin: 20; right: parent.right; rightMargin: 20; top: parent.top; topMargin: 16 }
            elide: Text.ElideRight
            role: "bodySmall"
            color: M3.Md.surfaceVariantInk
            text: page.placed.length > 1 ? Lang.t("Drag to move · arrow keys nudge · Ctrl + wheel zooms")
                : (page.several ? Lang.t("Only this screen carries the desktop. The others are listed below.") : Lang.t("One screen connected."))
        }

        // Floating toolbar: zoom and fit.
        Rectangle {
            z: 40
            visible: page.placed.length > 0
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 }
            width: tools.implicitWidth + 16
            height: 56
            radius: 28
            color: M3.Md.surfaceContainerHigh
            Row {
                id: tools
                anchors.centerIn: parent
                spacing: 4
                M3.IconButton { icon: "zoom_out"; tip: Lang.t("Zoom out"); onClicked: desk.zoomAt(1 / 1.2, desk.width / 2, (desk.height + desk.topRoom - desk.bottomRoom) / 2) }
                M3.Txt { width: 56; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; font.features: { "tnum": 1 }; text: Math.round(desk.zoom * 100) + " %" }
                M3.IconButton { icon: "zoom_in"; tip: Lang.t("Zoom in"); onClicked: desk.zoomAt(1.2, desk.width / 2, (desk.height + desk.topRoom - desk.bottomRoom) / 2) }
                Rectangle { width: 1; height: 24; color: M3.Md.outlineVariant; anchors.verticalCenter: parent.verticalCenter }
                M3.Button { variant: "text"; icon: "fit_screen"; text: Lang.t("Fit layout"); anchors.verticalCenter: parent.verticalCenter; onClicked: desk.fit() }
            }
        }
    }

        // Extend / duplicate / only one: one connected group under the desk.
        Rectangle {
            visible: page.several
            Layout.fillWidth: true
            implicitHeight: 64
            radius: M3.Md.cornerFull
            color: M3.Md.surfaceContainerHigh
            Row {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 4
                id: layoutRow
                // With three or more screens the "only one" choices share a menu.
                readonly property bool many: page.outputs.length > 2
                readonly property var tiles: many ? page.layouts.filter(l => !l.value.startsWith("only:")) : page.layouts
                readonly property real menuWidth: many ? Math.min(300, width * 0.36) : 0
                Repeater {
                    model: layoutRow.tiles
                    Pressable {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool current: page.layout === modelData.value
                        // Hints only where they fit; the names come first.
                        readonly property bool roomy: width > 200
                        width: (parent.width - layoutRow.menuWidth - 4 * (layoutRow.tiles.length - (layoutRow.many ? 0 : 1))) / layoutRow.tiles.length
                        height: parent.height
                        enabledInput: !page.pending
                        label: modelData.label
                        color: current ? M3.Md.primary : "transparent"
                        tint: current ? M3.Md.primaryInk : M3.Md.surfaceInk
                        restRadius: current ? Theme.cornerFull : Theme.cornerM
                        pressedRadius: Theme.cornerS
                        Behavior on color { Tint {} }
                        onClicked: if (!current) page.setLayout(modelData.value)

                        Row {
                            anchors.centerIn: parent
                            spacing: 8
                            MIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: tile.modelData.icon
                                filled: tile.current
                                size: 22
                                color: tile.current ? M3.Md.primaryInk : M3.Md.primary
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Label {
                                    width: Math.min(implicitWidth, tile.width - 50)
                                    text: tile.modelData.label
                                    elide: Text.ElideRight
                                    font.weight: Font.Bold
                                    color: tile.current ? M3.Md.primaryInk : M3.Md.surfaceInk
                                }
                                Label {
                                    visible: tile.roomy
                                    width: Math.min(implicitWidth, tile.width - 50)
                                    text: tile.modelData.hint
                                    elide: Text.ElideRight
                                    font.pixelSize: Theme.textLabelS
                                    color: tile.current ? M3.Md.primaryInk : M3.Md.surfaceVariantInk
                                    opacity: 0.9
                                }
                            }
                        }
                    }
                }
                Dropdown {
                    visible: layoutRow.many
                    width: layoutRow.menuWidth
                    height: parent.height
                    enabled: !page.pending
                    color: page.layout.startsWith("only:") ? M3.Md.primaryContainer : "transparent"
                    value: page.layout.startsWith("only:") ? page.layout : ""
                    options: [{ value: "", label: Lang.t("Only one screen…") }].concat(page.layouts.filter(l => l.value.startsWith("only:"))
                        .map(l => { const o = page.byName(l.value.slice(5)); return { value: l.value, label: Lang.t("Only %1", page.isLaptop(o) ? Lang.t("laptop") : (page.modelOf(o) || o.name)) } }))
                    onPicked: v => { if (v && v !== page.layout) page.setLayout(v) }
                }
            }
        }
    }


        // ---- the selected screen: the pane beside the desk ----------------------------------
        ColumnLayout {
            id: group
            visible: !!page.current
            Layout.preferredWidth: split.columns === 2 ? 380 : -1
            Layout.fillWidth: split.columns === 1
            Layout.alignment: Qt.AlignTop
            spacing: 20

            readonly property var output: page.current ?? ({ name: "", mode: "0x0@0", scale: 1, modes: [], mirror: false, transform: 0, hdr: false, hdrCapable: false })
            // What is selected; follows the screen until changed.
            property string resolution: page.resolutionOf(output.mode)
            property real rate: page.rateOf(output.mode)
            property real zoom: output.scale
            property int turn: output.transform ?? 0
            property bool hdr: !!output.hdr
            function reset() {
                resolution = Qt.binding(() => page.resolutionOf(output.mode))
                rate = Qt.binding(() => page.rateOf(output.mode))
                zoom = Qt.binding(() => output.scale)
                turn = Qt.binding(() => output.transform ?? 0)
                hdr = Qt.binding(() => !!output.hdr)
            }
            // Only a different screen, or a mode that really changed, resets the
            // choices. A mere new look at the screens leaves your choice alone.
            readonly property string shape: output.name + "|" + output.mode + "|" + output.scale + "|" + output.transform + "|" + output.hdr
            onShapeChanged: reset()

            readonly property var resolutions: {
                const seen = []
                for (const m of output.modes) {
                    const r = page.resolutionOf(m)
                    if (!seen.includes(r)) seen.push(r)
                }
                return seen.sort((a, b) => parseInt(b) - parseInt(a) || parseInt(b.split("x")[1]) - parseInt(a.split("x")[1])).slice(0, 12)
            }
            readonly property var rates: {
                const seen = [], out = []
                for (const m of output.modes.filter(m => page.resolutionOf(m) === resolution).sort((a, b) => page.rateOf(b) - page.rateOf(a))) {
                    const hz = Math.round(page.rateOf(m))
                    if (!seen.includes(hz)) { seen.push(hz); out.push(m) }
                }
                return out
            }
            readonly property string mode: {
                const exact = rates.find(m => Math.abs(page.rateOf(m) - rate) < 0.6)
                return exact ?? rates[0] ?? output.mode
            }
            // Scales that give a whole number of pixels at this resolution.
            readonly property var scales: {
                const w = parseInt(resolution), h = parseInt(resolution.split("x")[1])
                const ok = [1, 1.25, 4 / 3, 1.5, 1.6, 5 / 3, 1.75, 2, 2.5, 3].filter(s =>
                    Math.abs(w / s - Math.round(w / s)) < 0.01 && Math.abs(h / s - Math.round(h / s)) < 0.01 && w / s >= 960)
                if (!ok.some(s => Math.abs(s - output.scale) < 0.01)) ok.push(output.scale)
                return ok.sort((a, b) => a - b)
            }
            readonly property bool hdrChanged: output.hdrCapable === true && hdr !== !!output.hdr
            readonly property bool dirty: mode !== output.mode || Math.abs(zoom - output.scale) > 0.01
                || turn !== (output.transform ?? 0) || hdrChanged
            readonly property int number: page.outputs.findIndex(o => o.name === output.name) + 1
            readonly property bool isMain: page.mainName === output.name

            // Which screen: its number, name and what it shows.
            RowLayout {
                Layout.fillWidth: true
                spacing: 16
                Rectangle {
                    implicitWidth: 56
                    implicitHeight: 56
                    radius: M3.Md.cornerL
                    color: M3.Md.primary
                    M3.Txt { anchors.centerIn: parent; role: "headlineSmall"; emphasized: true; text: group.number; color: M3.Md.primaryInk }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    M3.Txt { Layout.fillWidth: true; role: "headlineSmall"; text: page.shortName(group.output); elide: Text.ElideRight }
                    M3.Txt { Layout.fillWidth: true; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; elide: Text.ElideRight
                        text: group.output.name + "  ·  " + (page.stateOf(group.output) === "off" ? Lang.t("Switched off")
                            : page.stateOf(group.output) === "mirror" ? Lang.t("Shows the same picture") : page.facts(group.output)) }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                M3.Txt { Layout.leftMargin: 4; role: "titleSmall"; text: Lang.t("Orientation"); color: M3.Md.primary }
                M3.Segmented {
                    Layout.fillWidth: true
                    fill: true
                    value: group.turn
                    options: [{ id: 0, label: Lang.t("Landscape"), icon: "crop_landscape" }, { id: 1, label: Lang.t("Portrait"), icon: "crop_portrait" },
                        { id: 2, label: "180°" }, { id: 3, label: "270°" }]
                    onPicked: id => group.turn = id
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                M3.Txt { Layout.leftMargin: 4; role: "titleSmall"; text: Lang.t("Scale"); color: M3.Md.primary }
                M3.Segmented {
                    visible: group.scales.length <= 4
                    Layout.fillWidth: true
                    fill: true
                    value: group.scales.find(s => Math.abs(s - group.zoom) < 0.01) ?? -1
                    options: group.scales.map(s => ({ id: s, label: Math.round(s * 100) + " %" }))
                    onPicked: id => group.zoom = id
                }
                Flow {
                    visible: group.scales.length > 4
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: group.scales.length > 4 ? group.scales : []
                        M3.Chip {
                            required property real modelData
                            text: Math.round(modelData * 100) + " %"
                            selected: Math.abs(modelData - group.zoom) < 0.01
                            onClicked: group.zoom = modelData
                        }
                    }
                }
                M3.Txt { Layout.fillWidth: true; Layout.leftMargin: 4; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("How large apps and text appear. Voidline's own size is under Windows & bar.") }
            }

            ColumnLayout {
                visible: page.placed.length > 1 && page.placed.some(o => o.name === group.output.name)
                Layout.fillWidth: true
                spacing: 8
                readonly property bool side: page.sideways(group.output.name)
                M3.Txt { Layout.leftMargin: 4; role: "titleSmall"; text: Lang.t("Line up with the neighbour's edge"); color: M3.Md.primary }
                Row {
                    spacing: 8
                    M3.Button { variant: "outlined"; enabled: !page.pending || !!page.pending.layout; icon: parent.parent.side ? "vertical_align_top" : "align_horizontal_left"; text: Lang.t("Beginning"); onClicked: page.align(group.output.name, "start") }
                    M3.Button { variant: "outlined"; enabled: !page.pending || !!page.pending.layout; icon: parent.parent.side ? "vertical_align_center" : "align_horizontal_center"; text: Lang.t("Middle"); onClicked: page.align(group.output.name, "middle") }
                    M3.Button { variant: "outlined"; enabled: !page.pending || !!page.pending.layout; icon: parent.parent.side ? "vertical_align_bottom" : "align_horizontal_right"; text: Lang.t("End"); onClicked: page.align(group.output.name, "end") }
                }
            }

            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    visible: Quickshell.screens.length > 1 && Quickshell.screens.some(s => s.name === group.output.name)
                    width: parent?.width ?? 0
                    icon: "star"; accent: 3; lobes: 8
                    headline: Lang.t("Main screen")
                    supporting: Lang.t("Notifications appear here")
                    toggle: true; checked: group.isMain
                    onClicked: if (!group.isMain) Config.mainScreen = group.output.name
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "aspect_ratio"; accent: 1; lobes: 4
                    headline: Lang.t("Resolution")
                    trailing: Component {
                        Dropdown {
                            width: 150
                            value: group.resolution
                            options: group.resolutions.map(r => ({ value: r, label: r.replace("x", " × ") }))
                            onPicked: v => group.resolution = v
                        }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "speed"; accent: 2; lobes: 5
                    headline: Lang.t("Refresh rate")
                    trailing: Component {
                        Dropdown {
                            width: 150
                            value: page.rateOf(group.mode)
                            options: group.rates.map(m => ({ value: page.rateOf(m), label: Math.round(page.rateOf(m)) + " Hz" }))
                            onPicked: v => group.rate = v
                        }
                    }
                }
                M3.ListItem {
                    visible: group.output.hdrCapable === true
                    width: parent?.width ?? 0
                    icon: "hdr_on"; accent: 1; lobes: 0
                    headline: Lang.t("HDR")
                    supporting: Lang.t("Brighter highlights and deeper colours in HDR videos and games. Normal pictures may look a little paler.")
                    toggle: true; checked: group.hdr
                    onClicked: group.hdr = !group.hdr
                }
                M3.ListItem {
                    visible: page.several
                    width: parent?.width ?? 0
                    icon: "tv_options_input_settings"; accent: 3; lobes: 5
                    headline: Lang.t("Use this screen")
                    trailing: Component {
                        Dropdown {
                            width: 150
                            enabledInput: !page.pending
                            value: page.stateOf(group.output)
                            options: [{ value: "on", label: Lang.t("On") }, { value: "mirror", label: Lang.t("Same picture") }, { value: "off", label: Lang.t("Off") }]
                            onPicked: v => page.setState(group.output.name, v)
                        }
                    }
                }
                M3.ListItem {
                    visible: Quickshell.screens.length > 1 && Quickshell.screens.some(s => s.name === group.output.name)
                    width: parent?.width ?? 0
                    icon: "toolbar"; accent: 4; lobes: 4
                    // At least one screen keeps its bar.
                    readonly property bool shown: !Config.barHidden.includes(group.output.name)
                    readonly property bool lastBar: Quickshell.screens.filter(s => !Config.barHidden.includes(s.name)).length <= 1
                    headline: Lang.t("Bar on this screen")
                    supporting: Lang.t("Turn off for a pen display or a screen for games and videos.")
                    toggle: true; checked: shown
                    onClicked: {
                        if (shown && lastBar) return
                        Config.barHidden = shown ? Config.barHidden.concat([group.output.name]) : Config.barHidden.filter(n => n !== group.output.name)
                    }
                }
            }

            // Apply: asks to be kept, otherwise it goes back after 15 seconds.
            RowLayout {
                visible: group.dirty
                Layout.fillWidth: true
                spacing: 8
                M3.Txt { Layout.fillWidth: true; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("You will be asked to confirm; otherwise it reverts after 15 seconds.") }
                M3.Button { variant: "tonal"; icon: "undo"; text: Lang.t("Reset"); enabled: !page.pending; onClicked: group.reset() }
                M3.Button {
                    variant: "filled"
                    icon: "check"
                    text: Lang.t("Apply")
                    enabled: !page.pending
                    onClicked: {
                        const saved = page.savedOf(group.output.name)
                        const colour = group.hdrChanged ? (group.hdr ? "hdr" : "sdr") : (saved ? saved.hdr : "")
                        page.apply(group.output, group.mode, Math.round(group.zoom * 1000000) / 1000000, group.turn, colour)
                    }
                }
            }
        }
    }

    // A row with a name, its value and a slider, inside a list group.
    component SliderRow: Rectangle {
        id: sr
        property bool first: false
        property bool last: false
        property string headline: ""
        property string supporting: ""
        property real from: 0
        property real to: 100
        property real value: 0
        signal changed(real value)
        width: parent?.width ?? 0
        height: 64
        topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS
        topRightRadius: topLeftRadius
        bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS
        bottomRightRadius: bottomLeftRadius
        color: M3.Md.surfaceContainer
        Column {
            id: srName
            x: 16
            width: Math.min(260, parent.width * 0.4)
            anchors.verticalCenter: parent.verticalCenter
            M3.Txt { width: parent.width; role: "bodyLarge"; elide: Text.ElideRight; text: sr.headline }
            M3.Txt { width: parent.width; visible: text !== ""; role: "bodySmall"; color: M3.Md.surfaceVariantInk; elide: Text.ElideRight; text: sr.supporting }
        }
        M3.Slider {
            x: srName.x + srName.width + 16
            width: parent.width - x - 76
            anchors.verticalCenter: parent.verticalCenter
            trackHeight: 28
            value: (sr.value - sr.from) / (sr.to - sr.from)
            labelOf: v => Math.round(sr.from + v * (sr.to - sr.from)) + " %"
            onMoved: v => sr.changed(Math.round(sr.from + v * (sr.to - sr.from)))
        }
        M3.Txt { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: M3.Md.primary; text: Math.round(sr.value) + " %" }
    }

    // ---- brightness -----------------------------------------------------------------
    M3.ListGroup {
        visible: Brightness.available || Brightness.externals.length > 0 || page.cabled
        Layout.fillWidth: true
        title: Lang.t("Brightness")
        SliderRow {
            visible: Brightness.available
            headline: Lang.t("Laptop screen")
            from: 2
            value: Math.round(Brightness.value * 100)
            onChanged: v => Brightness.set(v / 100)
        }
        Repeater {
            model: Brightness.externals
            SliderRow {
                required property var modelData
                headline: modelData.name
                supporting: modelData.connector
                value: Math.round(Brightness.levelOf(modelData.bus) * 100)
                onChanged: v => Brightness.setExternal(modelData.bus, v / 100)
            }
        }
        // A monitor on a cable, but no way to reach its brightness yet.
        M3.ListItem {
            visible: page.cabled && Brightness.externals.length === 0
            width: parent?.width ?? 0
            icon: "desktop_windows"; accent: 5; lobes: 4
            headline: Lang.t("Monitors on a cable")
            supporting: Brightness.looking ? Lang.t("Asking the monitors…")
                : (Brightness.ddcProblem === "missing" ? Lang.t("Install the package ddcutil to change their brightness from here.")
                    : (Brightness.ddcProblem === "blocked" ? Lang.t("ddcutil is installed, but the monitors cannot be reached yet. Restart the computer once.")
                        : Lang.t("This monitor does not let its brightness be changed over the cable (DDC/CI). Look for the setting in the monitor's own menu.")))
            trailing: Component {
                M3.Button {
                    variant: Brightness.ddcProblem === "missing" ? "filled" : "tonal"
                    text: Brightness.ddcProblem === "missing" ? Lang.t("Install") : Lang.t("Look again")
                    onClicked: Brightness.ddcProblem === "missing" ? Shell.findApp("ddcutil") : Brightness.rescan()
                }
            }
        }
    }
    // Screens other than the laptop's own panel.
    readonly property bool cabled: page.outputs.some(o => !/^(eDP|LVDS|DSI)/.test(o.name))
    M3.ListGroup {
        visible: Compositor.name === "hyprland"
        Layout.fillWidth: true
        title: Lang.t("Adaptive sync")
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "autorenew"; accent: 1; lobes: 0
            headline: Lang.t("Variable refresh rate (FreeSync / G-Sync)")
            supporting: Lang.t("The screen follows the game's frame rate (FreeSync / G-Sync).")
            toggle: true; checked: Config.hyprland.vrr
            onClicked: Config.hyprland.vrr = !Config.hyprland.vrr
        }
    }
}
