import QtQuick
import QtQuick.Window
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// System load. Processor, memory and heat switch on and off; the variant
// draws whatever is on:
//  rows  – one row per reading: a cookie, the value large, a label.
//  rings – one gauge per reading, side by side.
//  graph – the last minute (or its span) as curves under the numbers.
// It reads as often as its "Update every" says (down to 100 ms, like
// btop); numbers, rings and curves glide between readings instead of
// jumping, and nothing is rebuilt on a reading (that made it blink).
Item {
    id: w
    property var options: ({})
    property bool live: true
    readonly property string variant: ["rows", "rings", "graph"].includes(options.style) ? options.style : "rows"
    function on(k) { return options[k] !== false }

    // Read only while it can be seen, as often as asked.
    readonly property int rate: Math.max(100, Number(options.rate) || 2000)
    readonly property bool reading: live
    readonly property string key: "system-" + Math.random().toString(36).slice(2)
    property bool counted: false
    onReadingChanged: count()
    onRateChanged: if (counted) Sys.rate(key, rate)
    Component.onCompleted: count()
    Component.onDestruction: if (counted) { Sys.users -= 1; Sys.rate(key, 0) }
    function count() {
        if (reading === counted) return
        Sys.users += reading ? 1 : -1
        Sys.rate(key, reading ? rate : 0)
        counted = reading
    }

    // The readings, gliding from one to the next.
    readonly property int glide: Math.max(90, Math.min(900, Sys.interval * 0.9))
    property real cpuV: Sys.cpu
    property real memV: Sys.memory
    property real tempV: Sys.temperature
    Behavior on cpuV { NumberAnimation { duration: w.glide; easing.type: Easing.OutCubic } }
    Behavior on memV { NumberAnimation { duration: w.glide; easing.type: Easing.OutCubic } }
    Behavior on tempV { NumberAnimation { duration: w.glide; easing.type: Easing.OutCubic } }

    // History: a sample per reading, as many as its span holds.
    readonly property int span: Math.max(10, Number(options.span) || 60)
    readonly property int keep: Math.max(10, Math.min(600, Math.round(span * 1000 / Sys.interval)))
    property var histCpu: []
    property var histMem: []
    property var histTemp: []
    Connections {
        target: Sys
        enabled: w.reading && w.variant === "graph"
        function onCpuChanged() {
            w.histCpu = w.histCpu.concat([Sys.cpu]).slice(-w.keep)
            w.histMem = w.histMem.concat([Sys.memory]).slice(-w.keep)
            w.histTemp = w.histTemp.concat([Sys.temperature]).slice(-w.keep)
            slideIn.restart()
        }
    }
    // The curves move left by one step over the time to the next reading,
    // instead of jumping a step at once.
    property real slide: 0
    NumberAnimation { id: slideIn; target: w; property: "slide"; from: 1; to: 0; duration: Sys.interval }
    function warm(t) { return t <= 0 ? "" : t < 60 ? Lang.t("cool") : t < 80 ? Lang.t("warm") : Lang.t("hot") }
    readonly property bool hot: Sys.temperature >= 80
    // What to show: ids only, so the rows and rings stay put while the
    // numbers change.
    readonly property var shown: { const s = ["cpu", "memory", "heat"].filter(id => on(id)); return s.length ? s : ["cpu"] }
    // The looks of a reading (they change rarely).
    function look(id) {
        return id === "cpu" ? { icon: "memory", label: Lang.t("Processor"), fill: M3.Md.primaryContainer, ink: M3.Md.primaryContainerInk, line: M3.Md.primary, lobes: 4 }
            : id === "memory" ? { icon: "memory_alt", label: Lang.t("Memory"), fill: M3.Md.tertiaryContainer, ink: M3.Md.tertiaryContainerInk, line: M3.Md.tertiary, lobes: 6 }
            : { icon: "device_thermostat", label: Lang.t("Heat"), fill: hot ? M3.Md.errorContainer : M3.Md.secondaryContainer,
                ink: hot ? M3.Md.errorContainerInk : M3.Md.secondaryContainerInk, line: hot ? M3.Md.error : M3.Md.secondary, lobes: 9 }
    }
    function valueOf(id) {
        return id === "cpu" ? Math.round(cpuV * 100) + "%" : id === "memory" ? Math.round(memV * 100) + "%"
            : Sys.temperature > 0 ? Math.round(tempV) + "°" : "–"
    }
    function shareOf(id) { return id === "cpu" ? cpuV : id === "memory" ? memV : tempV / 100 }
    function subOf(id) {
        return id === "cpu" ? Lang.t("all cores") : id === "memory" ? Lang.t("%1 GB in use").arg(Sys.memoryGb.toFixed(1)) : warm(Sys.temperature)
    }
    implicitWidth: variant === "rings" ? Math.max(170, shown.length * 128 + 30) : 420
    implicitHeight: variant === "rows" ? shown.length * 92 + 20 : variant === "rings" ? 180 : 130 + shown.length * 40
    readonly property real cardRadius: variant === "rows" && shown.length === 1 ? height / 2 : M3.Md.cornerXXL

    // ---- rows ----
    Column {
        visible: w.variant === "rows"
        x: 10; y: 10; width: parent.width - 20
        spacing: 4
        Repeater {
            model: w.shown
            Row {
                id: rw
                required property string modelData
                readonly property var lk: w.look(modelData)
                height: 88
                spacing: 18
                Blob { size: 80; lobes: rw.lk.lobes; depth: 0.12; fill: rw.lk.fill; anchors.verticalCenter: parent.verticalCenter
                    M3.Icon { anchors.centerIn: parent; size: 30; name: rw.lk.icon; filled: true; color: rw.lk.ink } }
                WNum { px: 56; text: w.valueOf(rw.modelData); anchors.verticalCenter: parent.verticalCenter }
                Column { anchors.verticalCenter: parent.verticalCenter
                    M3.Txt { role: "titleLarge"; text: rw.lk.label }
                    M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk; visible: text !== ""; text: w.subOf(rw.modelData) } }
            }
        }
    }
    // ---- rings ----
    Row {
        visible: w.variant === "rings"
        anchors.centerIn: parent
        spacing: 16
        Repeater {
            model: w.shown
            Column {
                id: rg
                required property string modelData
                readonly property var lk: w.look(modelData)
                spacing: 6
                Item { width: 112; height: 112
                    WArc { anchors.fill: parent; thickness: 12; value: w.shareOf(rg.modelData); ink: rg.lk.line }
                    WNum { anchors.centerIn: parent; px: 28; text: w.valueOf(rg.modelData) } }
                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: rg.lk.label }
            }
        }
    }
    // ---- graph ----
    Item {
        visible: w.variant === "graph"
        anchors.fill: parent
        SharpCanvas {
            anchors.fill: parent
            property var a: w.histCpu
            property real sl: w.slide
            onSlChanged: requestPaint()
            property bool sc: w.on("cpu")
            property bool sm: w.on("memory")
            property bool st: w.on("heat")
            onAChanged: requestPaint(); onScChanged: requestPaint(); onSmChanged: requestPaint(); onStChanged: requestPaint()
            onPaint: c => {
                // One lane per reading under the numbers, each scaled to
                // its own range, so the curves never pile up.
                const series = []
                if (sc) series.push({ h: w.histCpu, col: M3.Md.primary, span: 1 })
                if (sm) series.push({ h: w.histMem, col: M3.Md.tertiary, span: 1 })
                if (st) series.push({ h: w.histTemp, col: w.hot ? M3.Md.error : M3.Md.secondary, span: 100 })
                if (!series.length) return
                const area0 = height * 0.5, area1 = height - 10
                const laneH = (area1 - area0) / series.length
                series.forEach((s, li) => {
                    const h = s.h
                    if (h.length < 2) return
                    const y0 = area0 + li * laneH + 3, y1 = area0 + (li + 1) * laneH - 3
                    let lo = Math.min(...h), hi = Math.max(...h)
                    const pad = Math.max((hi - lo) * 0.25, s.span * 0.05)
                    lo -= pad; hi += pad
                    const step = width / Math.max(1, w.keep - 2)
                    const off = width - (h.length - 1) * step + w.slide * step
                    const pts = h.map((v, i) => ({ x: off + i * step, y: y1 - (v - lo) / (hi - lo) * (y1 - y0) }))
                    c.beginPath(); c.moveTo(pts[0].x, pts[0].y)
                    for (let i = 1; i < pts.length; i++) {
                        const mx = (pts[i - 1].x + pts[i].x) / 2
                        c.bezierCurveTo(mx, pts[i - 1].y, mx, pts[i].y, pts[i].x, pts[i].y)
                    }
                    c.lineWidth = 2.5; c.lineCap = "round"; c.lineJoin = "round"; c.strokeStyle = s.col; c.stroke()
                    c.lineTo(pts[pts.length - 1].x, y1); c.lineTo(pts[0].x, y1); c.closePath()
                    const g = c.createLinearGradient(0, y0, 0, y1)
                    g.addColorStop(0, Qt.rgba(s.col.r, s.col.g, s.col.b, 0.30)); g.addColorStop(1, Qt.rgba(s.col.r, s.col.g, s.col.b, 0))
                    c.fillStyle = g; c.fill()
                })
            }
            layer.enabled: visible
            layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio)
            layer.smooth: true
            layer.effect: M3.RoundMask { radius: w.cardRadius }
        }
        Row {
            x: 22; y: 18; spacing: 18
            Repeater {
                model: w.shown
                Column {
                    id: gcol
                    required property string modelData
                    readonly property var lk: w.look(modelData)
                    WNum { px: w.shown.length > 2 ? 40 : 52; text: w.valueOf(gcol.modelData) }
                    Row { spacing: 6
                        Rectangle { width: 10; height: 10; radius: 5; color: gcol.lk.line; anchors.verticalCenter: parent.verticalCenter }
                        M3.Txt { role: "labelMedium"; color: M3.Md.surfaceVariantInk; text: gcol.lk.label } }
                }
            }
        }
    }
}
