import QtQuick
import qs.applets
import qs.core
import qs.services
import qs.widgets

// The widgets of one zone of the lock screen ("top", "left", "right",
// "bottom"), as the same cards the desktop has. Cards of a zone sit in a row
// (a column at the sides); when they do not fit in `maxExtent` the whole zone
// shrinks a little instead of running off the screen.
Item {
    id: root

    property string zone: ""
    property bool vertical: false
    property real maxExtent: 1000
    property Item backdrop: null
    property bool live: true

    readonly property var ids: Widgets.lockIn(zone).map(w => w.id)
    visible: ids.length > 0
    readonly property real fit: Math.min(1, maxExtent / Math.max(1, vertical ? lay.implicitHeight : lay.implicitWidth))
    implicitWidth: lay.implicitWidth * fit
    implicitHeight: lay.implicitHeight * fit

    Grid {
        id: lay
        columns: root.vertical ? 1 : Math.max(1, root.ids.length)
        spacing: 14
        transformOrigin: Item.TopLeft
        scale: root.fit

        Repeater {
            model: KeyedModel { keys: root.ids }

            Item {
                id: cell
                required property string key
                readonly property var entry: Widgets.lock.find(w => w.id === key) ?? null
                readonly property var opts: entry ? Widgets.lockOptions(entry) : ({})
                readonly property real size: Widgets.sizeStep(opts.size)
                // Media can step aside while nothing plays.
                readonly property bool idle: !!entry && entry.kind === "media" && opts.hide === true && !Media.available

                visible: !idle
                width: idle ? 0 : card.width * size
                height: idle ? 0 : card.height * size

                Item {
                    id: card
                    width: view.width
                    height: view.height
                    transformOrigin: Item.TopLeft
                    scale: cell.size
                    // Enlarged: drawn at the size it shows (Theme.renderScale).
                    readonly property bool sharpen: cell.size !== 1

                    // Glass context for what is inside (Theme.glassContext).
                    readonly property string widgetGlass: cell.opts.look === "liquid" || cell.opts.look === "glass" ? cell.opts.look : ""
                    readonly property Item widgetBackdrop: root.backdrop
                    readonly property bool widgetLive: !!root && root.live && cell.visible
                    readonly property real widgetTint: ({ clear: 0.18, balanced: 0.32, bold: 0.55 })[cell.opts.glassTint] ?? 0.32

                    Accessible.role: Accessible.Grouping
                    Accessible.name: cell.entry ? (Widgets.info(cell.entry.kind) || {}).label || "" : ""

                    WidgetCard {
                        anchors.fill: parent
                        visible: !view.bare
                        radius: cell.opts.corners === "soft" ? Theme.cornerM : cell.opts.corners === "square" ? 4 : Math.min(view.cardRadius, height / 2)
                        opts: cell.opts
                        kind: cell.entry ? cell.entry.kind : ""
                        backdrop: root.backdrop
                        live: card.widgetLive
                    }
                    WidgetView {
                        id: view
                        width: item ? item.implicitWidth : 0
                        height: item ? item.implicitHeight : 0
                        kind: cell.entry ? cell.entry.kind : ""
                        options: cell.opts
                        backdrop: root.backdrop
                        live: card.widgetLive
                    }
                }
            }
        }
    }
}
