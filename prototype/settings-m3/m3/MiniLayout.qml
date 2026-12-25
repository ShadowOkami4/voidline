import QtQuick

// The monitor arrangement in small, for the home page tile.
Item {
    id: m
    property color fill: Md.primary
    property color ink: Md.primaryInk
    readonly property var boxes: Proto.monitors.map(x => Object.assign({ s: Proto.size(x) }, x))
    readonly property var bounds: {
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        for (const b of boxes) { x0 = Math.min(x0, b.x); y0 = Math.min(y0, b.y); x1 = Math.max(x1, b.x + b.s.w); y1 = Math.max(y1, b.y + b.s.h) }
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }
    readonly property real k: Math.min(width / bounds.w, height / bounds.h)
    Repeater {
        model: m.boxes
        Rectangle {
            x: (m.width - m.bounds.w * m.k) / 2 + (modelData.x - m.bounds.x) * m.k + 2
            y: (m.height - m.bounds.h * m.k) / 2 + (modelData.y - m.bounds.y) * m.k + 2
            width: modelData.s.w * m.k - 4; height: modelData.s.h * m.k - 4
            radius: 8
            color: modelData.primary ? m.fill : Md.alpha(m.fill, 0.55)
            Txt { lineHeightMode: Text.ProportionalHeight; lineHeight: 1; anchors.centerIn: parent; text: index + 1; font.pixelSize: Math.min(parent.height * 0.45, 28); font.weight: Font.Bold; color: m.ink }
        }
    }
}
