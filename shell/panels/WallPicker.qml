import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Hintergrund wählen (Super + W): a sheet over the bottom of the screen. The
// desktop above stays in sight and shows the picture in focus at once (only
// its still, see Shell.wallPreview), so you see it with your windows and
// widgets before you take it. Top right: the screens as they are arranged –
// one, several or all get the picture. Right: the colours the picture gives;
// the one picked becomes the accent. Nothing is saved until "Apply"; Esc
// goes back to what was. The Workshop tab searches the Steam Workshop of
// Wallpaper Engine (with a Steam Web API key): your subscriptions from
// disk, by the age ratings chosen (Everyone unless changed, Mature only
// after confirming 18+ once); subscribing is left to Steam.
Item {
    id: w
    anchors.fill: parent

    property bool open: false
    property real progress: open ? 1 : 0
    // Moves like the shell's panels (PanelSurface): the sheet slides up out
    // of the bottom edge with the spatial spring, half see-through until it
    // has arrived, and its sections arrive one after the other (shown).
    // Closing fades it back down with the effects curve.
    Behavior on progress {
        NumberAnimation {
            duration: w.open ? Motion.spatialSlow : Motion.effectsSlow
            easing.type: Easing.BezierSpline
            easing.bezierCurve: w.open ? Motion.spatialCurve : Motion.effectsSlowCurve
        }
    }
    readonly property bool showing: progress > 0.001
    property real reveal: 0
    NumberAnimation { id: arrive; target: w; property: "reveal"; from: 0; to: 1; duration: Math.max(1, 900 * Motion.scale) }
    // As PanelSurface.shown: give a section `opacity: w.arrived(n)`, n rising.
    function arrived(step) {
        const t = Math.max(0, Math.min(1, (reveal - step * 0.075) / 0.4))
        return 1 - Math.pow(1 - t, 3)
    }

    visible: showing

    // ---- what there is ----------------------------------------------------------------
    function nice(path) {
        let n = path.slice(path.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "").replace(/^voidline[-_]/i, "").replace(/[-_]+/g, " ")
        return n.charAt(0).toUpperCase() + n.slice(1)
    }
    readonly property var walls: Wallpapers.files.map(f => ({ kind: "image", name: nice(f), still: f, choice: { kind: "image", still: f } }))
        .concat(Wallpapers.live.map(l => ({ kind: "live", name: l.name, still: l.preview, choice: { kind: "live", live: l.id, still: l.preview } })))
        .concat(Wallpapers.engineReady.map(i => ({ kind: "engine", name: i.title, still: Wallpapers.shotOf(i), item: i, choice: Wallpapers.engineChoice(i) })))
    property string filter: "all"
    readonly property bool ws: filter === "workshop"
    property string search: ""
    readonly property var shown: walls.filter(x => (filter === "all" || filter === "workshop" || x.kind === filter)
        && (search === "" || String(x.name).toLowerCase().includes(search.toLowerCase())))
    property int focusAt: 0
    readonly property var cur: ws ? (wsRes ? null : wsCur) : (shown.length ? shown[Math.max(0, Math.min(focusAt, shown.length - 1))] : null)
    readonly property string curEntry: cur ? Wallpapers.entryOf(cur.choice) : ""
    readonly property string curKey: cur ? Config.keyOf(curEntry) : ""

    // ---- for which screens --------------------------------------------------------------
    readonly property var mons: Compositor.outputs.length > 0 ? Compositor.outputs
        : Quickshell.screens.map(s => ({ name: s.name, x: s.x, y: s.y, w: s.width, h: s.height, transform: 0 }))
    property var targets: ["*"]
    function aimed(n) { return targets.includes("*") || targets.includes(n) }
    function aim(n) {
        if (n === "*") { targets = ["*"]; return }
        let t = targets.includes("*") ? [] : targets.slice()
        t = t.includes(n) ? t.filter(x => x !== n) : t.concat([n])
        targets = t.length === 0 || t.length === mons.length ? ["*"] : t
    }
    // Tab: all, then each screen alone.
    function nextAim() {
        const order = ["*"].concat(mons.map(m => m.name))
        const at = targets.includes("*") ? 0 : order.indexOf(targets[0])
        const n = order[(at + 1) % order.length]
        targets = [n]
    }
    readonly property bool liveBlocked: !!cur && cur.kind === "live" && !targets.includes("*")
    // The theme takes its colours from the first screen's picture.
    readonly property string themeScreen: Quickshell.screens[0]?.name ?? ""
    readonly property bool coloursCount: targets.includes("*") || targets.includes(themeScreen)
    readonly property var aimSize: {
        const m = mons.find(x => targets.includes("*") ? x.name === (Shell.mainScreen?.name ?? "") : targets.includes(x.name)) || mons[0]
        return m ? m.w + " × " + m.h : ""
    }
    readonly property string aimTag: { const m = aimSize.split(" × "); return m.length === 2 ? m[0] + " x " + m[1] : "" }

    // ---- colours of the picture in focus (as Theme ranks them) --------------------------
    ColorQuantizer {
        id: quant
        source: w.open && w.cur && w.cur.still ? "file://" + w.cur.still : ""
        depth: 3
        rescaleSize: 64
    }
    // The picture's own seeds (what the theme would pick, by index), then
    // neighbours of the first one's hue up to four: those become a fixed accent.
    readonly property var seeds: quant.colors.length ? Theme.rankSeeds(quant.colors) : []
    readonly property var colours: {
        const res = seeds.slice(0, 4)
        if (!res.length) return res
        const b = M3.Md.lchOf(res[0])
        for (const turn of [60, 180, 300]) {
            if (res.length >= 4) break
            res.push(M3.Md.tone({ h: (b.h + turn) % 360, c: Math.max(b.c, 30) }, Math.max(40, Math.min(70, b.l))))
        }
        return res
    }
    property int colourAt: 0
    property bool takeColour: true

    // A wallpaper's own sound and the frame rate of moving ones.
    property bool soundOff: true
    property int fps: Config.liveFps
    onCurKeyChanged: soundOff = !Config.wpGet(curKey, "sound", false)

    // ---- the trial on the desktop -------------------------------------------------------
    function showTrial() {
        Shell.wallPreview = open && cur && cur.still ? { still: cur.still, screens: targets.slice() } : null
    }
    onCurChanged: { colourAt = 0; showTrial() }
    onTargetsChanged: showTrial()
    readonly property bool trying: !!cur && cur.still !== "" && curEntry !== Config.entryFor(targets.includes("*") ? themeScreen : targets[0])

    onOpenChanged: {
        if (open) arrive.restart()
        if (open) {
            // Again each time: what Steam downloaded since shows up.
            Wallpapers.scanEngine()
            if (Wallpapers.files.length === 0 || !Wallpapers.liveScanned) Wallpapers.refresh()
            Wallpapers.checkKeys()
            filter = "all"; search = ""; searchBox.text = ""; targets = ["*"]; takeColour = Config.wallpaperColors; fps = Config.liveFps
            const now = Config.entryFor(Shell.here()?.name ?? "")
            focusAt = Math.max(0, shown.findIndex(x => Wallpapers.entryOf(x.choice) === now))
            lane.positionViewAtIndex(Math.max(0, focusAt - 1), ListView.Beginning)
            w.forceActiveFocus()
        }
        showTrial()
    }
    Component.onDestruction: Shell.wallPreview = null

    function apply() {
        if (ws && wsRes) {
            Wallpapers.subscribe(wsRes, true, targets.slice())
            return
        }
        if (!cur || liveBlocked) return
        const e = curEntry
        if (!Wallpapers.applyTo(targets, e)) return
        if (coloursCount && takeColour && colourAt < seeds.length) {
            Config.wallpaperColors = true
            Config.wallPick = colourAt
        } else if (coloursCount && takeColour && colourAt < colours.length) {
            Config.wallpaperColors = false
            Config.accent = Theme.hex(colours[colourAt]).toUpperCase()
        } else if (coloursCount) Config.wallpaperColors = false
        if (curKey) Config.wpSet(curKey, "sound", !soundOff)
        Config.liveFps = fps
        Shell.close()
    }

    focus: open
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { Shell.close(); event.accepted = true }
        else if (event.key === Qt.Key_Left) { focusAt = Math.max(0, focusAt - 1); event.accepted = true }
        else if (event.key === Qt.Key_Right) { focusAt = Math.min(shown.length - 1, focusAt + 1); event.accepted = true }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { apply(); event.accepted = true }
        else if (event.key === Qt.Key_Tab) { nextAim(); event.accepted = true }
        else if (event.key === Qt.Key_Delete && !ws && Wallpapers.removal(cur) !== "") { removing = cur; event.accepted = true }
        // printable keys start a search (not Escape, Tab or other control characters)
        else if (event.text.length === 1 && event.text.charCodeAt(0) >= 32 && event.text.trim() !== "" && !(event.modifiers & Qt.ControlModifier)) {
            if (ws) wsSearch.input.forceActiveFocus(); else searchBox.input.forceActiveFocus()
            const box = ws ? wsSearch : searchBox
            box.text += event.text
            event.accepted = true
        }
    }

    // ---- "trying" note, top right ---------------------------------------------------------
    Rectangle {
        anchors { right: parent.right; rightMargin: 40 }
        y: 28
        visible: w.trying
        opacity: w.arrived(6)
        transform: Translate { y: (1 - w.arrived(6)) * -16 }
        width: pv.implicitWidth + 32; height: 44; radius: 22
        color: M3.Md.alpha(M3.Md.inverseSurface, 0.9)
        Row { id: pv; anchors.centerIn: parent; spacing: 10
            M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "visibility"; size: 20; color: M3.Md.inverseSurfaceInk }
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: M3.Md.inverseSurfaceInk; text: Lang.t("Preview · not applied yet") } }
    }

    // ---- the sheet ------------------------------------------------------------------------
    Rectangle {
        id: sheet
        x: 32
        width: parent.width - 64
        height: Math.min(parent.height - 64, w.ws ? 796 : 528)
        // slides up out of the bottom edge
        y: parent.height - height - 32 + (1 - w.progress) * (height + 48)
        opacity: Math.min(1, w.progress * 1.6)
        Behavior on height { NumberAnimation { duration: 500 * Motion.scale; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
        radius: 44
        // see-through while it travels, the desktop showing through
        color: M3.Md.alpha(M3.Md.surfaceContainerLow, 0.62 + 0.35 * Math.min(1, w.progress))
        readonly property real side: 420
        // Clicks on the sheet stay on it.
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: w.forceActiveFocus() }

        // header: title, kinds, search
        Row {
            x: 40; y: 32
            spacing: 12
            opacity: w.arrived(1)
            transform: Translate { y: (1 - w.arrived(1)) * 16 }
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineSmall"; text: Lang.t("Wallpaper"); rightPadding: 16 }
            // the kinds: one connected group
            TabGroup {
                anchors.verticalCenter: parent.verticalCenter
                size: 48
                alpha: 1
                role: "titleSmall"
                value: w.filter
                options: [{ id: "all", label: Lang.t("All") }, { id: "image", label: Lang.t("Pictures") }, { id: "live", label: Lang.t("Live") },
                          { id: "engine", label: "Wallpaper Engine" }, { id: "workshop", label: "Workshop", icon: "storefront" }]
                    .map(o => Object.assign(o, { n: o.id === "workshop" ? -1 : w.walls.filter(x => o.id === "all" || x.kind === o.id).length }))
                onPicked: id => {
                    w.filter = id; w.focusAt = 0; w.forceActiveFocus()
                    if (id === "workshop" && Wallpapers.workshopKey && Wallpapers.workshopItems.length === 0) w.runSearch()
                }
            }
            Rectangle {
                id: searchBox
                visible: !w.ws
                property alias text: sIn.text
                readonly property alias input: sIn
                anchors.verticalCenter: parent.verticalCenter
                width: 300; height: 48; radius: 24
                color: M3.Md.surfaceContainerHighest
                border.width: sIn.activeFocus ? 2 : 0; border.color: M3.Md.primary
                M3.Icon { id: sIcon; x: 18; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: M3.Md.surfaceVariantInk }
                TextInput {
                    id: sIn
                    anchors { left: sIcon.right; leftMargin: 12; right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
                    color: M3.Md.surfaceInk; font.family: M3.Md.font; font.pixelSize: 16; clip: true
                    onTextChanged: { w.search = text; w.focusAt = 0 }
                    Keys.onReturnPressed: w.apply()
                    Keys.onEscapePressed: event => { if (text) text = ""; else w.forceActiveFocus() }
                    Keys.onDownPressed: w.forceActiveFocus()
                    M3.Txt { visible: !sIn.text; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("Search") }
                }
            }
        }

        // which screens: drawn as they are arranged
        M3.Txt { x: sheet.width - sheet.side; y: 60; role: "titleMedium"; text: Lang.t("For"); opacity: w.arrived(2) }
        Item {
            id: aimBox
            x: sheet.width - sheet.side + 44; y: 24
            width: sheet.side - 84; height: 100
            opacity: w.arrived(2)
            transform: Translate { y: (1 - w.arrived(2)) * 16 }
            readonly property var bounds: {
                let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
                for (const m of w.mons) { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + m.w); y1 = Math.max(y1, m.y + m.h) }
                return w.mons.length ? { x: x0, y: y0, w: x1 - x0, h: y1 - y0 } : { x: 0, y: 0, w: 1, h: 1 }
            }
            readonly property real area: width - allBtn.width - 16
            readonly property real k: Math.min(area / bounds.w, height / bounds.h)
            Repeater {
                model: w.mons
                M3.Interactive {
                    id: mb
                    required property var modelData
                    readonly property bool on: w.aimed(modelData.name)
                    x: (aimBox.area - aimBox.bounds.w * aimBox.k) / 2 + (modelData.x - aimBox.bounds.x) * aimBox.k + 2
                    y: (aimBox.height - aimBox.bounds.h * aimBox.k) / 2 + (modelData.y - aimBox.bounds.y) * aimBox.k + 2
                    width: modelData.w * aimBox.k - 4; height: modelData.h * aimBox.k - 4
                    restRadius: M3.Md.cornerS; pressedRadius: M3.Md.cornerXS
                    color: on ? M3.Md.primary : M3.Md.surfaceContainerHighest
                    ink: on ? M3.Md.primaryInk : M3.Md.surfaceVariantInk
                    Accessible.role: Accessible.CheckBox
                    Accessible.checked: on
                    Accessible.name: modelData.name
                    onClicked: w.aim(modelData.name)
                    M3.Txt { anchors.centerIn: parent; role: "labelMedium"; text: mb.modelData.name; color: mb.ink
                        rotation: (mb.modelData.transform || 0) % 2 ? -90 : 0 }
                }
            }
            M3.Interactive {
                id: allBtn
                readonly property bool on: w.targets.includes("*")
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: 76; height: 48
                restRadius: on ? M3.Md.cornerL : 24; pressedRadius: M3.Md.cornerM
                color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
                ink: on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                onClicked: w.aim("*")
                M3.Txt { anchors.centerIn: parent; role: "titleSmall"; text: Lang.t("All"); color: allBtn.ink }
            }
        }

        // the pictures: a carousel, the one in focus large
        ListView {
            id: lane
            visible: !w.ws
            x: 0; y: 108
            width: sheet.width - sheet.side; height: 340
            orientation: ListView.Horizontal
            clip: true
            spacing: 16
            leftMargin: 40; rightMargin: 40
            readonly property real small: 300
            readonly property real big: 440
            model: w.shown
            currentIndex: w.focusAt
            highlightRangeMode: ListView.ApplyRange
            preferredHighlightBegin: 40 + small + spacing
            preferredHighlightEnd: preferredHighlightBegin + big
            highlightMoveDuration: 400 * Motion.scale
            highlightFollowsCurrentItem: true
            cacheBuffer: 1200
            boundsBehavior: Flickable.StopAtBounds
            delegate: Item {
                id: th
                required property var modelData
                required property int index
                readonly property bool on: index === w.focusAt
                width: on ? lane.big : lane.small
                height: 340
                // cards come in from the right, left to right; once all are
                // in, nothing of that is worked out any more
                readonly property real enter: w.reveal >= 1 ? 1 : w.arrived(3 + 4 * Math.max(0, Math.min(1, (x - lane.contentX) / Math.max(1, lane.width))))
                opacity: enter
                transform: Translate { y: (1 - th.enter) * 24 }
                Behavior on width { NumberAnimation { duration: 400 * Motion.scale; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasizedDecelerate } }
                // The card keeps the large size and is scaled down: growing and
                // shrinking then never redraws its rounded picture (a layer).
                M3.Interactive {
                    id: pic
                    readonly property real k: th.width / lane.big
                    y: (lane.big * 9 / 16 - th.width * 9 / 16) / 2
                    width: lane.big; height: width * 9 / 16
                    transformOrigin: Item.TopLeft
                    scale: k
                    restRadius: (th.on ? M3.Md.cornerXXL : M3.Md.cornerXL) / k; pressedRadius: M3.Md.cornerL / k
                    color: M3.Md.surfaceContainerHigh
                    Accessible.name: th.modelData.name
                    onClicked: { w.focusAt = th.index; w.forceActiveFocus() }
                    Item {
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: M3.RoundMask { radius: pic.radius }
                        Image { anchors.fill: parent; source: th.modelData.still ? "file://" + th.modelData.still : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 480; asynchronous: true; cache: true }
                    }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -7
                        radius: pic.radius + 7
                        color: "transparent"
                        border.width: th.on ? 5 : 0; border.color: M3.Md.primary
                    }
                    Rectangle {   // kind badge
                        visible: th.modelData.kind !== "image"
                        x: 14; y: 14
                        width: kb.implicitWidth + 22; height: 32; radius: 16
                        color: M3.Md.alpha(M3.Md.inverseSurface, 0.88)
                        Row { id: kb; anchors.centerIn: parent; spacing: 6
                            M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: th.modelData.kind === "engine" ? "deployed_code" : "play_circle"; filled: true; size: 18; color: M3.Md.inverseSurfaceInk }
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelMedium"; color: M3.Md.inverseSurfaceInk; text: th.modelData.kind === "engine" ? "Engine" : Lang.t("Live") } }
                    }
                    // Unsubscribe or move to the bin, on the card in front.
                    M3.Interactive {
                        readonly property string how: th.on ? Wallpapers.removal(th.modelData) : ""
                        visible: how !== ""
                        anchors { right: parent.right; top: parent.top; margins: 14 }
                        width: 40; height: 40
                        color: M3.Md.alpha(M3.Md.inverseSurface, 0.88); ink: M3.Md.inverseSurfaceInk
                        tip: how === "unsubscribe" ? Lang.t("Unsubscribe") : Lang.t("Move to the bin")
                        onClicked: w.removing = th.modelData
                        M3.Icon { anchors.centerIn: parent; name: parent.how === "unsubscribe" ? "remove_circle" : "delete"; size: 20; color: M3.Md.inverseSurfaceInk }
                    }
                }
                M3.Txt {
                    y: pic.y + pic.height * pic.k + 14
                    width: parent.width
                    elide: Text.ElideRight
                    role: th.on ? "titleMedium" : "titleSmall"
                    color: th.on ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk
                    text: th.modelData.name || Lang.t("Untitled")
                }
            }
            M3.Txt {
                visible: w.shown.length === 0
                anchors.centerIn: parent
                role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                text: w.search ? Lang.t("Nothing matches “%1”.", w.search)
                    : w.filter === "engine" && !Wallpapers.engineScanned ? Lang.t("Looking for Wallpaper Engine…")
                    : Lang.t("Nothing here yet.")
            }
        }

        // right: colours from the picture, the wallpaper's own settings
        Column {
            visible: !w.ws
            opacity: w.arrived(4)
            transform: Translate { y: (1 - w.arrived(4)) * 16 }
            x: sheet.width - sheet.side; y: 150
            width: sheet.side - 40
            spacing: 16
            M3.Txt { visible: w.coloursCount; role: "titleMedium"; text: Lang.t("Colours from the picture") }
            Row {
                visible: w.coloursCount
                spacing: 14
                Repeater {
                    model: w.colours
                    M3.Interactive {
                        id: sw
                        required property var modelData
                        required property int index
                        readonly property bool on: w.takeColour && w.colourAt === index
                        width: 72; height: 72
                        restRadius: on ? M3.Md.cornerL : 36; pressedRadius: M3.Md.cornerM
                        color: modelData
                        Accessible.name: Lang.t("Scheme %1", index + 1)
                        onClicked: { w.colourAt = index; w.takeColour = true }
                        M3.Icon { visible: sw.on; anchors.centerIn: parent; name: "check"; size: 30; color: Theme.hsl(sw.modelData).l > 0.6 ? "#1a1a1a" : "#ffffff" }
                    }
                }
            }
            Rectangle {
                visible: w.coloursCount
                width: parent.width; height: 64; radius: M3.Md.cornerL
                color: M3.Md.surfaceContainerHigh
                M3.Txt { x: 20; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: Lang.t("Accent from the picture") }
                M3.Switch { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; checked: w.takeColour; onToggled: w.takeColour = !w.takeColour }
            }
            Flow {
                visible: !!w.cur && w.cur.kind === "engine"
                width: parent.width; spacing: 8
                M3.Chip { icon: "volume_off"; text: Lang.t("Sound off"); selected: w.soundOff; onClicked: w.soundOff = !w.soundOff }
                M3.Chip { icon: "speed"; text: w.fps >= 60 ? Lang.t("Frame rate free") : Lang.t("%1 fps", w.fps); selected: w.fps >= 60
                    onClicked: w.fps = w.fps >= 60 ? 15 : w.fps >= 30 ? 60 : 30 }
                M3.Chip { icon: "tune"; text: Lang.t("More"); onClicked: Shell.openSettings("colours") }
            }
            M3.Txt {
                visible: !w.cur || w.cur.kind !== "engine" || w.liveBlocked
                width: parent.width; wrapMode: Text.WordWrap
                role: "bodyMedium"; color: w.liveBlocked ? M3.Md.error : M3.Md.surfaceVariantInk
                text: w.liveBlocked ? Lang.t("Live wallpapers are for all screens. Choose All to use it.")
                    : w.targets.includes("*") ? Lang.t("For all screens.")
                    : Lang.t("Only for %1; the others keep their picture.", w.targets.join(Lang.t(" and ")))
            }
        }

        // ---- Steam Workshop for Wallpaper Engine ----
        property var wsTypes: ["Scene", "Video"]
        property var wsTags: []
        property bool wsFit: true
        property string wsSort: "top"
        function toggle(list, t) { return list.includes(t) ? list.filter(x => x !== t) : list.concat([t]) }
        Item {
            id: wsView
            visible: w.ws
            opacity: w.arrived(2)
            transform: Translate { y: (1 - w.arrived(2)) * 16 }
            x: 40; y: 100
            width: sheet.width - sheet.side - 80; height: sheet.height - 200
            Row {
                spacing: 12
                Rectangle {
                    id: wsSearch
                    property alias text: wsIn.text
                    readonly property alias input: wsIn
                    width: 560; height: 52; radius: 26
                    color: M3.Md.surfaceContainerHighest
                    border.width: wsIn.activeFocus ? 2 : 0; border.color: M3.Md.primary
                    M3.Icon { id: wsIcon; x: 20; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: M3.Md.surfaceVariantInk }
                    TextInput {
                        id: wsIn
                        anchors { left: wsIcon.right; leftMargin: 12; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                        color: M3.Md.surfaceInk; font.family: M3.Md.font; font.pixelSize: 16; clip: true
                        Keys.onReturnPressed: w.runSearch()
                        Keys.onEscapePressed: event => { if (text) text = ""; else w.forceActiveFocus() }
                        M3.Txt { visible: !wsIn.text; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("Search the Workshop") }
                    }
                }
                M3.Segmented {
                    anchors.verticalCenter: parent.verticalCenter
                    value: sheet.wsSort
                    options: [{ id: "top", label: Lang.t("Popular"), icon: "trending_up" }, { id: "new", label: Lang.t("New"), icon: "new_releases" }, { id: "subs", label: Lang.t("Most subscribed"), icon: "group" }]
                    onPicked: id => { sheet.wsSort = id; w.runSearch() }
                }
            }
            Flow {
                y: 68; width: parent.width
                spacing: 8
                Repeater {
                    model: [{ t: "Scene", l: Lang.t("Scene") }, { t: "Video", l: Lang.t("Video") }, { t: "Web", l: Lang.t("Web") }]
                    M3.Chip { required property var modelData; text: modelData.l; selected: sheet.wsTypes.includes(modelData.t)
                        onClicked: { sheet.wsTypes = sheet.toggle(sheet.wsTypes, modelData.t); w.runSearch() } }
                }
                Rectangle { width: 1; height: 32; color: M3.Md.outlineVariant }
                Repeater {
                    model: [{ t: "Anime", l: "Anime" }, { t: "Game", l: Lang.t("Games") }, { t: "Nature", l: Lang.t("Nature") }, { t: "Retro", l: "Retro" },
                            { t: "Technology", l: Lang.t("Technology") }, { t: "Abstract", l: Lang.t("Abstract") }, { t: "Pixel art", l: "Pixel" }]
                    M3.Chip { required property var modelData; text: modelData.l; selected: sheet.wsTags.includes(modelData.t)
                        onClicked: { sheet.wsTags = sheet.toggle(sheet.wsTags, modelData.t); w.runSearch() } }
                }
                Rectangle { width: 1; height: 32; color: M3.Md.outlineVariant }
                // The age ratings, as in Wallpaper Engine; at least one stays on.
                Repeater {
                    model: [{ t: "Everyone", l: Lang.t("Everyone"), i: "verified_user" }, { t: "Questionable", l: Lang.t("Questionable"), i: "help" },
                            { t: "Mature", l: Lang.t("Mature 18+"), i: "explicit" }]
                    M3.Chip { required property var modelData; icon: modelData.i; text: modelData.l; selected: w.ratings.includes(modelData.t)
                        onClicked: w.toggleRating(modelData.t) }
                }
                M3.Chip { icon: "aspect_ratio"; text: Lang.t("Fits %1", w.aimSize); selected: sheet.wsFit; onClicked: { sheet.wsFit = !sheet.wsFit; w.runSearch() } }
            }
            component Tile: Column {
                id: tile
                property string img: ""
                property bool web: false
                property string title: ""
                property string type: ""
                property bool mine: false
                property bool on: false
                property string pending: ""   // a pending download's state (Wallpapers.pending); not `state`, which is Item's own
                signal picked()
                signal subscribe()
                spacing: 8
                width: 248
                M3.Interactive {
                    id: tf
                    width: 248; height: 140
                    restRadius: M3.Md.cornerXL; pressedRadius: M3.Md.cornerL
                    color: M3.Md.surfaceContainer
                    enabled: tile.title !== ""
                    onClicked: tile.picked()
                    Item {
                        anchors.fill: parent
                        visible: tile.img !== ""
                        layer.enabled: true; layer.effect: M3.RoundMask { radius: M3.Md.cornerXL }
                        Image { anchors.fill: parent; source: !tile.img ? "" : tile.web ? tile.img : "file://" + tile.img; fillMode: Image.PreserveAspectCrop; sourceSize.width: 400; asynchronous: true }
                    }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -6
                        radius: M3.Md.cornerXL + 6
                        color: "transparent"
                        border.width: tile.on ? 4 : 0; border.color: M3.Md.primary
                    }
                    Canvas {
                        visible: tile.img === ""
                        anchors.fill: parent
                        onPaint: { const c = getContext("2d"); c.reset(); c.setLineDash([10, 8]); c.lineWidth = 2; c.strokeStyle = M3.Md.outline; c.beginPath(); c.roundedRect(1, 1, width - 2, height - 2, 28, 28); c.stroke() }
                    }
                    M3.Icon { visible: tile.img === ""; anchors.centerIn: parent; name: "storefront"; size: 32; color: M3.Md.surfaceVariantInk; opacity: 0.7 }
                    Rectangle {
                        visible: tile.type !== ""
                        x: 10; y: 10; width: tt.implicitWidth + 18; height: 28; radius: 14
                        color: M3.Md.alpha(M3.Md.inverseSurface, 0.88)
                        M3.Txt { id: tt; anchors.centerIn: parent; role: "labelMedium"; color: M3.Md.inverseSurfaceInk
                            text: ({ scene: Lang.t("Scene"), video: Lang.t("Video"), web: Lang.t("Web") })[tile.type] || tile.type }
                    }
                    M3.Interactive {
                        id: subBtn
                        anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
                        width: sb.implicitWidth + 24; height: 32
                        restRadius: 16; pressedRadius: M3.Md.cornerS
                        readonly property bool calm: tile.mine || tile.pending !== ""
                        color: calm ? M3.Md.secondaryContainer : M3.Md.primary
                        ink: calm ? M3.Md.secondaryContainerInk : M3.Md.primaryInk
                        opacity: tile.img === "" ? 0.45 : 1
                        enabled: tile.img !== ""
                        onClicked: tile.subscribe()
                        Row { id: sb; anchors.centerIn: parent; spacing: 6
                            M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: tile.mine ? (subBtn.hovered ? "remove_circle" : "check") : tile.pending === "failed" ? "error" : tile.pending !== "" ? "downloading" : "add"; size: 18; color: parent.parent.ink }
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: parent.parent.ink; text: tile.mine ? (subBtn.hovered ? Lang.t("Unsubscribe") : Lang.t("Subscribed")) : tile.pending !== "" ? w.stateText(tile.pending) : Lang.t("Subscribe") } }
                    }
                }
                M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleSmall"; color: tile.img ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk; text: tile.title || Lang.t("Search result") }
            }
            M3.Txt { y: 132; role: "titleMedium"; text: Lang.t("Subscribed · %1", w.subscribed.length) }
            ListView {
                y: 166
                width: parent.width; height: 190
                orientation: ListView.Horizontal
                spacing: 16
                clip: true
                model: w.subscribed
                delegate: Tile {
                    required property var modelData
                    required property int index
                    img: Wallpapers.shotOf(modelData); title: modelData.title || Lang.t("Untitled"); type: modelData.kind; mine: true
                    on: !w.wsRes && w.wsAt === index
                    onPicked: { w.wsRes = null; w.wsAt = index }
                    onSubscribe: w.removing = { kind: "engine", name: modelData.title, item: modelData }
                }
            }
            M3.Txt { y: 368; role: "titleMedium"
                text: Lang.t("In the Workshop · %1", wsIn.text ? "„" + wsIn.text + "“" : ({ top: Lang.t("Popular"), new: Lang.t("New"), subs: Lang.t("Most subscribed") })[sheet.wsSort]) }
            ListView {
                y: 402
                width: parent.width; height: 190
                orientation: ListView.Horizontal
                spacing: 16
                clip: true
                readonly property var mineIds: Wallpapers.engineItems.map(i => i.id)
                model: Wallpapers.workshopKey && Wallpapers.workshopItems.length > 0 ? w.wsResults : 5
                delegate: Tile {
                    required property var modelData
                    readonly property bool real: typeof modelData === "object"
                    img: real ? modelData.preview : ""; web: true
                    title: real ? modelData.title : ""
                    type: real ? modelData.type : ""
                    mine: real && ListView.view.mineIds.includes(modelData.id)
                    pending: real ? (Wallpapers.pending.find(p => p.id === modelData.id)?.state ?? "") : ""
                    on: real && !!w.wsRes && w.wsRes.id === modelData.id
                    onPicked: if (real) w.wsRes = modelData
                    onSubscribe: if (real && !mine) Wallpapers.subscribe(modelData, false)
                }
            }
            M3.Txt {
                y: 600; width: parent.width; wrapMode: Text.WordWrap
                visible: Wallpapers.workshopBusy || Wallpapers.workshopError !== ""
                role: "bodyMedium"; color: Wallpapers.workshopError ? M3.Md.error : M3.Md.surfaceVariantInk
                text: Wallpapers.workshopBusy ? Lang.t("Searching…")
                    : Wallpapers.workshopError === "network" ? Lang.t("The Workshop cannot be reached right now.")
                    : Wallpapers.workshopError === "denied" ? Lang.t("Steam did not accept the key. Check it in Wallpaper & colours.")
                    : Wallpapers.workshopError === "nokey" ? "" : Wallpapers.workshopError
            }
        }
        Column {
            visible: w.ws
            opacity: w.arrived(4)
            transform: Translate { y: (1 - w.arrived(4)) * 16 }
            x: sheet.width - sheet.side; y: 150
            width: sheet.side - 40
            spacing: 16
            Rectangle {
                visible: !Wallpapers.workshopKey
                width: parent.width; height: wsSetup.height + 56
                radius: M3.Md.cornerXL
                color: M3.Md.tertiaryContainer
                Column {
                    id: wsSetup
                    x: 28; y: 28; width: parent.width - 56
                    spacing: 14
                    Blob { size: 56; lobes: 9; fill: M3.Md.tertiary
                        M3.Icon { anchors.centerIn: parent; name: "key"; size: 28; color: M3.Md.tertiaryInk } }
                    M3.Txt { role: "titleLarge"; color: M3.Md.tertiaryContainerInk; text: Lang.t("Set up Workshop search") }
                    M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: M3.Md.tertiaryContainerInk
                        text: Lang.t("To search, Voidline needs a Steam Web API key (steamcommunity.com/dev/apikey). Your subscriptions above work without it.") }
                    M3.Button { variant: "filled"; icon: "settings"; text: Lang.t("In Wallpaper & colours"); onClicked: Shell.openSettings("colours") }
                }
            }
            // What is being subscribed to and downloaded.
            Repeater {
                model: Wallpapers.pending.slice(-4)
                Rectangle {
                    id: pd
                    required property var modelData
                    width: parent.width; height: 72; radius: M3.Md.cornerL
                    color: M3.Md.surfaceContainerHigh
                    Rectangle {
                        x: 10; y: 10; width: 92; height: 52; radius: M3.Md.cornerM; color: M3.Md.surfaceContainerHighest
                        layer.enabled: true; layer.effect: M3.RoundMask { radius: M3.Md.cornerM }
                        Image { anchors.fill: parent; source: pd.modelData.preview || ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 200; asynchronous: true }
                    }
                    Column {
                        x: 116; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 116 - 56
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleSmall"; text: pd.modelData.title || pd.modelData.id }
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodySmall"; color: pd.modelData.state === "failed" ? M3.Md.error : M3.Md.surfaceVariantInk
                            text: w.stateText(pd.modelData.state) + (pd.modelData.apply && !["applied", "failed"].includes(pd.modelData.state) ? " · " + Lang.t("then applied") : "") }
                    }
                    M3.IconButton {
                        anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter
                        icon: ["applied", "done", "failed"].includes(pd.modelData.state) ? "close" : "open_in_new"
                        tip: ["applied", "done", "failed"].includes(pd.modelData.state) ? Lang.t("Remove from the list") : Lang.t("Open in Steam")
                        onClicked: ["applied", "done", "failed"].includes(pd.modelData.state) ? Wallpapers.forget(pd.modelData.id) : Wallpapers.openInSteam(pd.modelData.id)
                    }
                }
            }
            M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                text: Wallpapers.workshopKey
                    ? Lang.t("Subscribing goes through your key; Steam downloads it while it runs. Apply on a search result subscribes and sets it as soon as it is downloaded – the picker may be closed by then.")
                    : Lang.t("Steam itself subscribes and downloads. As soon as Steam has loaded an item, it appears above under “Subscribed” and can be applied like any wallpaper.") }
        }

        Row {
            anchors { right: parent.right; rightMargin: 40; bottom: parent.bottom; bottomMargin: 32 }
            spacing: 12
            opacity: w.arrived(6)
            transform: Translate { y: (1 - w.arrived(6)) * 16 }
            M3.Button { variant: "text"; size: "medium"; text: w.ws ? Lang.t("Open in Steam") : Lang.t("Cancel")
                onClicked: w.ws ? Wallpapers.openInSteam("") : Shell.close() }
            M3.Button { variant: "filled"; size: "medium"; icon: w.ws && w.wsRes ? "download" : "check"
                text: w.ws && w.wsRes ? Lang.t("Subscribe and apply") : Lang.t("Apply")
                enabled: (w.ws && !!w.wsRes) || (!!w.cur && !w.liveBlocked); onClicked: w.apply() }
        }
        KeyHints {
            x: 40; anchors.bottom: parent.bottom; anchors.bottomMargin: 40
            opacity: w.arrived(7)
            spacing: 22
            hints: w.ws ? [{ keys: ["Aa"], label: Lang.t("Search") }, { keys: ["Enter"], label: Lang.t("Subscribe") },
                           { keys: ["Tab"], label: Lang.t("Screen") }, { keys: ["Esc"], label: Lang.t("Back") }]
                : [{ keys: ["←", "→"], label: Lang.t("Choose") }, { keys: ["Enter"], label: Lang.t("Apply") },
                   { keys: ["Tab"], label: Lang.t("Screen") }, { keys: ["Esc"], label: Lang.t("Back") }]
        }
    }

    // ---- Workshop data ----------------------------------------------------------------------
    // ---- age ratings ----
    readonly property var ratings: Config.workshopRatings.length ? Config.workshopRatings.filter(r => r !== "Mature" || Config.workshopAdult) : ["Everyone"]
    property bool askAdult: false
    function toggleRating(r) {
        if (r === "Mature" && !ratings.includes(r) && !Config.workshopAdult) { askAdult = true; return }
        const next = ratings.includes(r) ? ratings.filter(x => x !== r) : ratings.concat([r])
        if (next.length === 0) return
        Config.workshopRatings = next
        runSearch()
    }
    M3.Dialog {
        open: w.askAdult
        icon: "explicit"
        title: Lang.t("Show mature wallpapers?")
        text: Lang.t("Workshop items rated Mature can show nudity, violence or other content for adults only. Confirm that you are 18 or older to show them. You are asked once; the Mature chip turns them off again.")
        M3.Button { variant: "text"; text: Lang.t("Cancel"); onClicked: w.askAdult = false }
        M3.Button { variant: "text"; text: Lang.t("I am 18 or older"); onClicked: { w.askAdult = false; Config.workshopAdult = true; Config.workshopRatings = w.ratings.concat(["Mature"]); w.runSearch() } }
    }
    // ---- taking one away ----
    property var removing: null
    M3.Dialog {
        id: rmDlg
        readonly property bool unsub: Wallpapers.removal(w.removing) === "unsubscribe"
        open: !!w.removing
        icon: unsub ? "remove_circle" : "delete"
        title: w.removing ? (unsub ? Lang.t("Unsubscribe from “%1”?", w.removing.name || Lang.t("Untitled")) : Lang.t("Move “%1” to the bin?", w.removing.name || Lang.t("Untitled"))) : ""
        text: unsub ? Lang.t("Steam removes it from this PC. You can subscribe again in the Workshop.")
            : Lang.t("You can get it back from the bin. A screen showing it keeps it until you choose another.")
        M3.Button { variant: "text"; text: Lang.t("Cancel"); onClicked: w.removing = null }
        M3.Button { variant: "text"; text: rmDlg.unsub ? Lang.t("Unsubscribe") : Lang.t("Move to the bin")
            onClicked: { Wallpapers.remove(w.removing); w.removing = null; w.focusAt = Math.max(0, w.focusAt - 1); w.forceActiveFocus() } }
    }
    readonly property var subscribed: Wallpapers.engineReady.filter(i => i.origin === "workshop" && w.ratings.includes(i.rating || "Everyone"))
    property int wsAt: 0
    // A search result chosen (subscribed to and applied once downloaded).
    property var wsRes: null
    onFilterChanged: {
        wsRes = null
        if (ws && Wallpapers.workshopKey && Wallpapers.workshopItems.length === 0 && !Wallpapers.workshopBusy) Qt.callLater(runSearch)
    }
    function stateText(st) {
        return ({ subscribing: Lang.t("Subscribing…"), waiting: Lang.t("Waiting for Steam…"), steam: Lang.t("Subscribe in Steam…"),
                  downloading: Lang.t("Steam is downloading…"), ready: Lang.t("Downloaded"), applied: Lang.t("Applied"),
                  done: Lang.t("Downloaded"), failed: Lang.t("Steam did not download it. Is Steam running?") })[st] || st
    }
    readonly property var wsCur: subscribed.length ? (i => ({ kind: "engine", name: i.title, still: Wallpapers.shotOf(i), item: i, choice: Wallpapers.engineChoice(i) }))(subscribed[Math.min(wsAt, subscribed.length - 1)]) : null
    // Several types cannot be asked for at once (tags all have to match):
    // one is asked for, more are sorted out here.
    readonly property var wsResults: Wallpapers.workshopItems.filter(i => sheet.wsTypes.length === 0 || sheet.wsTypes.map(t => t.toLowerCase()).includes(i.type))
    function runSearch() {
        if (!Wallpapers.workshopKey) return
        const tags = ["--ratings=" + ratings.join(",")].concat(sheet.wsTags)
        if (sheet.wsTypes.length === 1) tags.push(sheet.wsTypes[0])
        if (sheet.wsFit && aimTag) tags.push(aimTag)
        Wallpapers.workshopSearch(sheet.wsSort, wsIn.text.trim(), tags)
    }
}
