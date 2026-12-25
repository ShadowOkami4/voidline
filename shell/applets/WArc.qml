import QtQuick
import qs.m3 as M3
import qs.widgets

// A round-capped progress ring: the track, then the value.
SharpCanvas {
    id: a
    property real value: 0.5
    property real thickness: 10
    property color ink: M3.Md.primary
    property color track: M3.Md.surfaceContainerHighest
    onValueChanged: requestPaint()
    onInkChanged: requestPaint()
    onTrackChanged: requestPaint()
    onPaint: c => {
        const r = Math.min(width, height) / 2 - thickness / 2, cx = width / 2, cy = height / 2
        const start = -Math.PI / 2, gap = 0.18
        c.lineCap = "round"; c.lineWidth = thickness
        const end = start + Math.max(0.001, Math.min(1, value)) * Math.PI * 2
        c.strokeStyle = track; c.beginPath(); c.arc(cx, cy, r, end + gap, start + Math.PI * 2 - gap, false); c.stroke()
        c.strokeStyle = ink; c.beginPath(); c.arc(cx, cy, r, start, end, false); c.stroke()
    }
}
