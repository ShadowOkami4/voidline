import QtQuick
import qs.services
import qs.widgets

// System load: one widget. `opts` switches the readings on and off – CPU,
// memory, heat – and the variant draws whatever is on:
//  rows  – one pill row per reading: a cookie, the value big, a label.
//  rings – one gauge per reading, side by side.
//  graph – the last minute as curves behind the first reading's number.
WSurface {
    id: w
    property string variant: "rows"
    property var opts: ({})
    function on(k) { return opts[k] !== undefined ? opts[k] : true }
    property var histCpu: [Sys.cpu, Sys.cpu]
    property var histMem: [Sys.memory, Sys.memory]
    property var histTemp: [Sys.temperature, Sys.temperature]
    Component.onCompleted: Sys.users += 1
    Component.onDestruction: Sys.users -= 1
    Connections { target: Sys
        function onCpuChanged() { w.histCpu = w.histCpu.concat([Sys.cpu]).slice(-30); w.histMem = w.histMem.concat([Sys.memory]).slice(-30); w.histTemp = w.histTemp.concat([Sys.temperature]).slice(-30) } }
    function warm(t) { return t <= 0 ? "" : t < 60 ? "kühl" : t < 80 ? "warm" : "heiß" }
    readonly property var all: [
        { id: "cpu", icon: "memory", label: "CPU", value: Math.round(Sys.cpu * 100) + "%", share: Sys.cpu,
          sub: "alle Kerne", fill: Md.primaryContainer, ink: Md.primaryContainerInk, line: Md.primary, lobes: 4 },
        { id: "memory", icon: "memory_alt", label: "Speicher", value: Math.round(Sys.memory * 100) + "%", share: Sys.memory,
          sub: Sys.memoryGb.toFixed(1).replace(".", ",") + " GB belegt", fill: Md.tertiaryContainer, ink: Md.tertiaryContainerInk, line: Md.tertiary, lobes: 6 },
        { id: "temp", icon: "device_thermostat", label: "Wärme", value: Sys.temperature + "°", share: Sys.temperature / 100,
          sub: warm(Sys.temperature), fill: Sys.temperature >= 80 ? Md.errorContainer : Md.secondaryContainer,
          ink: Sys.temperature >= 80 ? Md.errorContainerInk : Md.secondaryContainerInk, line: Sys.temperature >= 80 ? Md.error : Md.secondary, lobes: 9 }
    ]
    readonly property var shown: { const s = all.filter(r => on(r.id)); return s.length ? s : [all[0]] }
    implicitWidth: variant === "rings" ? Math.max(170, shown.length * 128 + 30) : 420
    implicitHeight: variant === "rows" ? shown.length * 92 + 20 : variant === "rings" ? 180 : 130 + shown.length * 40
    radius: variant === "rows" && shown.length === 1 ? height / 2 : Md.cornerXXL

    // ---- rows ----
    Column {
        visible: w.variant === "rows"
        x: 10; y: 10; width: parent.width - 20
        spacing: 4
        Repeater {
            model: w.shown
            Row {
                required property var modelData
                height: 88
                spacing: 18
                Blob { size: 80; lobes: modelData.lobes; depth: 0.12; fill: modelData.fill; anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; size: 30; name: parent.parent.modelData.icon; filled: true; color: parent.parent.modelData.ink } }
                Num { px: 56; text: modelData.value; anchors.verticalCenter: parent.verticalCenter }
                Column { anchors.verticalCenter: parent.verticalCenter
                    Txt { role: "titleLarge"; text: modelData.label }
                    Txt { role: "bodySmall"; color: Md.surfaceVariantInk; visible: text !== ""; text: modelData.sub } }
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
                required property var modelData
                spacing: 6
                Item { width: 112; height: 112
                    Arc { anchors.fill: parent; thickness: 12; value: modelData.share; ink: modelData.line }
                    Num { anchors.centerIn: parent; px: 28; text: modelData.value } }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: modelData.label }
            }
        }
    }
    // ---- graph ----
    Item {
        visible: w.variant === "graph"
        anchors.fill: parent
        Canvas {
            anchors.fill: parent
            property var a: w.histCpu
            property var b: w.histMem
            property bool sc: w.on("cpu")
            property bool sm: w.on("memory")
            property bool st: w.on("temp")
            property var t: w.histTemp
            onStChanged: requestPaint()
            onAChanged: requestPaint(); onScChanged: requestPaint(); onSmChanged: requestPaint(); onWidthChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"); c.reset()
                // The last minute, one lane per reading under the numbers:
                // each curve in its own band, scaled to its own range, so
                // they never pile up on each other.
                const series = []
                if (sc) series.push({ h: a, col: Md.primary, span: 1 })
                if (sm) series.push({ h: b, col: Md.tertiary, span: 1 })
                if (st) series.push({ h: t, col: Sys.temperature >= 80 ? Md.error : Md.secondary, span: 100 })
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
                    const step = width / Math.max(1, h.length - 1)
                    const pts = h.map((v, i) => ({ x: i * step, y: y1 - (v - lo) / (hi - lo) * (y1 - y0) }))
                    c.beginPath(); c.moveTo(pts[0].x, pts[0].y)
                    for (let i = 1; i < pts.length; i++) {
                        const mx = (pts[i - 1].x + pts[i].x) / 2
                        c.bezierCurveTo(mx, pts[i - 1].y, mx, pts[i].y, pts[i].x, pts[i].y)
                    }
                    c.lineWidth = 2.5; c.lineCap = "round"; c.lineJoin = "round"; c.strokeStyle = s.col; c.stroke()
                    c.lineTo(width, y1); c.lineTo(0, y1); c.closePath()
                    const g = c.createLinearGradient(0, y0, 0, y1)
                    g.addColorStop(0, Qt.rgba(s.col.r, s.col.g, s.col.b, 0.30)); g.addColorStop(1, Qt.rgba(s.col.r, s.col.g, s.col.b, 0))
                    c.fillStyle = g; c.fill()
                })
            }
            layer.enabled: true
            layer.effect: RoundMask { radius: w.radius }
        }
        Row {
            x: 22; y: 18; spacing: 18
            Repeater {
                model: w.shown
                Column {
                    required property var modelData
                    Num { px: w.shown.length > 2 ? 40 : 52; text: modelData.value }
                    Row { spacing: 6
                        Rectangle { width: 10; height: 10; radius: 5; color: modelData.line; anchors.verticalCenter: parent.verticalCenter }
                        Txt { role: "labelMedium"; color: Md.surfaceVariantInk; text: modelData.label } }
                }
            }
        }
    }
}
