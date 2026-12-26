import Quickshell
import QtQuick
import qs.core
import qs.services
import qs.widgets

// The widgets of one screen, as cards on the desktop. Hold a card anywhere
// that is not a button and drag it; the new place is written to the
// widgets file. Right click for a small menu.
//
// The lock screen draws its cards with this too (`set: "lock"`): the same
// cards, places and looks, from the lock screen's list. There nothing moves
// (`editable: false`) except in the editor in Settings, and cards keep out
// of the `keepClear` rectangles (the password field), wherever they were
// put.
Item {
    id: root
    anchors.fill: parent

    property string set: "desktop"
    readonly property bool lockSet: set === "lock"
    property bool editable: true
    // Rectangles in this item's coordinates that cards move out of.
    property var keepClear: []
    // In the editor: the card picked (outlined), and a click on one.
    property string selected: ""
    signal picked(string id)

    property string screenName: ""
    property bool main: false
    // False while windows cover the desktop: nothing is read for nobody.
    property bool live: true
    // The wallpaper, blurred behind frosted cards.
    property Item backdrop: null
    signal touched()

    // Its own screen; "*" on every screen; one whose screen is unplugged
    // shows on the main screen until the screen is back.
    readonly property var list: lockSet ? Widgets.lockFor(screenName, main) : Widgets.desktop.filter(w => w.screen === "*" ? true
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

    // Free area: not under the bar or the dock (the lock screen has neither).
    readonly property real topEdge: lockSet ? 16 : 8 + (Style.barEdge === "top" ? Style.barHeight : 0)
    readonly property real bottomEdge: lockSet ? height - 16 : height - 8 - (Style.barEdge === "bottom" ? Style.barHeight : 0) - (Style.dock ? Style.dockHeight + 8 : 0)
    function optionsOf(entry) { return lockSet ? Widgets.lockOptions(entry) : Widgets.desktopOptions(entry) }
    function restsNow(entry) { return !lockSet && Widgets.rests(entry) }
    // A w×h card at (x, y), moved out of the keepClear rectangles: up, down,
    // to the left or right, whichever is the shortest way that stays on the
    // screen.
    function clearOf(x, y, w, h) {
        const gap = 24
        let p = { x: x, y: y }
        for (let round = 0; round < 3; ++round) {
            let moved = false
            for (const r of keepClear) {
                if (!r || r.width <= 0) continue
                if (p.x + w <= r.x - gap || p.x >= r.x + r.width + gap || p.y + h <= r.y - gap || p.y >= r.y + r.height + gap) continue
                const ways = [
                    { x: p.x, y: r.y - gap - h }, { x: p.x, y: r.y + r.height + gap },
                    { x: r.x - gap - w, y: p.y }, { x: r.x + r.width + gap, y: p.y }
                ].filter(q => q.x >= 8 && q.x + w <= width - 8 && q.y >= topEdge && q.y + h <= bottomEdge)
                if (ways.length === 0) continue
                ways.sort((a, b) => Math.hypot(a.x - p.x, a.y - p.y) - Math.hypot(b.x - p.x, b.y - p.y))
                p = ways[0]
                moved = true
            }
            if (!moved) break
        }
        return p
    }

    property string menuFor: ""
    readonly property bool menuLocked: byId[menuFor]?.options?.locked === true

    Repeater {
        model: KeyedModel { keys: root.list.map(w => w.id) }

        Item {
            id: card
            required property string key
            readonly property var entry: root.byId[key] ?? null
            readonly property var opts: entry ? root.optionsOf(entry) : ({})
            readonly property real size: Widgets.sizeStep(opts.size)
            // Drawn larger than it is: text and shapes in their scalable form,
            // canvases, layers and masks at the size it shows (Theme.renderScale).
            readonly property bool sharpen: size !== 1
            // The size on screen (scaled from the top left corner).
            readonly property real shownW: width * size
            readonly property real shownH: height * size
            // Where it holds on to (Widgets.placeOf).
            readonly property bool guest: !!entry && root.guests.some(g => g.id === entry.id)
            readonly property var placed: !entry ? ({ x: 0, y: 0 })
                : guest ? Widgets.guestPlace(entry, root.guests, root.width, root.height, root.topEdge, root.bottomEdge, shownW, shownH)
                : Widgets.placeOf(entry, root.width, root.height, shownW, shownH, root.topEdge, root.bottomEdge)
            readonly property var spot: root.keepClear.length > 0 ? root.clearOf(placed.x, placed.y, shownW, shownH) : placed
            readonly property real homeX: spot.x
            readonly property real homeY: spot.y
            // Media can step aside while nothing plays, notifications while
            // there are none.
            readonly property bool idle: !!entry && ((entry.kind === "media" && opts.hide === true && !Media.available)
                || (entry.kind === "notifs" && opts.empty !== true && Notifs.list.length === 0))

            // Glass context for what is inside (Theme.glassContext): on a
            // glass card its buttons, tracks and switches are glass too.
            readonly property string widgetGlass: opts.look === "liquid" || opts.look === "glass" ? opts.look : ""
            readonly property Item widgetBackdrop: root.backdrop
            readonly property bool widgetLive: root.live && visible && !root.restsNow(entry)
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

            // Behind a clock without a card: the picture, soft and darker.
            Loader {
                anchors.fill: parent
                active: !!card.entry && card.entry.kind === "clock" && view.bare && card.opts.pool === true && !!root.backdrop
                sourceComponent: ClockPool { backdrop: root.backdrop; live: card.widgetLive }
            }
            WidgetCard {
                anchors.fill: parent
                visible: !view.bare
                radius: card.opts.corners === "soft" ? Theme.cornerM : card.opts.corners === "square" ? 4 : Math.min(view.cardRadius, height / 2)
                opts: card.opts
                kind: card.entry ? card.entry.kind : ""
                backdrop: root.backdrop
                area: Qt.rect(card.x, card.y, card.width * card.scale, card.height * card.scale)
                live: root.live && card.visible && !root.restsNow(card.entry)
                hot: root.editable && !card.opts.locked && (grip.drag.active || (card.opts.look === "bare" && grip.containsMouse))
            }

            // Underneath the content: empty parts of the card move it.
            MouseArea {
                id: grip
                anchors.fill: parent
                readonly property bool still: !root.editable || card.opts.locked === true
                acceptedButtons: !root.editable ? Qt.LeftButton : card.opts.locked ? Qt.RightButton : Qt.LeftButton | Qt.RightButton
                hoverEnabled: !still
                drag.target: still ? null : card
                drag.threshold: 6
                drag.minimumX: 8
                drag.maximumX: root.width - card.shownW - 8
                drag.minimumY: root.topEdge
                drag.maximumY: root.bottomEdge - card.shownH
                cursorShape: still ? Qt.ArrowCursor : drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                onPressed: mouse => {
                    root.touched()
                    if (!root.editable) return
                    // The lock screen's editor shows a card's settings beside it.
                    if (mouse.button === Qt.RightButton && root.lockSet) { root.picked(card.key); return }
                    if (mouse.button === Qt.RightButton) {
                        const p = mapToItem(root, mouse.x, mouse.y)
                        menu.x = Math.min(p.x, root.width - menu.width - 12)
                        menu.y = Math.min(p.y, root.height - menu.height - 12)
                        root.menuFor = card.key
                    } else root.menuFor = ""
                }
                onReleased: mouse => {
                    if (still) return
                    if (!drag.active && Math.abs(card.x - card.homeX) + Math.abs(card.y - card.homeY) < 2) {
                        if (mouse.button === Qt.LeftButton) root.picked(card.key)
                        return
                    }
                    const spot = Widgets.anchorAt(card.x, card.y, card.shownW, card.shownH, root.width, root.height, root.topEdge, root.bottomEdge)
                    if (root.lockSet) Widgets.placeLock(card.key, null, spot)
                    else Widgets.placeDesktop(card.key, null, spot)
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
                live: root.live && card.visible && !root.restsNow(card.entry)
            }
            // Picked in the editor.
            Rectangle {
                visible: root.selected === card.key
                anchors.fill: parent
                anchors.margins: -8 / Math.max(0.01, card.scale)
                radius: Math.min(view.cardRadius, height / 2) + 8
                color: "transparent"
                border.width: 3 / Math.max(0.01, card.scale)
                border.color: Theme.primary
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
                    { icon: "widgets", label: Lang.t("Widget settings"), run: () => {
                        if (root.lockSet) root.picked(root.menuFor)
                        else { Shell.widgetEdit = root.menuFor; Shell.openSettings("widgets") } } },
                    { icon: "delete", label: Lang.t("Remove widget"), run: () => root.lockSet ? Widgets.removeLock(root.menuFor) : Widgets.removeDesktop(root.menuFor) }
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
