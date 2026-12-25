import QtQuick
import qs.core

// A canvas that stays sharp when the widget it is in is enlarged: it paints
// at the size it shows on screen (Theme.renderScale) and fits that back in
// its place, instead of painting small and being blown up. Draw in
// onPaint: c => { … } with the context, in this item's own units (width,
// height); the context is reset and scaled for you.
Item {
    id: root
    signal paint(var c)
    readonly property real k: Theme.renderScale(this)
    function requestPaint() { paper.requestPaint() }
    onKChanged: paper.requestPaint()

    Canvas {
        id: paper
        width: Math.ceil(root.width * root.k)
        height: Math.ceil(root.height * root.k)
        scale: 1 / root.k
        transformOrigin: Item.TopLeft
        antialiasing: true
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        // A paint asked for while hidden (or while a parent was) can be lost.
        onVisibleChanged: if (visible) requestPaint()
        onPaint: {
            const c = getContext("2d")
            c.reset()
            c.scale(root.k, root.k)
            root.paint(c)
        }
    }
}
