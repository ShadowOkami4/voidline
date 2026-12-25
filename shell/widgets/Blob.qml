import QtQuick
import qs.core

// Material 3 Expressive shape: a circle (lobes = 0), a soft polygon (3-5) or a
// scalloped "cookie" (6+). Painted once, repainted only when it changes.
Item {
    id: root

    property color fill: Theme.primaryContainer
    property int lobes: 0
    property real depth: lobes === 0 ? 0 : (lobes <= 5 ? 0.09 : 0.065)
    property real turn: 0
    property int size: 40

    implicitWidth: size
    implicitHeight: size

    // Where it is drawn enlarged (Theme.scaledUp) it is painted at twice the
    // resolution and shrunk back into place, so the edge stays smooth.
    readonly property real density: Math.max(Theme.renderScale(this), Theme.scaledUp(this) ? 2 : 1)

    // On glass (Theme.glassContext): its colour see-through, with a light rim.
    property Item glassContext: null
    function findGlass() { glassContext = Theme.glassContext(this) }
    Component.onCompleted: findGlass()
    onParentChanged: findGlass()
    readonly property bool glass: !!glassContext && glassContext.widgetGlass.length > 0
    onGlassChanged: paper.requestPaint()

    Canvas {
        id: paper
        width: root.width * root.density
        height: root.height * root.density
        scale: 1 / root.density
        transformOrigin: Item.TopLeft
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        // A paint asked for while hidden (or while a parent was) can be lost.
        onVisibleChanged: if (visible) requestPaint()

        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const cx = width / 2, cy = height / 2, base = Math.min(width, height) / 2
            ctx.fillStyle = root.glass ? Theme.alpha(root.fill, 0.45) : root.fill
            ctx.beginPath()
            if (root.lobes === 0) {
                ctx.arc(cx, cy, base, 0, Math.PI * 2)
            } else {
                const steps = 120
                for (let i = 0; i <= steps; ++i) {
                    const a = i / steps * Math.PI * 2
                    const r = base * (1 - root.depth + root.depth * Math.cos(root.lobes * a))
                    const x = cx + r * Math.cos(a + root.turn), y = cy + r * Math.sin(a + root.turn)
                    if (i === 0) ctx.moveTo(x, y); else ctx.lineTo(x, y)
                }
            }
            ctx.closePath()
            ctx.fill()
            if (root.glass) {
                ctx.strokeStyle = Theme.alpha("#ffffff", 0.32)
                ctx.lineWidth = root.density
                ctx.stroke()
            }
        }
    }

    onFillChanged: paper.requestPaint()
    onLobesChanged: paper.requestPaint()
    onDepthChanged: paper.requestPaint()
    onTurnChanged: paper.requestPaint()
}
