import QtQuick
import qs.core
import qs.services
import qs.widgets

// The widgets of one screen, as cards on the desktop. Hold a card anywhere
// that is not a button and drag it; the new place is written to the
// widgets file. Right click for a small menu.
Item {
    id: root
    anchors.fill: parent

    property string screenName: ""
    property bool main: false
    // False while windows cover the desktop: nothing is read for nobody.
    property bool live: true
    signal touched()

    readonly property var list: Widgets.desktop.filter(w => (w.screen && w.screen.length > 0) ? w.screen === screenName : main)
    readonly property var byId: {
        const out = {}
        for (const w of list) out[w.id] = w
        return out
    }

    // Free area: not under the bar or the dock.
    readonly property real topEdge: 8 + (Style.barEdge === "top" ? Style.barHeight : 0)
    readonly property real bottomEdge: height - 8 - (Style.barEdge === "bottom" ? Style.barHeight : 0) - (Style.dock ? Style.dockHeight + 8 : 0)

    property string menuFor: ""

    Repeater {
        model: KeyedModel { keys: root.list.map(w => w.id) }

        Rectangle {
            id: card
            required property string key
            readonly property var entry: root.byId[key] ?? null
            readonly property var opts: entry ? Widgets.desktopOptions(entry) : ({})
            readonly property real size: Number(opts.size) || 1
            // Drawn larger than it is: text and shapes in their scalable form.
            readonly property bool sharpen: size !== 1
            // The size on screen (scaled from the top left corner).
            readonly property real shownW: width * size
            readonly property real shownH: height * size
            // Negative: from the right or bottom edge.
            readonly property real wantX: !entry ? 0 : (entry.x < 0 ? root.width - shownW + entry.x : entry.x)
            readonly property real wantY: !entry ? 0 : (entry.y < 0 ? root.height - shownH + entry.y : entry.y)
            readonly property real homeX: Math.max(8, Math.min(root.width - shownW - 8, wantX))
            readonly property real homeY: Math.max(root.topEdge, Math.min(root.bottomEdge - shownH, wantY))
            // Media can step aside while nothing plays.
            readonly property bool idle: !!entry && entry.kind === "media" && opts.hide === true && !Media.available

            visible: !!entry && !idle
            x: homeX
            y: homeY
            z: grip.drag.active ? 10 : 1
            width: view.width + 36
            height: view.height + 32
            radius: Theme.cornerXL
            color: opts.look === "bare" ? "transparent" : Theme.alpha(Theme.surfaceContainer, opts.look === "glass" ? 0.55 : 0.88)
            border.width: opts.look === "bare" && !grip.drag.active && !grip.containsMouse ? 0 : 1
            border.color: grip.drag.active ? Theme.alpha(Theme.primary, 0.7) : Theme.alpha(Theme.outlineVariant, 0.5)
            transformOrigin: Item.TopLeft
            scale: size * (grip.drag.active ? 1.03 : 1)
            Behavior on scale { Spring {} }
            Behavior on x { enabled: !grip.drag.active; Spring {} }
            Behavior on y { enabled: !grip.drag.active; Spring {} }

            Accessible.role: Accessible.Grouping
            Accessible.name: card.entry ? (Widgets.info(card.entry.kind) || {}).label || "" : ""

            // Underneath the content: empty parts of the card move it.
            MouseArea {
                id: grip
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                hoverEnabled: true
                drag.target: card
                drag.threshold: 6
                drag.minimumX: 8
                drag.maximumX: root.width - card.shownW - 8
                drag.minimumY: root.topEdge
                drag.maximumY: root.bottomEdge - card.shownH
                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: mouse => {
                    root.touched()
                    if (mouse.button === Qt.RightButton) {
                        const p = mapToItem(root, mouse.x, mouse.y)
                        menu.x = Math.min(p.x, root.width - menu.width - 12)
                        menu.y = Math.min(p.y, root.height - menu.height - 12)
                        root.menuFor = card.key
                    } else root.menuFor = ""
                }
                onReleased: {
                    if (!drag.active && Math.abs(card.x - card.homeX) + Math.abs(card.y - card.homeY) < 2) return
                    Widgets.moveDesktop(card.key, card.x, card.y)
                    card.x = Qt.binding(() => card.homeX)
                    card.y = Qt.binding(() => card.homeY)
                }
            }

            WidgetView {
                id: view
                x: 18
                y: 16
                width: item ? item.implicitWidth : 0
                kind: card.entry ? card.entry.kind : ""
                options: card.opts
                live: root.live && card.visible
            }
        }
    }

    // ---- right-click menu of a card -------------------------------------------------------
    Rectangle {
        id: menu
        visible: root.menuFor.length > 0
        z: 100
        width: 240
        height: entries.implicitHeight + 16
        radius: Theme.cornerXL
        color: Theme.surfaceContainerHigh
        border.width: 1
        border.color: Theme.alpha(Theme.outlineVariant, 0.6)

        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

        Column {
            id: entries
            x: 8
            y: 8
            width: parent.width - 16
            spacing: 2
            Repeater {
                model: [
                    { icon: "widgets", label: Lang.t("Widget settings"), run: () => Shell.openSettings("widgets") },
                    { icon: "delete", label: Lang.t("Remove widget"), run: () => Widgets.removeDesktop(root.menuFor) }
                ]
                Pressable {
                    id: entry
                    required property var modelData
                    width: entries.width
                    height: 42
                    restRadius: Theme.cornerM
                    pressedRadius: Theme.cornerS
                    label: modelData.label
                    onClicked: { modelData.run(); root.menuFor = "" }
                    MIcon { id: glyph; x: 14; anchors.verticalCenter: parent.verticalCenter; icon: entry.modelData.icon; size: 20; color: Theme.inkMuted }
                    Label { anchors.left: glyph.right; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: entry.modelData.label }
                }
            }
        }
    }
    function closeMenu() { menuFor = "" }
}
