import Quickshell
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
    // The wallpaper, blurred behind frosted cards.
    property Item backdrop: null
    signal touched()

    // Its own screen; "*" on every screen; one whose screen is unplugged
    // shows on the main screen until the screen is back.
    readonly property var list: Widgets.desktop.filter(w => w.screen === "*" ? true
        : (w.screen && w.screen.length > 0) ? (w.screen === screenName || (main && !Quickshell.screens.some(s => s.name === w.screen))) : main)
    // Of those, the ones only here because their screen is unplugged: they
    // line up on the right (Widgets.guestPlace).
    readonly property var guests: main ? list.filter(w => w.screen && w.screen.length > 0 && w.screen !== "*" && w.screen !== screenName
        && !Quickshell.screens.some(s => s.name === w.screen)) : []
    readonly property var byId: {
        const out = {}
        for (const w of list) out[w.id] = w
        return out
    }

    // Free area: not under the bar or the dock.
    readonly property real topEdge: 8 + (Style.barEdge === "top" ? Style.barHeight : 0)
    readonly property real bottomEdge: height - 8 - (Style.barEdge === "bottom" ? Style.barHeight : 0) - (Style.dock ? Style.dockHeight + 8 : 0)

    property string menuFor: ""
    readonly property bool menuLocked: byId[menuFor]?.options?.locked === true

    Repeater {
        model: KeyedModel { keys: root.list.map(w => w.id) }

        Item {
            id: card
            required property string key
            readonly property var entry: root.byId[key] ?? null
            readonly property var opts: entry ? Widgets.desktopOptions(entry) : ({})
            readonly property real size: Widgets.sizeStep(opts.size)
            // Drawn larger than it is: text and shapes in their scalable form,
            // canvases, layers and masks at the size it shows (Theme.renderScale).
            readonly property bool sharpen: size !== 1
            // The size on screen (scaled from the top left corner).
            readonly property real shownW: width * size
            readonly property real shownH: height * size
            // Where it holds on to (Widgets.placeOf).
            readonly property bool guest: !!entry && root.guests.some(g => g.id === entry.id)
            readonly property var spot: !entry ? ({ x: 0, y: 0 })
                : guest ? Widgets.guestPlace(entry, root.guests, root.width, root.height, root.topEdge, root.bottomEdge, shownW, shownH)
                : Widgets.placeOf(entry, root.width, root.height, shownW, shownH, root.topEdge, root.bottomEdge)
            readonly property real homeX: spot.x
            readonly property real homeY: spot.y
            // Media can step aside while nothing plays.
            readonly property bool idle: !!entry && entry.kind === "media" && opts.hide === true && !Media.available

            // Glass context for what is inside (Theme.glassContext): on a
            // glass card its buttons, tracks and switches are glass too.
            readonly property string widgetGlass: opts.look === "liquid" || opts.look === "glass" ? opts.look : ""
            readonly property Item widgetBackdrop: root.backdrop
            readonly property bool widgetLive: root.live && visible && !Widgets.rests(entry)
            readonly property real widgetTint: ({ clear: 0.18, balanced: 0.32, bold: 0.55 })[opts.glassTint] ?? 0.32

            // Coming into sight (added, or media starting to play): it
            // fades in and settles from a little below.
            readonly property bool shown: !!entry && !idle
            visible: shown || opacity > 0
            opacity: shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Config.reduceMotion ? 0 : 260; easing.type: Easing.OutCubic } }
            property real rise: shown ? 0 : 14
            Behavior on rise { Spring { duration: Config.reduceMotion ? 0 : Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }
            x: homeX
            y: homeY + rise
            z: grip.drag.active ? 10 : 1
            width: view.width
            height: view.height
            transformOrigin: Item.TopLeft
            scale: size * (grip.drag.active ? 1.03 : 1)
            Behavior on scale { Spring {} }
            Behavior on x { enabled: !grip.drag.active; Spring {} }
            Behavior on y { enabled: !grip.drag.active; Spring {} }

            Accessible.role: Accessible.Grouping
            Accessible.name: card.entry ? (Widgets.info(card.entry.kind) || {}).label || "" : ""

            WidgetCard {
                anchors.fill: parent
                visible: !view.bare
                radius: card.opts.corners === "soft" ? Theme.cornerM : card.opts.corners === "square" ? 4 : Math.min(view.cardRadius, height / 2)
                opts: card.opts
                kind: card.entry ? card.entry.kind : ""
                backdrop: root.backdrop
                area: Qt.rect(card.x, card.y, card.width * card.scale, card.height * card.scale)
                live: root.live && card.visible && !Widgets.rests(card.entry)
                hot: !card.opts.locked && (grip.drag.active || (card.opts.look === "bare" && grip.containsMouse))
            }

            // Underneath the content: empty parts of the card move it.
            MouseArea {
                id: grip
                anchors.fill: parent
                acceptedButtons: card.opts.locked ? Qt.RightButton : Qt.LeftButton | Qt.RightButton
                hoverEnabled: !card.opts.locked
                drag.target: card.opts.locked ? null : card
                drag.threshold: 6
                drag.minimumX: 8
                drag.maximumX: root.width - card.shownW - 8
                drag.minimumY: root.topEdge
                drag.maximumY: root.bottomEdge - card.shownH
                cursorShape: card.opts.locked ? Qt.ArrowCursor : drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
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
                    if (card.opts.locked) return
                    if (!drag.active && Math.abs(card.x - card.homeX) + Math.abs(card.y - card.homeY) < 2) return
                    Widgets.placeDesktop(card.key, null, Widgets.anchorAt(card.x, card.y, card.shownW, card.shownH, root.width, root.height, root.topEdge, root.bottomEdge))
                    card.x = Qt.binding(() => card.homeX)
                    card.y = Qt.binding(() => card.homeY)
                }
            }

            WidgetView {
                id: view
                width: item ? item.implicitWidth : 0
                height: item ? item.implicitHeight : 0
                kind: card.entry ? card.entry.kind : ""
                widgetId: card.entry ? card.entry.id : ""
                options: card.opts
                backdrop: root.backdrop
                sampleArea: Qt.rect(card.x + x * card.scale, card.y + y * card.scale, width * card.scale, height * card.scale)
                live: root.live && card.visible && !Widgets.rests(card.entry)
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
                    { icon: "widgets", label: Lang.t("Widget settings"), run: () => { Shell.widgetEdit = root.menuFor; Shell.openSettings("widgets") } },
                    { icon: "delete", label: Lang.t("Remove widget"), run: () => Widgets.removeDesktop(root.menuFor) }
                ]
                Pressable {
                    id: entry
                    required property var modelData
                    width: entries.width
                    height: 42
                    restRadius: Theme.cornerM
                    pressedRadius: Theme.cornerS
                    readonly property bool unlocking: modelData.lockAction === true && root.menuLocked
                    label: unlocking ? Lang.t("Unlock widget") : modelData.label
                    onClicked: { modelData.run(); root.menuFor = "" }
                    MIcon { id: glyph; x: 14; anchors.verticalCenter: parent.verticalCenter; icon: entry.unlocking ? "lock_open" : entry.modelData.icon; size: 20; color: Theme.inkMuted }
                    Label { anchors.left: glyph.right; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; text: entry.label }
                }
            }
        }
    }
    function closeMenu() { menuFor = "" }
}
