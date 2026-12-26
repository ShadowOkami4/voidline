import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.applets
import qs.compositor
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Widgets. Top: the live desktop – every screen as it stands, with its
// wallpaper, the bar and the real widgets on it (live data), at a fraction
// of their size; drag them (onto another screen too), click one to change
// it. Then the chosen widget next to where it is, its variants large, how
// all widgets look, the gallery of every widget, and the bar with its
// widgets. Kept in ~/.config/voidline/.widgets.json.
ColumnLayout {
    id: page
    spacing: 32

    // Every screen with its place and size as the compositor has them
    // (like Displays): the shell's own screen list can keep the places it
    // had when it started.
    readonly property var screens: Quickshell.screens.map(s => {
        const o = Compositor.outputs.find(x => x.name === s.name && !x.mirror && !x.disabled)
        return o && o.w > 0 && o.h > 0 ? { name: s.name, model: s.model, x: o.x, y: o.y, width: o.w, height: o.h }
            : { name: s.name, model: s.model, x: s.x, y: s.y, width: s.width, height: s.height }
    })
    readonly property string mainName: Shell.mainScreen ? Shell.mainScreen.name : (screens.length ? screens[0].name : "")
    readonly property bool wide: width >= 980

    // Screens unplugged for a try (the chips under the desktop): shows where
    // their widgets go meanwhile. Nothing is written.
    property var gone: []
    function plugged(name) { return screens.some(s => s.name === name) && !gone.includes(name) }
    // The screen a widget shows on: its own; the main one when none is set
    // or its screen is missing. "*" = every screen.
    function home(e) { return e.screen && e.screen.length > 0 && e.screen !== "*" && plugged(e.screen) ? e.screen : mainName }
    function screensOf(e) { return e.screen === "*" ? screens.filter(s => !gone.includes(s.name)).map(s => s.name) : [home(e)] }
    function borrowed(e) { return !!e.screen && e.screen.length > 0 && e.screen !== "*" && !plugged(e.screen) }
    function screenOf(name) { return screens.find(s => s.name === name) ?? null }
    function upright(s) { return !!s && s.height > s.width }

    // The widget being changed.
    property string chosen: Shell.widgetEdit || (Widgets.desktop.length ? Widgets.desktop[0].id : "")
    Connections {
        target: Shell
        function onWidgetEditChanged() { if (Shell.widgetEdit) { page.chosen = Shell.widgetEdit; Shell.widgetEdit = "" } }
    }
    Component.onCompleted: {
        if (Shell.widgetEdit) { chosen = Shell.widgetEdit; Shell.widgetEdit = "" }
        if (!Wallpapers.engineScanned) Wallpapers.scanEngine()
        Compositor.refreshOutputs()
    }
    readonly property var chosenEntry: Widgets.desktop.find(w => w.id === chosen) ?? null
    onChosenEntryChanged: if (!chosenEntry && Widgets.desktop.length) chosen = Widgets.desktop[0].id
    readonly property string kind: chosenEntry ? chosenEntry.kind : "clock"
    readonly property var info: Widgets.info(kind)
    readonly property var values: chosenEntry ? Widgets.desktopOptions(chosenEntry) : Widgets.optionsFor(kind, {}, "desktop")
    readonly property var variants: info ? (info.options.find(o => o.variant)?.choices ?? []) : []
    readonly property var switches: Widgets.switchesOf(kind, values.style, "desktop")
    // Choices besides the variant (the Playback widget's line, ...): mix
    // and match with every variant.
    readonly property var picks: info ? info.options.filter(o => o.type === "choice" && !o.variant && (!o.where || o.where === "desktop")
        && (!o.only || o.only.includes(values.style))) : []
    function pick(o, id) {
        const c = o.choices.find(x => String(x.value) === String(id))
        if (!c) return
        if (chosenEntry) Widgets.setOption(chosen, o.key, c.value)
        else { const nid = Widgets.addDesktop(kind, "", { [o.key]: c.value }); if (nid) chosen = nid }
    }
    // Several of a kind can stand on the desktop: they get their number.
    function nameOf(e) {
        if (!e) return ""
        const label = (Widgets.info(e.kind) || {}).label || e.kind
        const same = Widgets.desktop.filter(w => w.kind === e.kind)
        return same.length > 1 ? label + " " + (same.findIndex(w => w.id === e.id) + 1) : label
    }
    readonly property var siblings: chosenEntry ? Widgets.desktop.filter(w => w.kind === chosenEntry.kind) : []
    // Another of the chosen one: same options, same screen, a little offset.
    function addAnother() {
        const e = chosenEntry
        const id = e ? Widgets.addDesktop(e.kind, e.screen || "", e.options || {}) : Widgets.addDesktop(kind, "")
        if (id) { chosen = id; snack(Lang.t("Added · drag it where you want it")) }
    }

    // The bar widget whose settings are open below the bar: the one clicked,
    // else the first in the bar.
    property string barKind: ""
    readonly property var barKinds: Widgets.kinds.filter(k => k.bar).map(k => k.kind)
    readonly property string barShown: barKinds.includes(barKind) ? barKind : (Widgets.bar[0] ?? "media")
    readonly property var barInfo: Widgets.info(barShown)
    readonly property var barValues: Widgets.barOptions(barShown)
    readonly property bool barIn: Widgets.bar.includes(barShown)
    readonly property var barAll: Widgets.optionsOf(barShown, "bar")
    readonly property var barLooks: (barAll.find(o => o.key === "look") || {}).choices || []
    readonly property var barCardKeys: barAll.filter(o => o.key.startsWith("card")).map(o => o.key)
    // What the card a click opens shows: the bar options, with the card's own.
    readonly property var barCardValues: Object.assign({}, barValues, barValues.cardLine !== undefined ? { line: barValues.cardLine, lyrics: barValues.cardLyrics } : {})
    function setVariant(v) {
        if (chosenEntry) Widgets.setOption(chosen, "style", v)
        else { const id = Widgets.addDesktop(kind, "", { style: v }); if (id) chosen = id }
    }
    function flip(o) {
        if (!chosenEntry) return
        const on = values[o.key] !== false
        if (!Widgets.canSwitch(kind, values, o.key, !on)) { snack(Lang.t("One has to stay on")); return }
        Widgets.setOption(chosen, o.key, !on)
    }
    function lockIds(k) { return Widgets.lock.filter(w => w.kind === k).map(w => w.id) }
    function setLock(k, on) {
        // The same card, as it is here; placed in Settings > Lock screen.
        if (on) Widgets.addLock(k, "", (chosenEntry && chosenEntry.kind === k && chosenEntry.options) || {})
        else lockIds(k).forEach(id => Widgets.removeLock(id))
    }

    property string snackText: ""
    function snack(t) { snackText = t; snackTimer.restart() }
    Timer { id: snackTimer; interval: 2600; onTriggered: page.snackText = "" }

    function wallpaperOf(name) {
        const engine = Config.engineOf(Config.entryFor(name))
        if (engine) { const it = Wallpapers.engineItem(engine); return it && it.preview ? "file://" + it.preview : "" }
        const s = screenOf(name)
        return Config.wallpaper.length > 0 && s ? "file://" + Config.wallpaperFor(s) : ""
    }
    readonly property string mainPaper: wallpaperOf(mainName)
    readonly property string anchorWords: {
        const e = chosenEntry
        if (!e) return ""
        if (borrowed(e)) return Lang.t("%1 is unplugged. Meanwhile the widget shows on %2 and goes back by itself as soon as it is there again.", e.screen, mainName)
        const p = Widgets.anchorOf(e)
        const where = ({ tl: Lang.t("the top left corner"), tc: Lang.t("the middle of the top"), tr: Lang.t("the top right corner"),
            ml: Lang.t("the middle of the left side"), mc: Lang.t("the middle"), mr: Lang.t("the middle of the right side"),
            bl: Lang.t("the bottom left corner"), bc: Lang.t("the middle of the bottom"), br: Lang.t("the bottom right corner") })[p.a]
        const parts = [p.a[1] !== "c" ? Lang.t("%1 px to the side", Math.abs(p.dx)) : "",
                       p.a[0] !== "m" ? (p.a[0] === "t" && Style.barEdge === "top" ? Lang.t("%1 px below the bar", Math.max(0, p.dy - Style.barHeight)) : Lang.t("%1 px from the edge", Math.abs(p.dy))) : ""].filter(x => x)
        return (e.screen === "*" ? Lang.t("Holds on to %1 of every screen", where) : Lang.t("Holds on to %1 of %2", where, home(e)))
            + (p.a === "mc" ? "." : ": " + parts.join(", ") + ".") + " " + Lang.t("If the resolution changes, it stays there.")
    }

    // The bar widget under the pointer (its card below): the bars show it.
    property string barHover: ""

    // ---- parts ------------------------------------------------------------------------------
    // A widget drawn live, shrunk to fit its box (never enlarged past
    // `most`). A picture only: it takes no clicks.
    component Live: Item {
        id: lv
        property string kind: ""
        property var options: ({})
        property real most: 1
        // False: a still picture (the clock stands, nothing is fetched).
        property bool running: true
        // Natural size: of the widget while it is built, else of its picture.
        property real stillW: 1
        property real stillH: 1
        readonly property real natW: Math.max(1, faces.item ? faces.item.width : stillW)
        readonly property real natH: Math.max(1, faces.item ? faces.item.height : stillH)
        readonly property real k: Math.min(most, width / natW, height / natH)
        // A still preview is drawn once, kept as a picture, and the widget
        // behind it is let go: a page has dozens of previews, and each live
        // one holds its own pictures, effects and readers. Hovered or chosen
        // ones are built again and run.
        property url still: ""
        onRunningChanged: if (!running) still = ""
        onOptionsChanged: still = ""
        onKindChanged: still = ""
        // Built a little after the page shows, so opening it does not wait.
        Loader {
            id: faces
            // Takes the face's size; centred in the Live, scaled about its middle.
            x: (lv.width - lv.natW) / 2
            y: (lv.height - lv.natH) / 2
            active: lv.running || lv.still.toString() === ""
            asynchronous: true
            sourceComponent: faceShape
        }
        Timer {
            interval: 600
            running: !lv.running && lv.visible && faces.status === Loader.Ready && lv.still.toString() === ""
            onTriggered: {
                const f = faces.item
                if (!f || f.width < 1 || f.height < 1) return
                const w = f.width, h = f.height
                f.grabToImage(r => {
                    if (lv.running) return
                    lv.stillW = w; lv.stillH = h
                    lv.still = r.url
                })
            }
        }
        Image {
            visible: !faces.item && lv.still.toString() !== ""
            source: lv.still
            width: lv.natW * lv.k; height: lv.natH * lv.k
            x: (lv.width - width) / 2; y: (lv.height - height) / 2
            smooth: true; mipmap: true
        }
        Component { id: faceShape
        Item {
            id: face
            readonly property bool sharpen: true
            readonly property string widgetGlass: lv.options.look === "liquid" || lv.options.look === "glass" ? lv.options.look : ""
            readonly property Item widgetBackdrop: null
            readonly property bool widgetLive: lv.visible && lv.running
            readonly property real widgetTint: 0.32
            width: Math.max(1, view.width)
            height: Math.max(1, view.height)
            scale: lv.k
            WidgetCard {
                visible: !view.bare
                anchors.fill: parent
                radius: Math.min(view.cardRadius, height / 2)
                opts: lv.options
                kind: lv.kind
                live: lv.visible && lv.running
            }
            WidgetView {
                id: view
                width: item ? item.implicitWidth : 0
                height: item ? item.implicitHeight : 0
                kind: lv.kind
                options: lv.options
                live: lv.visible && lv.running
            }
        }
        }
    }
    // A stage with the wallpaper, faint, for previews.
    component Stage: ClippingRectangle {
        radius: M3.Md.cornerL
        color: M3.Md.surfaceContainerLowest
        Image { anchors.fill: parent; source: page.mainPaper; fillMode: Image.PreserveAspectCrop; sourceSize.width: 600; opacity: 0.6; asynchronous: true }
    }

    // Desktop widgets are drawn with Voidline's own wallpaper.
    Rectangle {
        visible: Config.wallpaper.length === 0
        Layout.fillWidth: true
        implicitHeight: note.implicitHeight + 32
        radius: M3.Md.cornerL
        color: M3.Md.tertiaryContainer
        M3.Txt {
            id: note
            x: 20; y: 16; width: parent.width - 40
            wrapMode: Text.Wrap
            role: "bodyMedium"
            color: M3.Md.tertiaryContainerInk
            text: Lang.t("Desktop widgets need a wallpaper set in Voidline (Wallpaper & colours).")
        }
    }

    // ---- the live desktop: every screen ----------------------------------------------------------
    Rectangle {
        id: d
        Layout.fillWidth: true
        implicitHeight: Math.min(vb.h * (width - 48) / vb.w, view ? 720 : 620) + padTop + padBottom
        radius: M3.Md.cornerXXL
        color: M3.Md.surfaceContainerLow
        clip: true

        readonly property var mons: page.screens
        readonly property var bounds: {
            let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
            mons.forEach(m => { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + m.width); y1 = Math.max(y1, m.y + m.height) })
            return mons.length ? { x: x0, y: y0, w: x1 - x0, h: y1 - y0 } : { x: 0, y: 0, w: 1920, h: 1080 }
        }
        readonly property real padTop: 72
        readonly property real padBottom: 104
        // "" = every screen; a name zooms in on that screen.
        property string view: ""
        readonly property var vb: {
            const m = page.screenOf(view)
            if (!m) return bounds
            const g = 40
            return { x: m.x - g, y: m.y - g, w: m.width + 2 * g, h: m.height + 2 * g }
        }
        readonly property real k: Math.max(0.01, Math.min((width - 48) / vb.w, (height - padTop - padBottom) / vb.h))
        readonly property real sx: (width - vb.w * k) / 2 - (vb.x - bounds.x) * k
        readonly property real sy: padTop + (height - padTop - padBottom - vb.h * k) / 2 - (vb.y - bounds.y) * k
        // Previews run while the desktop can be seen and nothing is being
        // dragged; a drag moves one still picture.
        property bool moving: false
        readonly property bool live: inView && !moving
        property Item chosenCard: null
        // Live only while it can be seen.
        readonly property var viewport: {
            let f = page.parent
            while (f && f.contentY === undefined) f = f.parent
            return f
        }
        readonly property bool inView: visible && (!viewport || viewport.contentY < mapToItem(viewport.contentItem, 0, height).y)

        // The free area of a screen, as the desktop keeps it (DesktopWidgets).
        function topOf(m) { return 8 + (Style.barEdge === "top" && !Config.barHidden.includes(m.name) ? Style.barHeight : 0) }
        function bottomOf(m) { return m.height - 8 - (Style.barEdge === "bottom" && !Config.barHidden.includes(m.name) ? Style.barHeight : 0) - (Style.dock ? Style.dockHeight + 8 : 0) }
        // Top left of a w×h widget on screen `name`, in stage coordinates.
        // Borrowed ones (their screen is missing) line up in the middle of
        // the main screen's right edge, so they never land on its own widgets.
        function spot(e, name, w, h) {
            const m = page.screenOf(name)
            if (!m) return { x: 0, y: 0 }
            const p = page.borrowed(e)
                ? Widgets.guestPlace(e, Widgets.desktop.filter(q => page.borrowed(q)), m.width, m.height, topOf(m), bottomOf(m), w, h)
                : Widgets.placeOf(e, m.width, m.height, w, h, topOf(m), bottomOf(m))
            return { x: m.x - bounds.x + p.x, y: m.y - bounds.y + p.y }
        }
        // After a drag: the screen under the widget's middle, and the
        // nearest corner or edge to hold on to.
        function drop(e, sx, sy, w, h) {
            const cx = sx + bounds.x + w / 2, cy = sy + bounds.y + h / 2
            let best = null, dist = 1e12
            mons.forEach(m => {
                if (page.gone.includes(m.name)) return
                const ddx = Math.max(m.x - cx, 0, cx - (m.x + m.width)), ddy = Math.max(m.y - cy, 0, cy - (m.y + m.height))
                const dd = ddx * ddx + ddy * ddy
                if (dd < dist) { dist = dd; best = m }
            })
            if (!best) return
            const lx = sx + bounds.x - best.x, ly = sy + bounds.y - best.y
            Widgets.placeDesktop(e.id, e.screen === "*" ? "*" : best.name,
                Widgets.anchorAt(lx, ly, w, h, best.width, best.height, topOf(best), bottomOf(best)))
        }

        Item {
            id: port
            y: d.padTop - 10
            width: d.width; height: d.height - d.padTop + 10 - 64
            clip: true
            Item {
                id: stage
                x: d.sx
                y: d.sy - port.y
                width: d.bounds.w; height: d.bounds.h
                scale: d.k
                transformOrigin: Item.TopLeft

                // ---- screens ----
                Repeater {
                    model: d.mons
                    Item {
                        id: scr
                        required property var modelData
                        readonly property bool off: page.gone.includes(modelData.name)
                        x: modelData.x - d.bounds.x; y: modelData.y - d.bounds.y
                        width: modelData.width; height: modelData.height
                        Rectangle {
                            anchors.fill: parent
                            color: M3.Md.surfaceContainerLowest
                            clip: true
                            opacity: scr.off ? 0.28 : 1
                            Behavior on opacity { NumberAnimation { duration: M3.Md.medium4 } }
                            Image { anchors.fill: parent; source: page.wallpaperOf(scr.modelData.name); fillMode: Image.PreserveAspectCrop; sourceSize.width: 720; asynchronous: true }
                            // Only the bar of the style in use is built.
                            Loader {
                                active: Style.voidline && !Config.barHidden.includes(scr.modelData.name)
                                anchors.fill: parent
                                sourceComponent: BarPreview {
                                    h: Style.barHeight
                                    frame: Style.framed; frameWidth: Style.frameWidth
                                    highlight: page.barHover
                                    live: d.live
                                }
                            }
                            Loader {
                                active: !Style.voidline && !Config.barHidden.includes(scr.modelData.name)
                                anchors.fill: parent
                                sourceComponent: DesktopChrome {
                                    factor: 1
                                    chips: true
                                    live: d.live
                                    highlight: page.barHover
                                }
                            }
                        }
                        Rectangle {
                            anchors.fill: parent; anchors.margins: -6
                            color: "transparent"
                            radius: 18
                            border.width: 6
                            border.color: scr.off ? M3.Md.outline : page.chosenEntry && page.home(page.chosenEntry) === scr.modelData.name ? M3.Md.primary : M3.Md.alpha(M3.Md.surfaceInk, 0.18)
                        }
                        Column {
                            visible: scr.off
                            anchors.centerIn: parent
                            spacing: 20
                            M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "link_off"; size: 140; color: M3.Md.surfaceInk }
                            M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Lang.t("Unplugged"); font.pixelSize: 88; font.weight: Font.DemiBold; color: M3.Md.surfaceInk }
                        }
                    }
                }

                // ---- guides for the chosen widget: what it holds on to ----
                Item {
                    id: guide
                    readonly property var e: page.chosenEntry
                    readonly property Item card: d.chosenCard
                    visible: !!e && !!card && !card.dragging && !page.borrowed(e)
                    readonly property var m: e ? page.screenOf(page.home(e)) : null
                    readonly property real mx: m ? m.x - d.bounds.x : 0
                    readonly property real my: m ? m.y - d.bounds.y : 0
                    readonly property real mw: m ? m.width : 0
                    readonly property real mh: m ? m.height : 0
                    readonly property real edge: m ? d.topOf(m) : 0
                    readonly property string a: e ? Widgets.anchorOf(e).a : "tl"
                    readonly property real lw: 2 / d.k
                    z: 5
                    Rectangle {   // from the held side to the card
                        visible: !!guide.card && guide.a[1] !== "c"
                        color: M3.Md.primary
                        height: guide.lw
                        y: guide.card ? guide.card.y + guide.card.height / 2 : 0
                        x: !guide.card ? 0 : guide.a[1] === "l" ? guide.mx : guide.card.x + guide.card.width
                        width: !guide.card ? 0 : guide.a[1] === "l" ? guide.card.x - guide.mx : guide.mx + guide.mw - guide.card.x - guide.card.width
                    }
                    Rectangle {   // centre line when it holds on to the middle
                        visible: !!guide.card && guide.a[1] === "c"
                        color: M3.Md.alpha(M3.Md.primary, 0.8)
                        width: guide.lw; x: guide.mx + guide.mw / 2
                        y: guide.my + guide.edge; height: guide.mh - guide.edge
                    }
                    Rectangle {
                        visible: !!guide.card && guide.a[0] !== "m"
                        color: M3.Md.primary
                        width: guide.lw
                        x: guide.card ? guide.card.x + guide.card.width / 2 : 0
                        y: !guide.card ? 0 : guide.a[0] === "t" ? guide.my + guide.edge : guide.card.y + guide.card.height
                        height: !guide.card ? 0 : guide.a[0] === "t" ? guide.card.y - guide.my - guide.edge : guide.my + guide.mh - guide.card.y - guide.card.height
                    }
                    Rectangle {
                        visible: !!guide.card && guide.a[0] === "m"
                        color: M3.Md.alpha(M3.Md.primary, 0.8)
                        height: guide.lw; y: guide.my + guide.mh / 2
                        x: guide.mx; width: guide.mw
                    }
                    Rectangle {   // the point it holds on to
                        visible: !!guide.card
                        width: 26 / d.k; height: width; radius: width / 2
                        color: M3.Md.primary
                        border.width: 3 / d.k; border.color: M3.Md.primaryInk
                        x: guide.mx + ({ l: 0, c: guide.mw / 2, r: guide.mw })[guide.a[1]] - width / 2
                        y: guide.my + ({ t: guide.edge, m: guide.mh / 2, b: guide.mh })[guide.a[0]] - height / 2
                    }
                }

                // ---- widgets ----
                Repeater {
                    model: KeyedModel { keys: Widgets.desktop.map(w => w.id) }
                    Item {
                        id: group
                        required property string key
                        readonly property var entry: Widgets.desktop.find(w => w.id === key) ?? null
                        readonly property var opts: entry ? Widgets.desktopOptions(entry) : ({})
                        Repeater {
                            model: group.entry ? page.screensOf(group.entry) : []
                            Item {
                                id: holder
                                required property string modelData
                                readonly property bool primary: modelData === page.home(group.entry)
                                readonly property bool borrowed: primary && page.borrowed(group.entry)
                                readonly property bool on: page.chosen === group.key
                                readonly property bool dragging: grip.drag.active
                                onDraggingChanged: d.moving = dragging
                                readonly property var at: d.spot(group.entry, modelData, width, height)
                                readonly property bool idle: group.entry.kind === "media" && group.opts.hide === true && !Media.available && !on
                                function claim() { if (primary && on) d.chosenCard = holder }
                                Component.onCompleted: claim()
                                onOnChanged: claim()
                                Component.onDestruction: if (d.chosenCard === holder) d.chosenCard = null
                                x: at.x; y: at.y
                                z: dragging ? 20 : on ? 10 : 1
                                width: face.width
                                height: face.height
                                opacity: idle ? 0.35 : primary ? 1 : 0.9

                                Item {
                                    id: face
                                    readonly property bool sharpen: true
                                    readonly property string widgetGlass: group.opts.look === "liquid" || group.opts.look === "glass" ? group.opts.look : ""
                                    readonly property Item widgetBackdrop: null
                                    readonly property bool widgetLive: d.live
                                    readonly property real widgetTint: 0.32
                                    width: cardView.width
                                    height: cardView.height
                                    WidgetCard {
                                        anchors.fill: parent
                                        visible: !cardView.bare
                                        radius: Math.min(cardView.cardRadius, height / 2)
                                        opts: group.opts
                                        kind: group.entry ? group.entry.kind : ""
                                        live: d.live
                                    }
                                    WidgetView {
                                        id: cardView
                                        width: item ? item.implicitWidth : 0
                                        height: item ? item.implicitHeight : 0
                                        kind: group.entry ? group.entry.kind : ""
                                        widgetId: group.key
                                        options: group.opts
                                        live: d.live
                                    }
                                }
                                Rectangle {   // chosen; copies and borrowed ones marked
                                    visible: holder.on || holder.borrowed || !holder.primary
                                    anchors.fill: parent; anchors.margins: -12
                                    radius: M3.Md.cornerXXL + 12
                                    color: holder.borrowed ? M3.Md.alpha(M3.Md.tertiary, 0.12) : "transparent"
                                    border.width: holder.on && holder.primary ? 6 : 4
                                    border.color: holder.borrowed ? M3.Md.tertiary : holder.primary ? M3.Md.primary : M3.Md.alpha(M3.Md.primary, 0.55)
                                }
                                Rectangle {   // a tag for copies and borrowed ones
                                    visible: holder.borrowed || !holder.primary
                                    anchors { left: parent.left; bottom: parent.top; bottomMargin: 22 }
                                    height: 56; radius: 28
                                    width: tagRow.implicitWidth + 40
                                    color: holder.borrowed ? M3.Md.tertiaryContainer : M3.Md.secondaryContainer
                                    Row {
                                        id: tagRow
                                        anchors.centerIn: parent
                                        spacing: 10
                                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; size: 36; name: holder.borrowed ? "link_off" : "content_copy"; color: holder.borrowed ? M3.Md.tertiaryContainerInk : M3.Md.secondaryContainerInk }
                                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 34; font.weight: Font.DemiBold
                                            color: holder.borrowed ? M3.Md.tertiaryContainerInk : M3.Md.secondaryContainerInk
                                            text: holder.borrowed ? Lang.t("Waiting for %1", group.entry.screen) : Lang.t("A copy") }
                                    }
                                }
                                MouseArea {
                                    id: grip
                                    anchors.fill: parent
                                    enabled: holder.primary
                                    cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                    drag.target: holder
                                    drag.threshold: 4
                                    drag.minimumX: 0; drag.maximumX: d.bounds.w - holder.width
                                    drag.minimumY: 0; drag.maximumY: d.bounds.h - holder.height
                                    onPressed: page.chosen = group.key
                                    onReleased: {
                                        if (drag.active || Math.abs(holder.x - holder.at.x) + Math.abs(holder.y - holder.at.y) > 1)
                                            d.drop(group.entry, holder.x, holder.y, holder.width, holder.height)
                                        holder.x = Qt.binding(() => holder.at.x)
                                        holder.y = Qt.binding(() => holder.at.y)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // ---- names under the screens ----
            Repeater {
                model: d.mons
                Rectangle {
                    required property var modelData
                    readonly property bool main: modelData.name === page.mainName
                    readonly property bool off: page.gone.includes(modelData.name)
                    // Another screen right below: the name sits inside, at the bottom.
                    readonly property bool covered: d.mons.some(o => o.name !== modelData.name && Math.abs(o.y - (modelData.y + modelData.height)) < 4
                        && o.x < modelData.x + modelData.width && o.x + o.width > modelData.x)
                    x: stage.x + (modelData.x - d.bounds.x + modelData.width / 2) * d.k - width / 2
                    y: stage.y + (modelData.y - d.bounds.y + modelData.height) * d.k + (covered ? -height - 14 : 10)
                    height: 28; radius: 14
                    width: nm.implicitWidth + 22
                    color: off ? M3.Md.surfaceContainerHighest : main ? M3.Md.primary : M3.Md.alpha(M3.Md.inverseSurface, 0.88)
                    M3.Txt { id: nm; anchors.centerIn: parent; role: "labelMedium"
                        color: parent.off ? M3.Md.surfaceVariantInk : parent.main ? M3.Md.primaryInk : M3.Md.inverseSurfaceInk
                        text: parent.modelData.name + (parent.main ? " · " + Lang.t("Main") : "") + (page.upright(parent.modelData) ? " · " + Lang.t("upright") : "") }
                }
            }
        }
        Row {
            x: 20; y: 18
            spacing: 12
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: Lang.t("The desktop") }
            M3.Segmented {
                value: d.view
                options: [{ id: "", label: Lang.t("All"), icon: "view_quilt" }].concat(d.mons.map(m => ({ id: m.name, label: m.name })))
                onPicked: id => d.view = id
            }
        }
        Row {
            anchors { left: parent.left; leftMargin: 20; bottom: parent.bottom; bottomMargin: 18 }
            spacing: 8
            visible: d.mons.length > 1
            Repeater {
                model: d.mons
                M3.Chip {
                    required property var modelData
                    icon: page.gone.includes(modelData.name) ? "link_off" : page.upright(modelData) ? "stay_current_portrait" : "desktop_windows"
                    text: modelData.name
                    selected: !page.gone.includes(modelData.name)
                    onClicked: {
                        if (modelData.name === page.mainName) { page.snack(Lang.t("The main screen stays plugged in")); return }
                        page.gone = selected ? page.gone.concat([modelData.name]) : page.gone.filter(n => n !== modelData.name)
                    }
                }
            }
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: "  " + Lang.t("Try unplugging") }
        }
        Rectangle {
            anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
            width: hint.implicitWidth + 24; height: 32; radius: 16
            color: M3.Md.alpha(M3.Md.inverseSurface, 0.9)
            M3.Txt { id: hint; anchors.centerIn: parent; role: "labelMedium"; color: M3.Md.inverseSurfaceInk
                text: page.snackText || (Widgets.desktop.length ? Lang.t("Live · drag, onto another screen too") : Lang.t("Nothing on the desktop yet · add one below")) }
        }
    }

    // ---- the chosen widget, and where it is ---------------------------------------------------
    Grid {
        id: top
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 24
        readonly property real side: page.wide ? (width - columnSpacing) / 2 : width

        M3.Card {
            width: top.side
            height: page.wide ? Math.max(screensCard.height, opts.height + 48) : opts.height + 48
            variant: "low"
            Column {
                id: opts
                x: 24; y: 24; width: parent.width - 48
                spacing: 14
                Row {
                    spacing: 12
                    Blob { size: 52; lobes: 9; fill: M3.Md.primaryContainer
                        M3.Icon { anchors.centerIn: parent; name: page.info ? page.info.icon : "widgets"; filled: true; color: M3.Md.primaryContainerInk } }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { role: "titleLarge"; text: page.chosenEntry ? page.nameOf(page.chosenEntry) : (page.info ? page.info.label : "") }
                        M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: page.chosenEntry ? (page.info ? page.info.hint : "") : Lang.t("Not on the desktop") }
                    }
                }
                // Several of this kind: pick which one.
                Flow {
                    visible: page.siblings.length > 1
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: page.siblings
                        M3.Chip {
                            required property var modelData
                            text: page.nameOf(modelData) + " · " + page.home(modelData)
                            icon: "widgets"
                            selected: modelData.id === page.chosen
                            onClicked: page.chosen = modelData.id
                        }
                    }
                }
                M3.Txt { visible: page.variants.length > 0; role: "labelLarge"; text: Lang.t("Variant") }
                Grid {
                    id: vg
                    width: parent.width
                    columns: page.variants.length > 4 ? 3 : 2; spacing: 8
                    Repeater {
                        model: page.variants
                        M3.Interactive {
                            id: vt
                            required property var modelData
                            readonly property bool on: page.values.style === modelData.value
                            width: (vg.width - 8 * (vg.columns - 1)) / vg.columns; height: vg.columns > 2 ? 96 : 112
                            restRadius: on ? M3.Md.cornerXL : M3.Md.cornerM; pressedRadius: M3.Md.cornerS
                            color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
                            onClicked: page.setVariant(modelData.value)
                            Live {
                                x: 8; y: 8; width: parent.width - 16; height: parent.height - 40
                                running: vt.on || vt.hovered
                                kind: page.kind
                                options: Object.assign({}, page.values, { style: vt.modelData.value })
                            }
                            Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 } spacing: 4
                                M3.Icon { visible: vt.on; name: "check"; size: 16; color: M3.Md.secondaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                                M3.Txt { role: "labelLarge"; text: vt.modelData.label; color: vt.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter } }
                        }
                    }
                }
                M3.Txt { visible: page.switches.length > 0; role: "labelLarge"; text: page.info && page.info.atLeastOne ? Lang.t("Show (at least one)") : Lang.t("Show") }
                Flow {
                    visible: page.switches.length > 0
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: page.switches
                        M3.Chip {
                            required property var modelData
                            text: modelData.label; icon: modelData.icon
                            selected: page.values[modelData.key] !== false
                            onClicked: page.flip(modelData)
                        }
                    }
                }
                Repeater {
                    model: page.picks
                    Column {
                        id: pk
                        required property var modelData
                        width: opts.width
                        spacing: 8
                        M3.Txt { role: "labelLarge"; text: pk.modelData.label }
                        M3.Segmented {
                            width: parent.width; fill: true
                            value: String(page.values[pk.modelData.key])
                            options: pk.modelData.choices.map(c => ({ id: String(c.value), label: c.label }))
                            onPicked: id => page.pick(pk.modelData, id)
                        }
                    }
                }
                // What a switch sends somewhere (lyrics): said where it is switched.
                Repeater {
                    model: page.switches.filter(o => o.hint && page.values[o.key] === true)
                    M3.Txt { required property var modelData; width: opts.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                        text: modelData.label + ": " + modelData.hint }
                }
                // A look of its own, just for this widget.
                M3.ListGroup {
                    width: parent.width
                    visible: !!page.chosenEntry
                    M3.ListItem { color: M3.Md.surfaceContainerHigh; icon: "palette"; accent: 1; lobes: 9; headline: Lang.t("Own look")
                        supporting: Lang.t("Background, colours, corners and size just for this one")
                        toggle: true; checked: page.values.own === true
                        onClicked: Widgets.setOption(page.chosen, "own", !checked) }
                    M3.ListItem { color: M3.Md.surfaceContainerHigh; icon: "push_pin"; accent: 3; lobes: 6; headline: Lang.t("Lock in place")
                        supporting: Lang.t("It can not be dragged by accident")
                        toggle: true; checked: page.values.locked === true
                        onClicked: Widgets.setOption(page.chosen, "locked", !checked) }
                }
                WidgetOptionList {
                    width: parent.width
                    visible: !!page.chosenEntry && page.values.own === true
                    list: Widgets.cardOptions.filter(o => o.key !== "locked" && (o.key !== "look" || true))
                        .map(o => o.key === "look" && !Widgets.glassLab ? Object.assign({}, o, { choices: o.choices.filter(c => c.value !== "liquid") }) : o)
                    values: page.values
                    onChanged: (key, value) => Widgets.setOption(page.chosen, key, value)
                }
                M3.ListGroup {
                    width: parent.width
                    visible: !!page.chosenEntry
                    // Not offered for widgets that show something private.
                    M3.ListItem { visible: Widgets.lockKinds.includes(page.kind); color: M3.Md.surfaceContainerHigh; icon: "lock"; accent: 4; lobes: 5; headline: Lang.t("Lock screen"); toggle: true
                        checked: page.lockIds(page.kind).length > 0
                        onClicked: page.setLock(page.kind, !checked) }
                    M3.ListItem { color: M3.Md.surfaceContainerHigh; icon: "pause_circle"; accent: 2; lobes: 4; headline: Lang.t("Rests at fullscreen"); toggle: true
                        supporting: Config.gameStillWidgets ? "" : Lang.t("Off for all widgets in Games")
                        checked: Widgets.restsAtFullscreen(page.chosenEntry)
                        onClicked: Widgets.setOption(page.chosen, "rest", !checked) }
                }
                Row {
                    visible: !!page.chosenEntry
                    spacing: 8
                    M3.Button { variant: "tonal"; icon: "library_add"; text: Lang.t("Add another")
                        onClicked: page.addAnother() }
                    M3.Button { variant: "text"; icon: "delete"; text: Lang.t("Remove from the desktop")
                        onClicked: { const id = page.chosen; page.chosen = ""; Widgets.removeDesktop(id) } }
                }
                M3.Button { visible: !page.chosenEntry; variant: "tonal"; icon: "add"; text: Lang.t("Add to the desktop")
                    onClicked: { const id = Widgets.addDesktop(page.kind, ""); if (id) page.chosen = id } }
            }
        }

        // ---- where it is: screen, what it holds on to, every screen ----
        M3.Card {
            id: screensCard
            width: top.side
            height: sc.height + 48
            variant: "low"
            Column {
                id: sc
                x: 24; y: 24; width: parent.width - 48
                spacing: 14
                M3.Txt { role: "titleLarge"; text: Lang.t("Screen") }
                M3.Segmented {
                    width: parent.width; fill: true
                    value: page.chosenEntry ? (page.chosenEntry.screen === "*" ? "*" : page.home(page.chosenEntry)) : ""
                    options: page.screens.map(m => ({ id: m.name, label: m.name, icon: page.upright(m) ? "stay_current_portrait" : "desktop_windows" })).concat([{ id: "*", label: Lang.t("All"), icon: "select_all" }])
                    onPicked: id => { if (page.chosenEntry) Widgets.setScreen(page.chosen, id) }
                }
                Rectangle {
                    visible: !!page.chosenEntry
                    width: parent.width; height: holdRow.implicitHeight + 28
                    radius: M3.Md.cornerL
                    color: page.chosenEntry && page.borrowed(page.chosenEntry) ? M3.Md.tertiaryContainer : M3.Md.surfaceContainerHigh
                    Row {
                        id: holdRow
                        x: 16; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 32
                        spacing: 14
                        Blob { id: hb; size: 44; lobes: 6; fill: M3.Md.primaryContainer
                            M3.Icon { anchors.centerIn: parent; name: "anchor"; size: 22; color: M3.Md.primaryContainerInk } }
                        M3.Txt {
                            width: parent.width - hb.width - 14
                            anchors.verticalCenter: parent.verticalCenter
                            wrapMode: Text.WordWrap
                            role: "bodyMedium"
                            text: page.anchorWords
                        }
                    }
                }
                M3.Txt { role: "labelLarge"; text: Lang.t("All screens") }
                M3.ListGroup {
                    width: parent.width
                    Repeater {
                        model: page.screens
                        M3.ListItem {
                            required property var modelData
                            required property int index
                            readonly property bool off: page.gone.includes(modelData.name)
                            readonly property bool main: modelData.name === page.mainName
                            readonly property var mine: Widgets.desktop.filter(p => p.screen === "*" || page.home(p) === modelData.name)
                            color: M3.Md.surfaceContainerHigh
                            icon: off ? "link_off" : page.upright(modelData) ? "stay_current_portrait" : "desktop_windows"
                            accent: main ? 0 : index + 1; lobes: main ? 9 : 5
                            headline: modelData.name + (modelData.model ? " · " + modelData.model : "") + (main ? " · " + Lang.t("Main") : "")
                            supporting: off ? Lang.t("Unplugged · %1 widgets waiting", Widgets.desktop.filter(p => p.screen === modelData.name).length)
                                : mine.length ? mine.map(p => (Widgets.info(p.kind) || {}).label + (page.borrowed(p) ? " (" + Lang.t("borrowed") + ")" : "")).join(", ") : Lang.t("No widgets")
                            value: off ? "" : String(mine.length)
                            onClicked: { const w = mine.find(p => p.screen !== "*"); if (w) page.chosen = w.id }
                        }
                    }
                }
                M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("Until now a widget without a screen counted for the main screen, and one on an unplugged screen was gone. Now each has its screen and its corner, and if a screen is missing, the main screen borrows its widgets.") }
            }
        }
    }

    // ---- every variant of the chosen widget, at a size you can judge ----
    Column {
        Layout.fillWidth: true
        spacing: 8
        visible: page.variants.length > 0
        M3.Section { title: Lang.t("Variants · %1", page.info ? page.info.label : "") }
        Row {
            id: vrow
            width: parent.width
            spacing: 12
            readonly property int n: Math.max(1, page.variants.length)
            Repeater {
                model: page.variants
                M3.Interactive {
                    id: vb
                    required property var modelData
                    readonly property bool on: page.values.style === modelData.value
                    width: (vrow.width - vrow.spacing * (vrow.n - 1)) / vrow.n
                    height: 300
                    restRadius: M3.Md.cornerXL; pressedRadius: M3.Md.cornerL
                    color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainerLow
                    onClicked: page.setVariant(modelData.value)
                    Stage {
                        x: 8; y: 8; width: parent.width - 16; height: 240
                        Live {
                            anchors.fill: parent; anchors.margins: 14
                            most: 0.9
                            running: vb.hovered || vb.on
                            kind: page.kind
                            options: Object.assign({}, page.values, { style: vb.modelData.value })
                        }
                    }
                    Row { x: 20; y: 258; spacing: 6
                        M3.Icon { visible: vb.on; name: "check"; size: 18; color: M3.Md.secondaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                        M3.Txt { role: "titleSmall"; text: vb.modelData.label; color: vb.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter } }
                }
            }
        }
    }

    // ---- look ----
    Column {
        Layout.fillWidth: true
        spacing: 8
        M3.Section { title: Lang.t("How all widgets look") }
        Rectangle {
            width: parent.width; height: 88
            radius: M3.Md.cornerXL; color: M3.Md.surfaceContainer
            M3.Segmented {
                x: 20; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; fill: true
                value: Widgets.look; onPicked: id => Widgets.setLook(id)
                options: [{ id: "expressive", label: "Material 3 Expressive", icon: "interests" }, { id: "frosted", label: Lang.t("Frosted"), icon: "blur_on" }]
                    .concat(Widgets.glassLab ? [{ id: "liquid", label: Lang.t("Liquid glass"), icon: "water_drop" }] : [])
            }
        }
        M3.ListGroup {
            width: parent.width
            M3.ListItem {
                icon: "science"; accent: 5; lobes: 9
                headline: Lang.t("Liquid glass (experimental)")
                supporting: Lang.t("Clear glass with a light rim. Costs graphics power, can flicker.")
                toggle: true; checked: Widgets.glassLab
                onClicked: { const on = !Widgets.glassLab; Widgets.setGlassLab(on); if (on) Widgets.setLook("liquid") }
            }
        }
    }

    // ---- gallery ----
    Column {
        Layout.fillWidth: true
        spacing: 8
        M3.Section { title: Lang.t("All widgets") }
        Grid {
            id: gal
            width: parent.width
            columns: page.wide ? 4 : 2
            spacing: 12
            Repeater {
                // The battery only where there is one.
                // Lock screen only kinds (notifications) are not for the desktop.
                model: Widgets.kinds.filter(k => !k.lockOnly && (k.kind !== "battery" || Battery.available))
                M3.Interactive {
                    id: gi
                    required property var modelData
                    readonly property var placed: Widgets.desktop.filter(w => w.kind === modelData.kind)
                    readonly property bool used: placed.length > 0
                    readonly property int count: (modelData.options.find(o => o.variant)?.choices ?? []).length
                    width: (gal.width - gal.spacing * (gal.columns - 1)) / gal.columns
                    height: 236
                    restRadius: M3.Md.cornerXL; pressedRadius: M3.Md.cornerL
                    color: M3.Md.surfaceContainerLow
                    // A click shows the one there (or puts one there); + always adds another.
                    onClicked: {
                        if (used) { page.chosen = placed[0].id; return }
                        const id = Widgets.addDesktop(modelData.kind, ""); if (id) page.chosen = id
                    }
                    Stage {
                        x: 8; y: 8; width: parent.width - 16; height: 164
                        Live {
                            anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 12; anchors.topMargin: 10; anchors.bottomMargin: 10
                            most: 0.75
                            running: gi.hovered
                            kind: gi.modelData.kind
                            options: Widgets.optionsFor(gi.modelData.kind, {}, "desktop")
                        }
                    }
                    M3.Txt { x: 20; y: 184; role: "titleSmall"; text: gi.modelData.label }
                    M3.Txt { x: 20; y: 204; width: parent.width - 80; role: "bodySmall"; color: M3.Md.surfaceVariantInk; elide: Text.ElideRight
                        text: (gi.used ? (gi.placed.length > 1 ? Lang.t("%1 on your desktop", gi.placed.length) : Lang.t("On your desktop")) : gi.modelData.hint) + " · " + Lang.t("%1 variants", gi.count) }
                    M3.IconButton { anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 10 }
                        icon: gi.used ? "library_add" : "add"; tip: gi.used ? Lang.t("Add another") : Lang.t("Add")
                        onClicked: { const id = Widgets.addDesktop(gi.modelData.kind, ""); if (id) { page.chosen = id; page.snack(Lang.t("Added · drag it where you want it")) } } }
                }
            }
        }
    }

    // ---- bar ----
    Column {
        Layout.fillWidth: true
        spacing: 8
        M3.Section { title: Lang.t("Bar") }
        ClippingRectangle {
            id: barBox
            // The bar is drawn as narrow as its widgets allow (the gaps
            // between left, middle and right shrink), so in a small window
            // the chips stay readable instead of shrinking with a whole
            // 1920-pixel bar.
            readonly property real need: voidBar.item ? voidBar.item.need : 1200
            readonly property real span: Math.min(1920, Math.max(width / 0.85, need))
            readonly property real factor: width / span
            width: parent.width; height: 140 * factor
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerLowest
            Image { anchors.fill: parent; source: page.mainPaper; fillMode: Image.PreserveAspectCrop; sourceSize.width: 1600; asynchronous: true }
            Item {
                width: barBox.span; height: 140
                scale: barBox.factor
                transformOrigin: Item.TopLeft
                clip: true
                // Only the one in use is built, after the page shows.
                Loader { id: voidBar; active: Style.voidline; asynchronous: true
                    sourceComponent: BarPreview { width: barBox.span; height: 1080; h: Math.max(52, Style.barHeight); frame: Style.framed; frameWidth: Style.frameWidth; highlight: page.barHover } }
                // The bar at the bottom (Windows style): its bottom strip.
                Loader { active: !Style.voidline; asynchronous: true; y: Style.barEdge === "bottom" ? 140 - 1080 : 0
                    sourceComponent: DesktopChrome { width: barBox.span; height: 1080; factor: 1; chips: true; highlight: page.barHover } }
            }
        }
        // Each bar widget up close, on a piece of bar: a click opens its
        // settings below; the corner button puts it in the bar or takes it out.
        Grid {
            id: closeups
            width: parent.width
            columns: page.wide ? 4 : 2
            spacing: 8
            Repeater {
                model: [{ k: "media", t: Lang.t("Playback"), s: Lang.t("Round cover, the title over a wave") }, { k: "system", t: Lang.t("System load"), s: Lang.t("A cookie with the chip, the load bold, the heat small") },
                        { k: "weather", t: Lang.t("Weather"), s: Lang.t("The symbol in a cookie, high and low stacked") }, { k: "record", t: Lang.t("Screen recording"), s: Lang.t("Screen or OBS, red only while recording") },
                        { k: "power", t: Lang.t("Power mode"), s: Lang.t("Three buttons, the chosen one wide") }, { k: "phone", t: Lang.t("Phone"), s: Lang.t("The battery as a short bar") },
                        { k: "calendar", t: Lang.t("Agenda"), s: Lang.t("The date in a cookie, the next event") }, { k: "storage", t: Lang.t("Storage"), s: Lang.t("Free space, a small bar") }]
                    .concat(Widgets.bar.includes("timer") ? [{ k: "timer", t: Lang.t("Timer"), s: Lang.t("The time left, bold") }] : [])
                M3.Interactive {
                    id: cu
                    required property var modelData
                    readonly property bool inBar: Widgets.bar.includes(modelData.k)
                    readonly property bool open: page.barShown === modelData.k
                    width: (closeups.width - closeups.spacing * (closeups.columns - 1)) / closeups.columns
                    height: 150
                    restRadius: open ? M3.Md.cornerXL : M3.Md.cornerL; pressedRadius: M3.Md.cornerM
                    color: open ? M3.Md.secondaryContainer : M3.Md.surfaceContainerLow
                    onClicked: page.barKind = modelData.k
                    onHoveredChanged: page.barHover = hovered ? modelData.k : (page.barHover === modelData.k ? "" : page.barHover)
                    Rectangle {
                        x: 8; y: 8; width: parent.width - 16; height: 84
                        radius: M3.Md.cornerM
                        color: M3.Md.surfaceContainer
                        Loader { anchors.centerIn: parent; asynchronous: true
                            sourceComponent: BarChip { enabled: false; live: closeups.visible; kind: cu.modelData.k; sample: cu.modelData.k === "record"; ch: 32; width: implicitWidth; scale: Math.min(1.7, (cu.width - 36) / Math.max(1, implicitWidth)) } }
                    }
                    M3.Txt { x: 16; y: 102; role: "titleSmall"; text: cu.modelData.t; color: cu.open ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk }
                    M3.Txt { x: 16; y: 122; width: parent.width - 64; role: "bodySmall"; color: cu.open ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk; text: cu.inBar ? Lang.t("In the bar") : cu.modelData.s; elide: Text.ElideRight }
                    M3.IconButton { anchors { right: parent.right; rightMargin: 8; bottom: parent.bottom; bottomMargin: 6 }
                        icon: cu.inBar ? "check_circle" : "add_circle"; tip: cu.inBar ? Lang.t("Take out of the bar") : Lang.t("Put in the bar")
                        onClicked: { page.barKind = cu.modelData.k; cu.inBar ? Widgets.removeBar(cu.modelData.k) : Widgets.addBar(cu.modelData.k) } }
                }
            }
        }

        // ---- the chosen bar widget: its chip, and the card a click opens ----
        Grid {
            id: barEdit
            width: parent.width
            topPadding: 8
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 24
            readonly property real side: page.wide ? (width - columnSpacing) / 2 : width

            M3.Card {
                width: barEdit.side
                height: page.wide ? Math.max(chipCol.height, cardCol.height) + 48 : chipCol.height + 48
                variant: "low"
                Column {
                    id: chipCol
                    x: 24; y: 24; width: parent.width - 48
                    spacing: 14
                    Row {
                        spacing: 12
                        Blob { size: 52; lobes: 6; fill: M3.Md.tertiaryContainer
                            M3.Icon { anchors.centerIn: parent; name: page.barInfo ? page.barInfo.icon : "widgets"; filled: true; color: M3.Md.tertiaryContainerInk } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            M3.Txt { role: "titleLarge"; text: (page.barInfo ? page.barInfo.label : "") + " · " + Lang.t("In the bar") }
                            M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk
                                text: page.barIn ? Lang.t("The chip, as it sits in the bar") : Lang.t("Not in the bar yet") }
                        }
                    }
                    // The chip as it is now, bigger.
                    Rectangle {
                        width: parent.width; height: 76
                        radius: M3.Md.cornerL
                        color: M3.Md.barColor
                        BarChip { enabled: false; live: barEdit.visible; anchors.centerIn: parent; kind: page.barShown; options: page.barValues; ch: 34; width: implicitWidth
                            scale: Math.min(1.5, (parent.width - 24) / Math.max(1, implicitWidth)) }
                    }
                    M3.Txt { role: "labelLarge"; text: Lang.t("Place in the bar") }
                    M3.Segmented {
                        width: parent.width; fill: true
                        value: page.barValues.zone
                        options: [{ id: "left", label: Lang.t("Left"), icon: "align_horizontal_left" }, { id: "center", label: Lang.t("Middle"), icon: "align_horizontal_center" }, { id: "right", label: Lang.t("Right"), icon: "align_horizontal_right" }]
                        onPicked: id => Widgets.setBarOption(page.barShown, "zone", id)
                    }
                    // Looks of the chip, each drawn.
                    M3.Txt { visible: page.barLooks.length > 0; role: "labelLarge"; text: Lang.t("Look") }
                    Grid {
                        id: lookGrid
                        visible: page.barLooks.length > 0
                        width: parent.width
                        columns: 2; spacing: 8
                        Repeater {
                            model: page.barLooks
                            M3.Interactive {
                                id: lk
                                required property var modelData
                                readonly property bool on: page.barValues.look === modelData.value
                                width: (lookGrid.width - 8) / 2; height: 84
                                restRadius: on ? M3.Md.cornerXL : M3.Md.cornerM; pressedRadius: M3.Md.cornerS
                                color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
                                onClicked: Widgets.setBarOption(page.barShown, "look", modelData.value)
                                Item { x: 8; y: 6; width: parent.width - 16; height: 46
                                    Loader { anchors.centerIn: parent; asynchronous: true
                                        sourceComponent: BarChip { enabled: false; live: barEdit.visible; kind: page.barShown; ch: 30; width: implicitWidth
                                            options: Object.assign({}, page.barValues, { look: lk.modelData.value })
                                            scale: Math.min(1, (lk.width - 16) / Math.max(1, implicitWidth)) } } }
                                Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 } spacing: 4
                                    M3.Icon { visible: lk.on; name: "check"; size: 16; color: M3.Md.secondaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                                    M3.Txt { role: "labelLarge"; text: lk.modelData.label; color: lk.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter } }
                            }
                        }
                    }
                    WidgetOptionList {
                        width: parent.width
                        list: page.barAll.filter(o => !o.variant && !["zone", "look"].includes(o.key) && !page.barCardKeys.includes(o.key))
                        values: page.barValues
                        onChanged: (key, value) => Widgets.setBarOption(page.barShown, key, value)
                    }
                    M3.Button {
                        variant: page.barIn ? "text" : "tonal"
                        icon: page.barIn ? "remove_circle" : "add_circle"
                        text: page.barIn ? Lang.t("Take out of the bar") : Lang.t("Put in the bar")
                        onClicked: page.barIn ? Widgets.removeBar(page.barShown) : Widgets.addBar(page.barShown)
                    }
                }
            }

            // The card a click on the chip opens.
            M3.Card {
                width: barEdit.side
                height: page.wide ? Math.max(chipCol.height, cardCol.height) + 48 : cardCol.height + 48
                variant: "low"
                Column {
                    id: cardCol
                    x: 24; y: 24; width: parent.width - 48
                    spacing: 14
                    M3.Txt { role: "titleLarge"; text: Lang.t("The card it opens") }
                    M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                        text: Lang.t("A click on the chip opens its full view under it. It has its own variant, so the chip can stay small.") }
                    Grid {
                        id: cardGrid
                        readonly property var choices: page.barInfo ? (page.barInfo.options.find(o => o.variant)?.choices ?? []) : []
                        visible: choices.length > 0
                        width: parent.width
                        columns: choices.length > 4 ? 3 : 2; spacing: 8
                        Repeater {
                            model: cardGrid.choices
                            M3.Interactive {
                                id: cv
                                required property var modelData
                                readonly property bool on: page.barValues.style === modelData.value
                                width: (cardGrid.width - 8 * (cardGrid.columns - 1)) / cardGrid.columns; height: 132
                                restRadius: on ? M3.Md.cornerXL : M3.Md.cornerM; pressedRadius: M3.Md.cornerS
                                color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
                                onClicked: Widgets.setBarOption(page.barShown, "style", modelData.value)
                                Live {
                                    x: 8; y: 8; width: parent.width - 16; height: parent.height - 40
                                    kind: page.barShown
                                    running: cv.hovered || cv.on
                                    options: Object.assign({}, page.barCardValues, { style: cv.modelData.value })
                                }
                                Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 } spacing: 4
                                    M3.Icon { visible: cv.on; name: "check"; size: 16; color: M3.Md.secondaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                                    M3.Txt { role: "labelLarge"; text: cv.modelData.label; color: cv.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter } }
                            }
                        }
                    }
                    WidgetOptionList {
                        width: parent.width
                        list: page.barAll.filter(o => page.barCardKeys.includes(o.key))
                        values: page.barValues
                        onChanged: (key, value) => Widgets.setBarOption(page.barShown, key, value)
                    }
                }
            }
        }
        M3.Txt { x: 16; width: parent.width - 32; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
            text: Style.voidline ? Lang.t("The bar stays the Voidline bar: the clock left, apps and workspaces in the middle, tray and status right. New are only the widgets in it – compact chips with a shaped symbol and a bold number. A click on a card opens its settings; the round button puts it in the bar or takes it out.")
                : Lang.t("The bar stays as your style has it. New are only the widgets in it – compact chips with a shaped symbol and a bold number. A click on a card opens its settings; the round button puts it in the bar or takes it out.") }
    }
}
