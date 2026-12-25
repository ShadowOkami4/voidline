import QtQuick
import qs.core

// Monitor arrangement editor. Monitors are large cards, grabbed anywhere.
// While one is dragged, a ghost shows where it will snap (always touching a
// neighbour, never overlapping), a guide line shows which edges line up and
// a label says it in words. Ctrl + wheel zooms at the pointer, dragging the
// empty canvas pans, fit() frames everything again.
Rectangle {
    id: a
    property real zoom: 1
    property real panX: 0
    property real panY: 0
    property int dragging: -1
    property point proposed: Qt.point(0, 0)
    property var snap: null
    property point pointer: Qt.point(-100, -100)     // drawn pointer for the demo
    property bool showPointer: false
    property bool pointerDown: false
    property bool wheeling: false
    property bool panning: false

    radius: Md.cornerXL
    color: Md.surfaceContainerLow
    clip: true

    readonly property var sizes: Proto.monitors.map(m => Proto.size(m))
    readonly property var bounds: {
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        Proto.monitors.forEach((m, i) => { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + sizes[i].w); y1 = Math.max(y1, m.y + sizes[i].h) })
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }
    readonly property real fitK: Math.min((width - 96) / bounds.w, (height - 160) / bounds.h)
    readonly property real k: fitK * zoom
    property var frozen: null
    readonly property var view: frozen ?? bounds
    readonly property real ox: (width - view.w * k) / 2 - view.x * k + panX
    readonly property real oy: (height - 64 - view.h * k) / 2 - view.y * k + panY
    Behavior on zoom { enabled: !a.wheeling; NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    Behavior on panX { enabled: !a.panning; NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    Behavior on panY { enabled: !a.panning; NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    function fit() { zoom = 1; panX = 0; panY = 0 }
    function zoomBy(f) { zoom = Math.max(0.4, Math.min(3, zoom * f)) }

    // ---- snapping -------------------------------------------------------------------
    function overlaps(i, x, y) {
        const s = sizes[i]
        return Proto.monitors.some((m, j) => j !== i && x < m.x + sizes[j].w - 0.5 && x + s.w > m.x + 0.5 && y < m.y + sizes[j].h - 0.5 && y + s.h > m.y + 0.5)
    }
    function snapFor(i, px, py) {
        const s = sizes[i], pull = 28 / k
        let best = null
        Proto.monitors.forEach((o, j) => {
            if (j === i) return
            const os = sizes[j], tries = []
            const ys = [o.y, o.y + (os.h - s.h) / 2, o.y + os.h - s.h]
            const xs = [o.x, o.x + (os.w - s.w) / 2, o.x + os.w - s.w]
            for (const x of [o.x + os.w, o.x - s.w]) {
                let y = Math.max(o.y - s.h + 40, Math.min(o.y + os.h - 40, py)), line = null
                ys.forEach((c, n) => { if (Math.abs(c - y) < pull && (!line || Math.abs(c - py) < Math.abs(line.at - py))) line = { at: c, kind: ["top", "middle", "bottom"][n] } })
                if (line) y = line.at
                tries.push({ x: x, y: y, side: x > o.x ? "right" : "left", line: line, to: j })
            }
            for (const y of [o.y + os.h, o.y - s.h]) {
                let x = Math.max(o.x - s.w + 40, Math.min(o.x + os.w - 40, px)), line = null
                xs.forEach((c, n) => { if (Math.abs(c - x) < pull && (!line || Math.abs(c - px) < Math.abs(line.at - px))) line = { at: c, kind: ["left", "center", "right"][n] } })
                if (line) x = line.at
                tries.push({ x: x, y: y, side: y > o.y ? "below" : "above", line: line, to: j })
            }
            for (const t of tries) {
                t.x = Math.round(t.x); t.y = Math.round(t.y)
                if (overlaps(i, t.x, t.y)) continue
                t.d = Math.hypot(t.x - px, t.y - py)
                if (!best || t.d < best.d) best = t
            }
        })
        return best
    }
    function place(i, x, y) { const s = snapFor(i, x, y); if (s) { Proto.update(i, { x: s.x, y: s.y }); normalise() } }
    function normalise() {
        const p = Proto.monitors.find(m => m.primary)
        if (!p || (p.x === 0 && p.y === 0)) return
        const dx = p.x, dy = p.y
        Proto.monitors = Proto.monitors.map(m => Object.assign({}, m, { x: m.x - dx, y: m.y - dy }))
    }
    function nudge(i, dx, dy) {
        const m = Proto.monitors[i]
        for (let step = 60; step < 6000; step *= 1.6) {
            const s = snapFor(i, m.x + dx * step, m.y + dy * step)
            if (s && (s.x !== m.x || s.y !== m.y) && Math.sign(s.x - m.x) !== -dx && Math.sign(s.y - m.y) !== -dy) { Proto.update(i, { x: s.x, y: s.y }); normalise(); return }
        }
    }
    function align(kind) {
        const i = Proto.selected, m = Proto.monitors[i], s = sizes[i]
        let best = -1, bd = 1e12
        Proto.monitors.forEach((o, j) => { if (j === i) return; const d = Math.hypot(o.x + sizes[j].w / 2 - m.x - s.w / 2, o.y + sizes[j].h / 2 - m.y - s.h / 2); if (d < bd) { bd = d; best = j } })
        if (best < 0) return
        const o = Proto.monitors[best], os = sizes[best]
        const sideways = m.x >= o.x + os.w - 1 || m.x + s.w <= o.x + 1
        let x = m.x, y = m.y
        if (sideways) y = kind === "start" ? o.y : kind === "middle" ? o.y + (os.h - s.h) / 2 : o.y + os.h - s.h
        else x = kind === "start" ? o.x : kind === "middle" ? o.x + (os.w - s.w) / 2 : o.x + os.w - s.w
        if (!overlaps(i, Math.round(x), Math.round(y))) { Proto.update(i, { x: Math.round(x), y: Math.round(y) }); normalise() }
    }
    function begin(i) { frozen = bounds; dragging = i; Proto.selected = i; proposed = Qt.point(Proto.monitors[i].x, Proto.monitors[i].y); snap = null }
    function moveTo(i, x, y) { proposed = Qt.point(x, y); snap = snapFor(i, x, y) }
    function end() {
        if (dragging < 0) return
        if (snap) Proto.update(dragging, { x: snap.x, y: snap.y })
        dragging = -1; snap = null; frozen = null
        normalise()
    }

    // ---- canvas -------------------------------------------------------------------------
    Canvas {
        anchors.fill: parent
        property real step: 32
        property real offX: a.ox % step
        property real offY: a.oy % step
        property color dot: Md.outlineVariant
        onOffXChanged: requestPaint(); onOffYChanged: requestPaint(); onWidthChanged: requestPaint(); onHeightChanged: requestPaint(); onDotChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset(); c.fillStyle = dot
            for (let x = offX; x < width; x += step) for (let y = offY; y < height; y += step) { c.beginPath(); c.arc(x, y, 1.3, 0, 6.3); c.fill() }
        }
    }
    MouseArea {
        anchors.fill: parent
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property point last
        onPressed: e => { last = Qt.point(e.x, e.y); a.panning = true }
        onReleased: a.panning = false
        onPositionChanged: e => { a.panX += e.x - last.x; a.panY += e.y - last.y; last = Qt.point(e.x, e.y) }
        onWheel: e => {
            if (!(e.modifiers & Qt.ControlModifier)) { e.accepted = false; return }
            const before = a.zoom
            a.wheeling = true
            a.zoomBy(e.angleDelta.y > 0 ? 1.12 : 1 / 1.12)
            const r = a.zoom / before
            a.panX = e.x - a.width / 2 - (e.x - a.width / 2 - a.panX) * r
            a.panY = e.y - (a.height - 64) / 2 - (e.y - (a.height - 64) / 2 - a.panY) * r
            a.wheeling = false
        }
    }

    // Guide line of the snap.
    Repeater {
        model: a.snap && a.snap.line ? 1 : 0
        Rectangle {
            readonly property var o: Proto.monitors[a.snap.to]
            readonly property var os: a.sizes[a.snap.to]
            readonly property bool vertical: a.snap.side === "above" || a.snap.side === "below"
            readonly property real at: !vertical
                ? (a.snap.line.kind === "top" ? o.y : a.snap.line.kind === "bottom" ? o.y + os.h : o.y + os.h / 2)
                : (a.snap.line.kind === "left" ? o.x : a.snap.line.kind === "right" ? o.x + os.w : o.x + os.w / 2)
            x: vertical ? a.ox + at * a.k - 1 : 0
            y: vertical ? 0 : a.oy + at * a.k - 1
            width: vertical ? 2 : a.width
            height: vertical ? a.height : 2
            color: Md.tertiary
            z: 1
        }
    }
    // Snap ghost.
    Rectangle {
        visible: a.dragging >= 0 && !!a.snap
        z: 2
        x: a.snap ? a.ox + a.snap.x * a.k + 3 : 0
        y: a.snap ? a.oy + a.snap.y * a.k + 3 : 0
        width: a.dragging >= 0 ? a.sizes[a.dragging].w * a.k - 6 : 0
        height: a.dragging >= 0 ? a.sizes[a.dragging].h * a.k - 6 : 0
        radius: Md.cornerLI
        color: Md.alpha(Md.primary, 0.14)
        border.width: 3
        border.color: Md.primary
        Behavior on x { NumberAnimation { duration: Md.short3; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
        Behavior on y { NumberAnimation { duration: Md.short3; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    }
    // What the snap means, in words.
    Rectangle {
        z: 30
        visible: a.dragging >= 0 && !!a.snap
        readonly property real gx: a.snap ? a.ox + a.snap.x * a.k : 0
        readonly property real gy: a.snap ? a.oy + a.snap.y * a.k : 0
        readonly property real gw: a.dragging >= 0 ? a.sizes[a.dragging].w * a.k : 0
        readonly property real gh: a.dragging >= 0 ? a.sizes[a.dragging].h * a.k : 0
        x: Math.max(8, Math.min(a.width - width - 8, gx + (gw - width) / 2))
        y: gy + gh + 12 + height < a.height - 72 ? gy + gh + 12 : Math.max(8, gy - height - 12)
        width: snapRow.implicitWidth + 24; height: 32; radius: Md.cornerS
        color: Md.primary
        Row {
            id: snapRow
            anchors.centerIn: parent
            spacing: 6
            Icon { name: "push_pin"; size: 18; filled: true; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
            Txt { role: "labelLarge"; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter
                text: a.snap ? "Rastet ein · " + ({ right: "rechts von ", left: "links von ", above: "über ", below: "unter " })[a.snap.side] + Proto.monitors[a.snap.to].name + (a.snap.line ? " · " + ({ top: "oben bündig", middle: "mittig", bottom: "unten bündig", left: "links bündig", center: "mittig", right: "rechts bündig" })[a.snap.line.kind] : "") : "" }
        }
    }

    Repeater {
        model: Proto.monitors.length
        Interactive {
            id: mon
            required property int index
            readonly property var m: Proto.monitors[index]
            readonly property var s: a.sizes[index]
            readonly property bool chosen: Proto.selected === index
            readonly property bool held: a.dragging === index
            readonly property point at: held ? a.proposed : Qt.point(m.x, m.y)
            x: a.ox + at.x * a.k + 3
            y: a.oy + at.y * a.k + 3
            width: s.w * a.k - 6
            height: s.h * a.k - 6
            z: held ? 10 : chosen ? 5 : 3
            restRadius: Md.cornerLI
            pressedRadius: Md.cornerL
            color: chosen ? Md.primaryContainer : Md.surfaceContainerHighest
            ink: chosen ? Md.primaryContainerInk : Md.surfaceInk
            border.width: chosen ? 3 : 0
            border.color: Md.primary
            opacity: held ? 0.85 : 1
            scale: held ? 1.03 : 1
            Behavior on scale { NumberAnimation { duration: Md.short3 } }
            Behavior on x { enabled: !mon.held && !a.wheeling && !a.panning; NumberAnimation { duration: Md.medium4; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Behavior on y { enabled: !mon.held && !a.wheeling && !a.panning; NumberAnimation { duration: Md.medium4; easing.type: Easing.OutBack; easing.overshoot: 1.2 } }
            Keys.onLeftPressed: a.nudge(index, -1, 0)
            Keys.onRightPressed: a.nudge(index, 1, 0)
            Keys.onUpPressed: a.nudge(index, 0, -1)
            Keys.onDownPressed: a.nudge(index, 0, 1)
            onActiveFocusChanged: if (activeFocus) Proto.selected = index
            cursorShape: held ? Qt.ClosedHandCursor : Qt.OpenHandCursor

            Rectangle {   // the panel: wallpaper inset in the bezel
                anchors.fill: parent; anchors.margins: 8
                id: panel
                radius: Md.cornerM
                color: Md.surfaceContainerHigh
                layer.enabled: true
                layer.effect: RoundMask { radius: panel.radius }
                Image {
                    anchors.fill: parent
                    source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""
                    fillMode: Image.PreserveAspectCrop
                    sourceSize.width: 480
                    asynchronous: true
                    opacity: mon.chosen ? 0.6 : 0.35
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 4
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 48; height: 48; radius: mon.chosen ? Md.cornerL : 24
                    color: mon.chosen ? Md.primary : Md.alpha(Md.surface, 0.9)
                    Behavior on radius { NumberAnimation { duration: Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                    Txt { anchors.centerIn: parent; role: "titleLarge"; emphasized: true; text: mon.index + 1; color: mon.chosen ? Md.primaryInk : Md.surfaceInk }
                }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: mon.height > 120
                    width: info.width + 16; height: info.height + 8; radius: Md.cornerS
                    color: Md.alpha(Md.surface, 0.9)
                    Column {
                        id: info
                        anchors.centerIn: parent
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleSmall"; text: mon.m.name + (mon.m.primary ? "  ★" : "") }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; color: Md.surfaceVariantInk; text: mon.s.w + " × " + mon.s.h; visible: mon.width > 120 }
                    }
                }
            }
            MouseArea {   // grab anywhere on the monitor
                anchors.fill: parent
                cursorShape: mon.held ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                preventStealing: true
                property point grab
                onPressed: e => { mon.keyboardFocus = false; mon.forceActiveFocus(Qt.MouseFocusReason); grab = Qt.point(e.x, e.y); a.begin(mon.index) }
                onPositionChanged: e => {
                    if (!pressed) return
                    const p = mapToItem(a, e.x, e.y)
                    a.moveTo(mon.index, (p.x - grab.x - 3 - a.ox) / a.k, (p.y - grab.y - 3 - a.oy) / a.k)
                }
                onReleased: a.end()
                onCanceled: a.end()
            }
        }
    }

    // Floating toolbar (Expressive): zoom and fit.
    Rectangle {
        z: 40
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 }
        width: tools.implicitWidth + 16; height: 56; radius: 28
        color: Md.surfaceContainerHigh
        Row {
            id: tools
            anchors.centerIn: parent
            spacing: 4
            IconButton { icon: "zoom_out"; tip: "Verkleinern"; onClicked: a.zoomBy(1 / 1.2) }
            Txt { width: 56; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: Math.round(a.zoom * 100) + " %" }
            IconButton { icon: "zoom_in"; tip: "Vergrößern"; onClicked: a.zoomBy(1.2) }
            Rectangle { width: 1; height: 24; color: Md.outlineVariant; anchors.verticalCenter: parent.verticalCenter }
            Button { variant: "text"; icon: "fit_screen"; text: "Layout einpassen"; onClicked: a.fit() }
        }
    }
    Txt {
        z: 40
        anchors { left: parent.left; leftMargin: 20; top: parent.top; topMargin: 16 }
        role: "bodySmall"; color: Md.surfaceVariantInk
        text: "Ziehen zum Verschieben · Pfeiltasten rücken nach · Strg + Mausrad zoomt"
    }

    // Demo pointer (recording only).
    Item {
        visible: a.showPointer
        x: a.pointer.x; y: a.pointer.y
        z: 100
        Rectangle { x: -18; y: -18; width: 36; height: 36; radius: 18; color: Md.alpha(Md.surfaceInk, a.pointerDown ? 0.25 : 0) }
        Icon { x: -8; y: -6; name: a.pointerDown ? "back_hand" : "pan_tool"; size: 32; filled: true; color: "#FFFFFF"; style: Text.Outline; styleColor: "#000000" }
    }
}
