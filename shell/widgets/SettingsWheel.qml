import QtQuick
import qs.core

// Leave touchpad pixels and kinetic gestures to Flickable. A wheel notch
// advances one settings row. Fractional notches retain their resolution.
WheelHandler {
    required property Flickable view
    target: null
    property bool horizontal: false
    acceptedDevices: PointerDevice.Mouse
    onWheel: event => {
        event.accepted = false
        if (event.pixelDelta.x || event.pixelDelta.y || event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return
        const shifted = !!(event.modifiers & Qt.ShiftModifier)
        const dx = event.angleDelta.x
        const dy = event.angleDelta.y
        if (horizontal !== (shifted || Math.abs(dx) > Math.abs(dy))) return
        const delta = horizontal ? (dx || dy) : dy
        const span = horizontal ? view.contentWidth - view.width : view.contentHeight - view.height
        if (!delta || span <= 0) return
        const pos = horizontal ? "contentX" : "contentY"
        const origin = horizontal ? view.originX : view.originY
        const step = horizontal ? view.height : Math.max(96, Theme.textTitle * 6)
        view.cancelFlick()
        view[pos] = Math.max(origin, Math.min(origin + span, view[pos] - delta * step / 120))
        event.accepted = true
    }
}
