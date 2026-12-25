import QtQuick

// A round-capped progress ring (expressive gauges): track, then the value.
Canvas {
    id: a
    property real value: 0.5
    property real thickness: 10
    property color ink: Md.primary
    property color track: Md.surfaceContainerHighest
    onValueChanged: requestPaint()
    onInkChanged: requestPaint()
    onTrackChanged: requestPaint()
    onPaint: {
        const c = getContext("2d"); c.reset()
        const r = Math.min(width, height) / 2 - thickness / 2, cx = width / 2, cy = height / 2
        const start = -Math.PI / 2, gap = 0.18
        c.lineCap = "round"; c.lineWidth = thickness
        const end = start + Math.max(0.001, Math.min(1, value)) * Math.PI * 2
        c.strokeStyle = track; c.beginPath(); c.arc(cx, cy, r, end + gap, start + Math.PI * 2 - gap, false); c.stroke()
        c.strokeStyle = ink; c.beginPath(); c.arc(cx, cy, r, start, end, false); c.stroke()
    }
}
