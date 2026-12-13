import QtQuick

// A detent is 120 angle units. Use lines of text, not entire controls.
MouseArea {
    required property Flickable view
    property bool horizontal: false
    property real itemWidth: 188
    readonly property FontMetrics metrics: FontMetrics { font.pixelSize: 14 }
    readonly property real step: horizontal ? itemWidth : Math.ceil(metrics.lineSpacing) * Qt.styleHints.wheelScrollLines
    // Qt Wayland may share a single virtual pointing device across
    // the seat. Let Qt filter by wheel event source instead of device type.
    scrollGestureEnabled: false
    acceptedButtons: Qt.NoButton
    x: view.contentX
    y: view.contentY
    parent: view.contentItem
    z: -1
    width: view.width
    height: view.height
    onWheel: event => {
        event.accepted = false
        if (event.phase !== Qt.NoScrollPhase || event.modifiers & (Qt.ControlModifier | Qt.AltModifier)) return
        const shifted = !!(event.modifiers & Qt.ShiftModifier)
        const dx = event.angleDelta.x
        const dy = event.angleDelta.y
        const sideways = Math.abs(dx) > Math.abs(dy)
        if (horizontal !== (shifted || sideways)) return
        const delta = sideways ? dx : dy
        if (!delta || step <= 0) return
        event.accepted = move(-delta * step / 120)
    }

    // Selecting a clipped delegate makes Qt scroll it into view under a stationary pointer.
    function fullyVisible(item) {
        return item.y >= view.contentY && item.y + item.height <= view.contentY + view.height
    }

    function move(distance) {
        const span = horizontal ? view.contentWidth - view.width : view.contentHeight - view.height
        if (span <= 0) return false
        const pos = horizontal ? "contentX" : "contentY"
        const origin = horizontal ? view.originX : view.originY
        view.cancelFlick()
        view[pos] = Math.max(origin, Math.min(origin + span, view[pos] + distance))
        return true
    }

    function pageKey(event) {
        if (event.modifiers !== Qt.NoModifier) return
        if (event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp)
            event.accepted = move((event.key === Qt.Key_PageDown ? 1 : -1) * view.height)
    }
}
