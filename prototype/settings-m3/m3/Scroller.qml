import QtQuick
import qs.widgets

// The scrolling body of a page: wheel in whole lines (SettingsWheel, as in
// Voidline's settings), Page Up/Down, a slim scroll bar while there is
// more to see, keyboard focus kept in view. `scrolled` lifts the app bar.
Flickable {
    id: f
    default property alias body: inner.data
    property real margin: 24
    property real maxWidth: 1040
    readonly property real bodyWidth: Math.min(width - margin * 2, maxWidth)
    readonly property bool scrolled: contentY > 2
    contentWidth: width
    contentHeight: inner.childrenRect.height + margin * 2
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    SettingsWheel { view: f }
    Item {
        id: inner
        x: (f.width - f.bodyWidth) / 2; y: f.margin
        width: f.bodyWidth
        height: childrenRect.height
    }
    function reveal(item) {
        const p = item.mapToItem(f.contentItem, 0, 0)
        if (p.y < f.contentY + 16) f.contentY = Math.max(0, p.y - 24)
        else if (p.y + item.height > f.contentY + f.height - 16) f.contentY = Math.min(Math.max(0, f.contentHeight - f.height), p.y + item.height - f.height + 24)
    }
    Connections {
        target: f.Window.window
        function onActiveFocusItemChanged() {
            const it = f.Window.window?.activeFocusItem
            if (!it || it.keyboardFocus === false) return
            for (let p = it.parent; p; p = p.parent) if (p === f.contentItem) { f.reveal(it); return }
        }
    }
    Rectangle {
        parent: f
        visible: f.contentHeight > f.height + 2
        x: f.width - 10; width: 4; radius: 2
        y: 8 + (f.height - 16 - height) * (f.contentY / Math.max(1, f.contentHeight - f.height))
        height: Math.max(40, (f.height - 16) * f.height / f.contentHeight)
        color: Md.outline
        opacity: f.moving ? 0.8 : 0.4
    }
}
