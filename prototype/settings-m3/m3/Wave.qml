import QtQuick

// Expressive wavy progress: a wave up to the value (moving while `running`),
// a flat track after it.
Canvas {
    id: w
    property real value: 0.4
    property bool running: true
    property color ink: Md.primary
    property color track: Md.surfaceContainerHighest
    property real phase: 0
    property real amp: 3
    height: 14
    NumberAnimation on phase { running: w.running && w.visible; from: 0; to: Math.PI * 2; duration: 1600; loops: Animation.Infinite }
    onPhaseChanged: requestPaint()
    onValueChanged: requestPaint()
    onPaint: {
        const c = getContext("2d"); c.reset()
        const mid = height / 2, end = width * value
        c.lineCap = "round"; c.lineWidth = 4
        c.strokeStyle = ink; c.beginPath()
        for (let x = 2; x <= end; x += 1) { const y = mid + Math.sin(x / 6 - phase) * amp; x === 2 ? c.moveTo(x, y) : c.lineTo(x, y) }
        c.stroke()
        c.strokeStyle = track; c.beginPath(); c.moveTo(Math.min(width - 2, end + 8), mid); c.lineTo(width - 2, mid); c.stroke()
        c.fillStyle = ink; c.beginPath(); c.arc(width - 3, mid, 3, 0, Math.PI * 2); c.fill()
    }
}
