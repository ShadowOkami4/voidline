import QtQuick
import qs.m3 as M3
import qs.services

// Live audio bars (Cava): rounded pills that rise with the music. While
// nothing plays, or without cava, they rest as a row of dots.
Item {
    id: b
    property int count: 24
    property bool live: true
    // Grow up from the bottom, or out from the middle line.
    property bool mirror: false
    property real gap: 4
    property color ink: M3.Md.primary
    property color rest: M3.Md.alpha(ink, 0.35)

    // Counts itself in with Cava while it can be seen.
    property bool counted: false
    readonly property bool reading: live && visible && width > 0
    onReadingChanged: count_()
    Component.onCompleted: count_()
    Component.onDestruction: if (counted) Cava.users -= 1
    function count_() { if (reading !== counted) { Cava.users += reading ? 1 : -1; counted = reading } }

    readonly property real barWidth: Math.max(2, (width - gap * (count - 1)) / count)

    Repeater {
        model: b.count
        Rectangle {
            required property int index
            // Cava's bars are spread over however many this shows.
            readonly property real v: {
                const a = Cava.bars
                if (!a.length) return 0
                const from = Math.floor(index * a.length / b.count), to = Math.max(from + 1, Math.floor((index + 1) * a.length / b.count))
                let s = 0
                for (let i = from; i < to; i++) s += a[i]
                return s / (to - from)
            }
            x: index * (b.barWidth + b.gap)
            width: b.barWidth
            height: Math.max(width, v * b.height)
            y: b.mirror ? (b.height - height) / 2 : b.height - height
            radius: width / 2
            color: v > 0.03 ? b.ink : b.rest
            Behavior on height { NumberAnimation { duration: 60 } }
        }
    }
}
