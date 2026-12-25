import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Wallpaper & colours, as one page: the wallpaper in use next to its colour
// scheme, then three tabs: the library (pictures, live wallpapers, Wallpaper
// Engine; a click applies), this wallpaper (sound, fill, and a scene's own
// settings: searchable, in groups, as compact cards) and the options (light
// and dark, other apps, icons, pointer, night light, moving wallpapers).
ColumnLayout {
    id: page
    spacing: 24

    readonly property bool fromWallpaper: Config.wallpaperColors && Config.wallpaper.length > 0

    // ---- which screen ------------------------------------------------------------------
    property var screens: Compositor.outputs.length > 0 ? Compositor.outputs
        : Quickshell.screens.map(s => ({ name: s.name, x: s.x, y: s.y, w: s.width, h: s.height }))
    // "" edits every screen that has no picture of its own.
    property string target: ""
    readonly property var shape: screens.find(s => s.name === target) ?? screens[0] ?? { name: "", w: 1920, h: 1080 }
    readonly property bool several: screens.length > 1
    function ownOf(name) { return name ? Config.screenWallpaper(name) : "" }
    function entryOf(name) { return ownOf(name) || Config.wallpaper }
    readonly property string applied: entryOf(target)
    readonly property var place: Config.fitFor(target)

    // ---- what is being looked at --------------------------------------------------------
    // null: the wallpaper in use. Otherwise { kind: image | video | live | none,
    // still, video, live, title, state, reason } until applied or dropped.
    property var candidate: null
    onTargetChanged: { candidate = null; notice = "" }
    function stillOfEntry(e, name) {
        if (!e) return ""
        if (e.startsWith("video:")) return Config.stillOf(e)
        if (e.startsWith("live:")) return Config.liveDir + "/" + e.slice(5) + "/preview.png"
        return Config.wallpaperFor(Quickshell.screens.find(s => s.name === name) ?? Quickshell.screens[0] ?? null)
    }
    readonly property string shownStill: candidate ? candidate.still : stillOfEntry(applied, shape.name)
    readonly property string shownVideo: candidate ? (candidate.video || "") : Config.videoOf(applied)
    readonly property bool canApply: !!candidate && candidate.state !== "renderer" && candidate.state !== "unsupported"
        && !(candidate.kind === "live" && target !== "")
    function entryFor(c) { return Wallpapers.entryOf(c) }
    function apply() {
        if (!canApply) return
        const e = entryFor(candidate)
        if (target) Config.setScreenWallpaper(target, e)
        else { Config.wallpaper = e; Config.wallPick = 0 }
        candidate = null
    }
    function isApplied(e) { return applied === e }
    // A click applies at once; what cannot run here says why instead.
    property string notice: ""
    property string noticeTitle: ""
    function choose(c) {
        notice = ""
        if (c.kind === "live" && target !== "") {
            noticeTitle = c.title
            notice = Lang.t("Live wallpapers are for all screens. Choose All screens to use it.")
            return
        }
        if (c.state === "renderer" || c.state === "unsupported") {
            noticeTitle = c.title
            notice = Lang.t(c.reason || "") || Lang.t("This wallpaper cannot be shown here.")
            return
        }
        candidate = c
        apply()
    }

    // Pick a picture anywhere and keep a copy with the other wallpapers.
    Process {
        id: addPicture
        command: [...Apps.cleanEnv, "sh", "-c",
            "f=$(zenity --file-selection --title=\"$2\" --file-filter=\"$3 | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP\") || exit 1\n"
            + "mkdir -p \"$1\" && cp -f \"$f\" \"$1/\" && echo \"$1/$(basename \"$f\")\"",
            "sh", Wallpapers.dataDir, Lang.t("Add a wallpaper"), Lang.t("Pictures")]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path.length === 0) return
                Wallpapers.refresh()
                page.choose({ kind: "image", still: path, title: path.slice(path.lastIndexOf("/") + 1), state: "ready" })
            }
        }
    }

    // A file (pictures, videos) or a folder for a wallpaper's own setting:
    // the absolute path is the value, the renderer hands it to the wallpaper.
    property string pickingProp: ""
    Process {
        id: pathPick
        property string prop: ""
        property string forKey: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path.length > 0 && pathPick.forKey === page.keyNow) Config.wpSetProp(pathPick.forKey, pathPick.prop, path)
            }
        }
        onExited: page.pickingProp = ""
    }
    function pickPath(prop, folder, title, start) {
        if (pathPick.running) return
        pathPick.prop = prop
        pathPick.forKey = keyNow
        pickingProp = prop
        const media = "*.png *.jpg *.jpeg *.webp *.gif *.bmp *.svg *.mp4 *.webm *.mkv *.mov *.avi"
        pathPick.command = [...Apps.cleanEnv, "sh", "-c",
            "s=\"$4\"; [ -n \"$s\" ] && [ \"$3\" = 1 ] && s=\"$s/\"\n"
            + "if [ \"$3\" = 1 ]; then set -- --directory --title=\"$1\" ${s:+\"--filename=$s\"}\n"
            + "else set -- --title=\"$1\" \"--file-filter=$2 | " + media + " " + media.toUpperCase() + "\" \"--file-filter=$5 | *\" ${s:+\"--filename=$s\"}; fi\n"
            + "exec zenity --file-selection \"$@\" 2>/dev/null",
            "sh", title, Lang.t("Pictures and videos"), folder ? "1" : "", start || "", Lang.t("All files")]
        pathPick.running = true
    }

    // ---- a Wallpaper Engine scene's own preview, with your settings ------------------
    // engine-preview.py renders the scene or web wallpaper once with the
    // saved properties (rl-wallpaper-engine offscreen, about a second) and
    // keeps the picture in ~/.config/voidline/previews.
    property var engineInfo: ({})
    property bool capturing: false
    readonly property string previewTool: Quickshell.shellDir + "/engine-preview.py"
    function readEngine() {
        if (kindNow !== "engine" || !keyNow) { engineInfo = ({}); return }
        engineRead.running = false
        engineRead.running = true
    }
    Connections { target: Config; function onWallpaperSettingsChanged() { Qt.callLater(page.readEngine) } }
    Process {
        id: engineRead
        command: ["python3", "-I", page.previewTool, "info", page.keyNow]
        stdout: StdioCollector { onStreamFinished: { try { page.engineInfo = JSON.parse(text) } catch (e) { page.engineInfo = ({}) } } }
    }
    Process {
        id: engineShot
        command: ["python3", "-I", page.previewTool, "capture", page.keyNow]
        onExited: { page.capturing = false; page.readEngine(); Config.previewStamp++ }
    }
    function renderPreview() { if (capturing || !keyNow) return; capturing = true; engineShot.running = true }

    // ---- the wallpaper in use, for the settings below ----------------------------------
    readonly property string kindNow: applied === "" ? "none" : applied.startsWith("video:") ? "video"
        : applied.startsWith("engine:") ? "engine" : applied.startsWith("live:") ? "live" : "image"
    readonly property string keyNow: Config.keyOf(applied)
    readonly property var itemNow: kindNow === "engine" ? Wallpapers.engineItem(keyNow)
        : (kindNow === "video" ? (Wallpapers.engineItems.find(i => i.file === keyNow) ?? null) : null)
    readonly property string stillNow: stillOfEntry(applied, shape.name)
    function baseName(path) { return path.slice(path.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "") }
    readonly property string titleNow: itemNow ? itemNow.title
        : kindNow === "none" ? Lang.t("No wallpaper")
        : kindNow === "live" ? (Wallpapers.liveInfo(Config.liveId)?.name ?? Config.liveId)
        : kindNow === "video" ? baseName(keyNow)
        : baseName(stillNow)
    readonly property string kindLabel: ({
        none: Lang.t("The compositor's own background"), image: Lang.t("Picture"), video: Lang.t("Video"),
        live: Lang.t("Live wallpaper"),
        engine: itemNow && itemNow.kind === "web" ? Lang.t("Wallpaper Engine web wallpaper") : Lang.t("Wallpaper Engine scene")
    })[kindNow]
    // Where it shows: this screen, or each screen that follows the others.
    readonly property var screensNow: target ? [target] : screens.map(s => s.name).filter(n => !ownOf(n))
    // Why the scene is not shown on these screens (rl-wallpaper-engine's code).
    readonly property var errNow: screensNow.map(n => EngineRenderer.errorOf(n)).find(e => !!e) ?? null
    readonly property string stateNow: kindNow !== "engine" || !EngineRenderer.enabled ? ""
        : !EngineRenderer.installed ? "missing"
        : (errNow || EngineRenderer.problem) && !screensNow.some(n => EngineRenderer.shows(n)) ? "failed"
        : screensNow.length > 0 && screensNow.every(n => EngineRenderer.pausedOn(n)) ? "paused"
        : screensNow.some(n => EngineRenderer.shows(n)) ? "running" : "starting"

    // The wallpaper's own settings (Wallpaper Engine): saved values over the defaults.
    // The defaults are what the renderer starts with: the scene's own, under
    // the settings saved for it in Wallpaper Engine on Windows (config.json,
    // the profile and monitor the renderer picks; rl-wallpaper-engine --we-print).
    property var weDefaults: ({})
    function readWeDefaults() {
        weRead.running = false
        weDefaults = ({})
        if (kindNow !== "engine" || !keyNow || !EngineRenderer.weConfigThere || !EngineRenderer.program) return
        weRead.command = [EngineRenderer.program, keyNow, "--we-config", EngineRenderer.weConfig, "--we-print"]
        weRead.running = true
    }
    Connections { target: EngineRenderer; function onWeConfigThereChanged() { Qt.callLater(page.readWeDefaults) } function onProgramChanged() { Qt.callLater(page.readWeDefaults) } }
    Process {
        id: weRead
        stdout: StdioCollector { onStreamFinished: { try { page.weDefaults = JSON.parse(text).set || ({}) } catch (e) { page.weDefaults = ({}) } } }
    }
    function weTyped(p, v) {
        if (p.type === "bool") return v === true || v === 1 || v === "1" || v === "true"
        if (p.type === "slider") { const n = Number(v); return isNaN(n) ? p.value : n }
        return String(v)
    }
    readonly property var propsNow: !(itemNow && kindNow === "engine") ? []
        : itemNow.properties.map(p => p.key && weDefaults[p.key] !== undefined && p.type !== "group"
            ? Object.assign({}, p, { value: weTyped(p, weDefaults[p.key]) }) : p)
    readonly property var savedNow: Config.wpProps(keyNow)
    function propValue(p) { return savedNow[p.key] !== undefined ? savedNow[p.key] : p.value }
    // Conditions like "mode.value == 2 && clock.value" decide which settings
    // apply. Only numbers and operators are evaluated, never anything else.
    function propShown(p) {
        if (!p.condition) return true
        const values = {}
        for (const q of propsNow) values[q.key] = propValue(q)
        const expr = p.condition.replace(/([A-Za-z_][\w]*)\.value/g, (m, k) => {
            const v = values[k]
            return v === true ? "1" : (v === false || v === undefined ? "0" : String(Number(v) || 0))
        }).replace(/\btrue\b/g, "1").replace(/\bfalse\b/g, "0")
        if (!/^[\s\d.()!<>=&|+-]*$/.test(expr)) return true
        try { return !!(new Function("return (" + expr + ")"))() } catch (e) { return true }
    }
    readonly property var propsShown: propsNow.filter(p => p.type !== "group" && propShown(p))
    // The settings in the groups their author headed them with ("HDR
    // Settings"): [{key, label, caption, items}]. Settings before the first
    // heading come first, without a header. A heading with no settings of its
    // own ("Absolute Solver Settings" above "Translate settings" ...) becomes
    // the caption above the groups that follow it.
    readonly property var propGroups: {
        const out = []
        let cur = { key: "", label: "", level: 0, items: [] }
        let section = "", shownSection = ""
        const flush = () => {
            if (cur.items.length === 0) {
                if (cur.level === 1) section = cur.label
                return
            }
            if (cur.level === 1) section = ""
            out.push({ key: cur.key, label: cur.label, caption: section !== shownSection ? section : "", items: cur.items })
            shownSection = section
        }
        for (const p of propsNow) {
            if (p.type === "group") {
                flush()
                cur = { key: p.key, label: p.label, level: p.level, items: [] }
            } else if (propShown(p)) {
                cur.items.push(p)
            }
        }
        flush()
        return autoGroups(out)
    }
    // A long list without the author's headings is split where neighbours
    // share their first word ("Bokeh Wave", "Bokeh Starfield", ...): runs of
    // three or more become a group of that name, the rest stays between them.
    function autoGroups(groups) {
        if (groups.length !== 1 || groups[0].label !== "" || groups[0].items.length < 12) return groups
        const first = p => String(p.label).trim().split(/\s+/)[0].toLowerCase()
        const runs = []
        for (const p of groups[0].items) {
            const w = first(p)
            if (runs.length && runs[runs.length - 1].word === w) runs[runs.length - 1].items.push(p)
            else runs.push({ word: w, label: String(p.label).trim().split(/\s+/)[0], items: [p] })
        }
        const out = []
        for (const r of runs) {
            if (r.items.length >= 3) {
                // The words all of them start with: "Solid Color", not "Solid".
                const words = r.items.map(p => String(p.label).trim().split(/\s+/))
                let n = 1
                while (words.every(w => w.length > n + 1 && w[n].toLowerCase() === words[0][n].toLowerCase())) n++
                out.push({ key: "auto:" + r.word, label: words[0].slice(0, n).join(" "), caption: "", items: r.items })
            }
            else if (out.length && out[out.length - 1].label === "") out[out.length - 1].items.push(...r.items)
            else out.push({ key: "auto-rest:" + out.length, label: "", caption: "", items: r.items.slice() })
        }
        return out.filter(g => g.label !== "").length >= 2 ? out : groups
    }
    // Which groups are open; the first is open until it is closed.
    property var openGroups: ({})
    onKeyNowChanged: { openGroups = ({}); propSearch = ""; changedOnly = false; Qt.callLater(readEngine); Qt.callLater(readWeDefaults) }
    function groupOpen(g, index) { return g.label === "" || (openGroups[g.key] ?? index === (propGroups[0]?.label === "" ? 1 : 0)) }
    function toggleGroup(g, index) {
        const next = Object.assign({}, openGroups)
        next[g.key] = !groupOpen(g, index)
        openGroups = next
    }
    function toHex(rgb) {
        const c = String(rgb).split(/[\s,]+/).map(Number)
        const h = v => Math.round(Math.max(0, Math.min(1, v || 0)) * 255).toString(16).padStart(2, "0")
        return "#" + h(c[0]) + h(c[1]) + h(c[2])
    }
    function fromHex(hex) {
        const c = Qt.color(hex)
        return [c.r, c.g, c.b].map(v => v.toFixed(4)).join(" ")
    }
    Component.onCompleted: { if (!Wallpapers.engineScanned) Wallpapers.scanEngine(); readEngine(); Qt.callLater(readWeDefaults) }

    // ---- preview and colour scheme, side by side ---------------------------------------
    // One changes the other: a wallpaper gives up to four colour schemes, a
    // scheme or a style recolours everything at once.
    readonly property var presets: ["#8E6BFF", "#4C8DFF", "#22B8A6", "#5FAE4B", "#E0A21B", "#F2743A", "#E5484D", "#E255A1",
        "#A69BD8", "#577C99", "#4AA9C5", "#839564", "#CA8E75", "#B66580", "#A23ACD", "#FF758C",
        "#FFBA49", "#87CC9A", "#007F86", "#6BB5FF", "#4F46B0", "#888888"]
    readonly property var schemeStyles: [
        { id: "tonal", label: Lang.t("Tonal"), text: Lang.t("Calm, one colour in shades") },
        { id: "vibrant", label: Lang.t("Vibrant"), text: Lang.t("Strong accents, close hues") },
        { id: "expressive", label: Lang.t("Expressive"), text: Lang.t("A contrasting third colour") },
        { id: "neutral", label: Lang.t("Neutral"), text: Lang.t("Almost grey, only a hint of colour") }
    ]
    readonly property bool colorsFromWall: Config.wallpaperColors
    GridLayout {
        id: top
        Layout.fillWidth: true
        columns: page.width >= 900 ? 2 : 1
        columnSpacing: 24
        rowSpacing: 24
        readonly property real side: columns === 2 ? Math.min(460, page.width * 0.38) : page.width

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 12
            ClippingRectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Math.round(width * 10 / 16)
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainerHigh
                Image {
                    anchors.fill: parent
                    readonly property string pic: page.kindNow === "engine" && page.engineInfo.shot ? page.engineInfo.shot : page.stillNow
                    visible: pic.length > 0 && page.kindNow !== "none"
                    source: visible ? "file://" + pic + (page.engineInfo.taken ? "?" + page.engineInfo.taken : "") : ""
                    sourceSize.width: 1280
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                }
                M3.Icon { anchors.centerIn: parent; visible: page.kindNow === "none"; name: "hide_image"; size: 48; color: M3.Md.surfaceVariantInk }
                // What it is: a live wallpaper, a video, a scene.
                Rectangle {
                    visible: page.kindNow !== "image" && page.kindNow !== "none"
                    x: 12; y: 12
                    width: kindRow.implicitWidth + 20
                    height: 28
                    radius: 14
                    color: M3.Md.alpha(M3.Md.inverseSurface, 0.85)
                    Row {
                        id: kindRow
                        anchors.centerIn: parent
                        spacing: 6
                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: page.kindNow === "live" ? "motion_photos_on" : "movie"; size: 16; filled: true; color: M3.Md.inverseSurfaceInk }
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelMedium"; color: M3.Md.inverseSurfaceInk; text: page.kindLabel }
                    }
                }
                // A Wallpaper Engine scene: is it running?
                Rectangle {
                    visible: page.stateNow.length > 0
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 12
                    width: stateRow.implicitWidth + 24
                    height: 32
                    radius: 16
                    readonly property bool bad: page.stateNow === "failed" || page.stateNow === "missing"
                    color: page.stateNow === "running" ? M3.Md.primaryContainer : bad ? M3.Md.errorContainer : M3.Md.surfaceContainerHigh
                    readonly property color ink: page.stateNow === "running" ? M3.Md.primaryContainerInk : bad ? M3.Md.errorContainerInk : M3.Md.surfaceInk
                    Row {
                        id: stateRow
                        anchors.centerIn: parent
                        spacing: 6
                        M3.Icon {
                            anchors.verticalCenter: parent.verticalCenter
                            name: ({ running: "play_circle", paused: "pause_circle", starting: "hourglass_top", failed: "error", missing: "error" })[page.stateNow] ?? ""
                            size: 18
                            filled: true
                            color: parent.parent.ink
                        }
                        M3.Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "labelLarge"
                            text: ({ running: Lang.t("Running"), paused: Lang.t("Paused"), starting: Lang.t("Starting…"),
                                failed: Lang.t("Stopped"), missing: Lang.t("Renderer missing") })[page.stateNow] ?? ""
                            color: parent.parent.ink
                        }
                    }
                }
            }
            // A Wallpaper Engine scene or web wallpaper: which picture the preview shows, and
            // the button to render it with your settings.
            Rectangle {
                id: info
                readonly property var it: page.engineInfo
                visible: page.kindNow === "engine" && !!it.dir && it.type !== "video"
                Layout.fillWidth: true
                implicitHeight: 76
                radius: M3.Md.cornerL
                color: it.fresh ? M3.Md.surfaceContainer : M3.Md.tertiaryContainer
                readonly property color ink: it.fresh ? M3.Md.surfaceInk : M3.Md.tertiaryContainerInk
                Row {
                    x: 10; anchors.verticalCenter: parent.verticalCenter
                    width: renderBtn.x - 22
                    spacing: 12
                    ClippingRectangle {   // the other picture, small: the workshop's default
                        width: 96; height: 54; radius: M3.Md.cornerS
                        color: M3.Md.surfaceContainerHigh
                        Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; sourceSize.width: 200; asynchronous: true
                            source: info.it.thumb ? "file://" + info.it.thumb : "" }
                        Rectangle { anchors { left: parent.left; bottom: parent.bottom; margins: 4 } width: dl.implicitWidth + 10; height: 18; radius: 9; color: M3.Md.alpha(M3.Md.inverseSurface, 0.85)
                            M3.Txt { id: dl; anchors.centerIn: parent; role: "labelSmall"; color: M3.Md.inverseSurfaceInk; text: Lang.t("Standard") } }
                    }
                    Column {
                        width: parent.width - 108
                        anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { width: parent.width; role: "titleSmall"; color: info.ink
                            text: page.capturing ? Lang.t("Rendering with your settings …")
                                : info.it.fresh ? Lang.t("Preview with your settings")
                                : info.it.shot ? Lang.t("Settings changed – preview out of date")
                                : info.it.changed > 0 ? Lang.t("Shows the standard preview") : Lang.t("Not rendered yet") }
                        M3.Txt { width: parent.width; role: "bodySmall"; color: info.it.fresh ? M3.Md.surfaceVariantInk : info.ink
                            text: info.it.fresh ? Lang.t("Saved in ~/.config/voidline/previews · %1").arg(Qt.formatDateTime(new Date(info.it.taken * 1000), "dd.MM. HH:mm"))
                                : info.it.changed > 0 ? (info.it.changed === 1 ? Lang.t("1 setting differs from the standard") : Lang.t("%1 settings differ from the standard").arg(info.it.changed))
                                : Lang.t("Rendering once shows exactly what runs on the desktop") }
                    }
                }
                M3.Button {
                    id: renderBtn
                    anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                    variant: info.it.fresh ? "tonal" : "filled"
                    icon: page.capturing ? "hourglass_top" : "photo_camera"
                    text: page.capturing ? Lang.t("Rendering …") : info.it.fresh ? Lang.t("Render again") : Lang.t("Render preview")
                    enabled: !page.capturing
                    onClicked: page.renderPreview()
                }
            }
            Item {
                Layout.fillWidth: true
                implicitHeight: nameTxt.implicitHeight
                M3.Txt {
                    id: nameTxt
                    x: 4
                    width: Math.min(implicitWidth, parent.width * 0.6)
                    role: "titleMedium"
                    text: page.titleNow
                    elide: Text.ElideRight
                }
                M3.Txt {
                    anchors.left: nameTxt.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.verticalCenter: nameTxt.verticalCenter
                    role: "bodyMedium"
                    color: M3.Md.surfaceVariantInk
                    elide: Text.ElideRight
                    text: page.target ? Lang.t("On %1", page.target) : page.several ? Lang.t("On all screens") : ""
                }
            }
            // Which screen: all, or one with its own wallpaper.
            M3.Segmented {
                visible: page.several
                Layout.fillWidth: true
                fill: true
                options: [{ id: "", label: Lang.t("All screens"), icon: "desktop_windows" }].concat(page.screens.map(sc => ({
                    id: sc.name, label: sc.name + (page.ownOf(sc.name) ? " · " + Lang.t("own") : ""), icon: "monitor" })))
                value: page.target
                onPicked: id => page.target = id
            }
        }

        // ---- colour ----
        Rectangle {
            Layout.preferredWidth: top.side
            Layout.fillWidth: top.columns === 1
            Layout.alignment: Qt.AlignTop
            implicitHeight: colourCol.implicitHeight + 48
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerLow
            Column {
                id: colourCol
                x: 24
                y: 24
                width: parent.width - 48
                spacing: 20
                Column {
                    width: parent.width
                    spacing: 2
                    M3.Txt { role: "titleLarge"; text: Lang.t("Colour scheme") }
                    M3.Txt {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        role: "bodyMedium"
                        color: M3.Md.surfaceVariantInk
                        text: page.colorsFromWall ? Lang.t("Taken from your wallpaper. Each circle is a scheme.") : Lang.t("One colour, whatever the wallpaper.")
                    }
                }
                M3.Segmented {
                    width: parent.width
                    fill: true
                    options: [{ id: "wallpaper", label: Lang.t("Wallpaper"), icon: "wallpaper" }, { id: "custom", label: Lang.t("Own colour"), icon: "colorize" }]
                    value: page.colorsFromWall ? "wallpaper" : "custom"
                    onPicked: id => Config.wallpaperColors = id === "wallpaper"
                }
                // Each seed as a scheme circle: primary, secondary, tertiary
                // and surface in quarters; the chosen one turns into a
                // rounded square with a check.
                Flow {
                    id: swatches
                    width: parent.width
                    spacing: 12
                    readonly property int cols: page.colorsFromWall ? 4 : 6
                    readonly property real d: Math.min(page.colorsFromWall ? 84 : 64, (width - spacing * (cols - 1)) / cols)
                    Repeater {
                        model: page.colorsFromWall ? Theme.wallSeeds : page.presets
                        M3.Interactive {
                            id: sw
                            required property var modelData
                            required property int index
                            readonly property bool on: page.colorsFromWall
                                ? Math.max(0, Math.min(Config.wallPick, Theme.wallSeeds.length - 1)) === index
                                : Config.accent.toLowerCase() === String(modelData).toLowerCase()
                            readonly property var q: M3.Md.swatch(modelData, Config.colorStyle)
                            width: swatches.d
                            height: swatches.d
                            restRadius: on ? M3.Md.cornerXL : width / 2
                            pressedRadius: M3.Md.cornerL
                            color: M3.Md.surfaceContainerHigh
                            tip: page.colorsFromWall ? Lang.t("Scheme %1", index + 1) : String(modelData).toUpperCase()
                            Behavior on restRadius { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                            onClicked: {
                                if (page.colorsFromWall) Config.wallPick = index
                                else Config.accent = String(modelData).toUpperCase()
                            }
                            ClippingRectangle {
                                anchors.fill: parent
                                anchors.margins: Math.round(sw.width * 0.1)
                                radius: width / 2
                                color: sw.q[0]
                                Rectangle { x: parent.width / 2; width: parent.width / 2; height: parent.height / 2; color: sw.q[2] }
                                Rectangle { y: parent.height / 2; width: parent.width; height: parent.height / 2; color: sw.q[1] }
                                Rectangle { x: parent.width / 2; y: parent.height / 2; width: parent.width / 2; height: parent.height / 2; color: sw.q[3] }
                            }
                            Rectangle {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                radius: 13
                                color: M3.Md.primary
                                scale: sw.on ? 1 : 0
                                Behavior on scale { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.OutBack } }
                                M3.Icon { anchors.centerIn: parent; name: "check"; size: 18; color: M3.Md.primaryInk }
                            }
                        }
                    }
                }
                M3.Txt {
                    visible: page.colorsFromWall && Theme.wallSeeds.length === 0
                    width: parent.width
                    wrapMode: Text.WordWrap
                    role: "bodyMedium"
                    color: M3.Md.surfaceVariantInk
                    text: Config.wallpaper.length > 0 ? Lang.t("No colours found in this wallpaper. Pick your own.") : Lang.t("Pick a wallpaper to use its colours.")
                }
                // Any colour by its code.
                Row {
                    visible: !page.colorsFromWall
                    spacing: 10
                    Rectangle {
                        width: 140
                        height: 40
                        radius: 20
                        color: M3.Md.surfaceContainerHigh
                        border.width: customAccent.activeFocus ? 2 : 0
                        border.color: M3.Md.primary
                        TextInput {
                            id: customAccent
                            anchors.centerIn: parent
                            readonly property bool validHex: /^#[0-9a-f]{6}$/i.test(text)
                            color: validHex ? M3.Md.surfaceInk : M3.Md.error
                            font.family: "monospace"
                            text: Config.accent.toUpperCase()
                            selectByMouse: true
                            maximumLength: 7
                            onEditingFinished: if (validHex) Config.accent = text.toUpperCase()
                        }
                    }
                    Rectangle { width: 40; height: 40; radius: 20; color: customAccent.validHex ? customAccent.text : Config.accent }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("Own colour code") }
                }

                // Scheme style: four mini palettes.
                Column {
                    width: parent.width
                    spacing: 8
                    M3.Txt { role: "titleSmall"; text: Lang.t("Colour style"); color: M3.Md.primary }
                    Grid {
                        width: parent.width
                        columns: 2
                        spacing: 8
                        Repeater {
                            model: page.schemeStyles
                            M3.Interactive {
                                id: ss
                                required property var modelData
                                readonly property bool on: Config.colorStyle === modelData.id
                                readonly property var q: M3.Md.accents(Theme.seed, modelData.id)
                                width: (colourCol.width - 8) / 2
                                height: 76
                                restRadius: on ? M3.Md.cornerL : M3.Md.cornerM
                                pressedRadius: M3.Md.cornerS
                                color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
                                ink: on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                                border.width: on ? 0 : 1
                                border.color: M3.Md.outlineVariant
                                tip: modelData.text
                                onClicked: Config.colorStyle = modelData.id
                                Row {
                                    x: 12
                                    y: 12
                                    spacing: -6
                                    Repeater {
                                        model: ss.q
                                        Rectangle { required property color modelData; width: 22; height: 22; radius: 11; color: modelData; border.width: 2; border.color: ss.color }
                                    }
                                }
                                M3.Icon { visible: ss.on; anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 10; name: "check_circle"; size: 20; filled: true; color: M3.Md.primary }
                                M3.Txt { x: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; role: "labelLarge"; emphasized: ss.on; text: ss.modelData.label; color: ss.ink }
                            }
                        }
                    }
                    M3.Txt {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        role: "bodySmall"
                        color: M3.Md.surfaceVariantInk
                        text: (page.schemeStyles.find(s => s.id === Config.colorStyle) ?? page.schemeStyles[0]).text
                    }
                }

                // How strongly the palette shapes surfaces, cards and buttons.
                Column {
                    width: parent.width
                    spacing: 8
                    Item {
                        width: parent.width
                        height: 24
                        M3.Txt { role: "titleSmall"; text: Lang.t("Colour intensity"); color: M3.Md.primary; anchors.verticalCenter: parent.verticalCenter }
                        M3.Txt { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: Theme.intensityName(Config.colorIntensity) }
                    }
                    M3.Slider {
                        width: parent.width
                        trackHeight: 32
                        value: Config.colorIntensity
                        labelOf: v => Theme.intensityName(v)
                        onMoved: v => Config.colorIntensity = Math.round(v * 20) / 20
                    }
                }
                M3.Button {
                    visible: !Config.wallpaperColors || Config.wallPick !== 0 || Config.accent.toLowerCase() !== "#8e6bff"
                        || Math.abs(Config.colorIntensity - 0.5) > 0.001 || Config.colorStyle !== "tonal"
                    variant: "text"
                    icon: "restart_alt"
                    text: Lang.t("Reset colours")
                    onClicked: { Config.wallpaperColors = true; Config.wallPick = 0; Config.accent = "#8E6BFF"; Config.colorIntensity = 0.5; Config.colorStyle = "tonal" }
                }
            }
        }
    }

    // ---- tabs: the library, the wallpaper in use, the options --------------------------------
    // The header above stays; below it one of three, so the settings of a
    // scene are one click away instead of below the whole library.
    property string tab: ""
    readonly property bool hasSettings: kindNow === "engine" || kindNow === "video" || kindNow === "live"
    readonly property string tabNow: tab || (hasSettings ? "wallpaper" : "library")
    readonly property int changedNow: kindNow === "engine" ? Object.keys(savedNow).length : 0
    // M3 segmented buttons: three views of one page.
    M3.Segmented {
        id: tabBar
        Layout.fillWidth: true
        Layout.maximumWidth: 640
        Layout.alignment: Qt.AlignHCenter
        fill: true
        options: [
            { id: "library", icon: "photo_library", label: Lang.t("Library") },
            { id: "wallpaper", icon: "tune", label: Lang.t("This wallpaper") + (page.changedNow > 0 ? " · " + page.changedNow : "") },
            { id: "options", icon: "palette", label: Lang.t("Options") }
        ]
        value: page.tabNow
        onPicked: id => page.tab = id
    }

    // ---- the library ------------------------------------------------------------------------
    property string source: "all"
    onSourceChanged: { notice = ""; search = ""; if (source === "engine" && !Wallpapers.engineScanned) Wallpapers.scanEngine() }
    property string search: ""
    property string engineFilter: "all"
    property int engineShown: 48
    onSearchChanged: engineShown = 48
    function matches(title) { return search.length === 0 || String(title).toLowerCase().includes(search.toLowerCase()) }
    readonly property var engineUsable: Wallpapers.engineItems.filter(i => i.state === "ready")
    readonly property var engineList: (engineFilter === "unusable" ? Wallpapers.engineItems.filter(i => i.state !== "ready")
        : engineUsable.filter(i => engineFilter === "all" || i.kind === engineFilter)).filter(i => matches(i.title))
    function count(kind) { return engineUsable.filter(i => i.kind === kind).length }
    property bool engineDetails: false

    // A wallpaper in the library: its picture, its name and what it is.
    component Tile: Item {
        id: tile
        property string still: ""
        property string title: ""
        property string caption: ""
        property string glyph: ""
        property bool current: false
        property bool dim: false
        property bool dashed: false
        signal clicked()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: face.height + (title.length > 0 ? 46 : 0)

        Pressable {
            id: face
            width: parent.width
            height: Math.round(width * 9 / 16)
            restRadius: tile.current ? Theme.cornerXL : Theme.cornerL
            pressedRadius: Theme.cornerM
            color: tile.dashed ? "transparent" : M3.Md.surfaceContainerHigh
            label: tile.title || tile.caption
            onClicked: tile.clicked()
            Behavior on restRadius { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            ClippingRectangle {
                anchors.fill: parent
                anchors.margins: tile.current ? 4 : 0
                radius: tile.current ? face.radius - 4 : face.radius
                color: "transparent"
                Image {
                    anchors.fill: parent
                    visible: tile.still.length > 0
                    source: visible ? "file://" + tile.still : ""
                    sourceSize.width: 400
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    opacity: tile.dim ? 0.35 : 1
                }
                // Hover: a light veil, as on M3 cards.
                Rectangle {
                    anchors.fill: parent
                    color: M3.Md.surfaceInk
                    opacity: face.hovered ? 0.08 : 0
                    Behavior on opacity { NumberAnimation { duration: 120 } }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: face.radius
                color: "transparent"
                border.width: tile.current ? 3 : (tile.dashed ? 2 : 0)
                border.color: tile.current ? M3.Md.primary : M3.Md.outlineVariant
            }
            Column {
                anchors.centerIn: parent
                visible: tile.glyph.length > 0
                spacing: 4
                MIcon { anchors.horizontalCenter: parent.horizontalCenter; icon: tile.glyph; size: 28; color: tile.dashed ? M3.Md.primary : M3.Md.surfaceVariantInk }
                Label {
                    visible: tile.title.length === 0
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: tile.caption
                    font.pixelSize: Theme.textLabel + 1
                    font.weight: Font.DemiBold
                    color: tile.dashed ? M3.Md.primary : M3.Md.surfaceVariantInk
                }
            }
            Item {
                x: parent.width - width - 10
                y: 10
                width: 28
                height: 28
                scale: tile.current ? 1 : 0
                Behavior on scale { Spring {} }
                Blob { anchors.fill: parent; lobes: 8; fill: M3.Md.primary }
                MIcon { anchors.centerIn: parent; icon: "check"; size: 18; color: M3.Md.primaryInk }
            }
        }
        Column {
            visible: tile.title.length > 0
            y: face.height + 8
            x: 4
            width: parent.width - 8
            spacing: 1
            Label {
                width: parent.width
                elide: Text.ElideRight
                text: tile.title
                font.pixelSize: Theme.textBody
                font.weight: tile.current ? Font.Bold : Font.DemiBold
                color: tile.current ? M3.Md.primary : M3.Md.surfaceInk
            }
            Label {
                width: parent.width
                elide: Text.ElideRight
                text: tile.caption
                font.pixelSize: Theme.textLabel
                color: tile.dim ? M3.Md.error : M3.Md.surfaceVariantInk
            }
        }
    }

    // An M3 filter chip.
    component Chip: Pressable {
        id: chip
        property string text: ""
        property bool on: false
        implicitWidth: chipRow.implicitWidth + 24
        implicitHeight: 34
        restRadius: Theme.cornerS
        pressedRadius: Theme.cornerS
        color: on ? M3.Md.secondaryContainer : "transparent"
        label: text
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: chip.on ? 0 : 1
            border.color: M3.Md.outlineVariant
        }
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            MIcon { visible: chip.on; anchors.verticalCenter: parent.verticalCenter; icon: "check"; size: 16; color: M3.Md.secondaryContainerInk }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.text
                font.pixelSize: Theme.textLabel + 1
                font.weight: Font.DemiBold
                color: chip.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
            }
        }
    }

    ColumnLayout {
        visible: page.tabNow === "library"
        Layout.fillWidth: true
        spacing: 8
        Rectangle {
            id: library
            Layout.fillWidth: true
            implicitHeight: libCol.implicitHeight + 8
            color: "transparent"
            readonly property int columns: Math.max(2, Math.floor((width + 12) / (236 + 12)))

            ColumnLayout {
                id: libCol
                width: parent.width
                spacing: 0

                // Filter chips with counts, and adding a picture.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: [
                            { value: "all", icon: "", label: Lang.t("All"), n: Wallpapers.files.length + Wallpapers.live.length + (Wallpapers.engineScanned ? page.engineUsable.length : 0) },
                            { value: "pictures", icon: "image", label: Lang.t("Pictures"), n: Wallpapers.files.length },
                            { value: "live", icon: "motion_photos_on", label: Lang.t("Live"), n: Wallpapers.live.length },
                            { value: "engine", icon: "movie", label: "Wallpaper Engine", n: Wallpapers.engineScanned ? page.engineUsable.length : -1 }
                        ]
                        M3.Chip {
                            required property var modelData
                            text: modelData.label + (modelData.n >= 0 ? "  " + modelData.n : "")
                            icon: modelData.icon
                            selected: page.source === modelData.value
                            onClicked: page.source = modelData.value
                        }
                    }
                    Item { Layout.fillWidth: true }
                    M3.Button {
                        variant: "tonal"
                        icon: "add_photo_alternate"
                        text: Lang.t("Add")
                        onClicked: if (!addPicture.running) addPicture.running = true
                    }
                }

                // Search and filters.
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    Layout.bottomMargin: 4
                    spacing: 8
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.maximumWidth: page.source === "engine" ? 99999 : 360
                        implicitHeight: 44
                        radius: 22
                        color: M3.Md.surfaceContainerHigh
                        MIcon { x: 14; anchors.verticalCenter: parent.verticalCenter; icon: "search"; size: 20; color: M3.Md.surfaceVariantInk }
                        TextInput {
                            id: searchBox
                            x: 44
                            width: parent.width - 44 - (clearSearch.visible ? 40 : 16)
                            anchors.verticalCenter: parent.verticalCenter
                            clip: true
                            color: M3.Md.surfaceInk
                            font.pixelSize: Theme.textBody
                            selectByMouse: true
                            text: page.search
                            onTextEdited: page.search = text
                            Label {
                                visible: searchBox.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: Lang.t("Search wallpapers")
                                font.pixelSize: Theme.textBody
                                color: M3.Md.surfaceVariantInk
                            }
                        }
                        IconBtn {
                            id: clearSearch
                            visible: page.search.length > 0
                            anchors.right: parent.right
                            anchors.rightMargin: 4
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "close"
                            label: Lang.t("Clear")
                            onClicked: page.search = ""
                        }
                    }
                    Item { visible: page.source !== "engine"; Layout.fillWidth: true }
                    IconBtn {
                        visible: page.source === "engine"
                        icon: page.engineDetails ? "info" : "info"
                        label: Lang.t("Libraries and renderers")
                        onClicked: page.engineDetails = !page.engineDetails
                    }
                    IconBtn {
                        visible: page.source === "engine"
                        icon: "refresh"
                        label: Lang.t("Look again")
                        onClicked: { Wallpapers.scanEngine(); EngineRenderer.recheck() }
                    }
                }
                Flow {
                    visible: page.source === "engine" && Wallpapers.engineItems.length > 0
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    Layout.topMargin: 8
                    spacing: 8
                    Repeater {
                        model: [
                            { value: "all", label: Lang.t("All") + "  " + page.engineUsable.length },
                            { value: "video", label: Lang.t("Videos") + "  " + page.count("video") },
                            { value: "scene", label: Lang.t("Scenes") + "  " + page.count("scene") },
                            { value: "web", label: Lang.t("Web") + "  " + page.count("web") },
                            { value: "unusable", label: Lang.t("Cannot be used") + "  " + (Wallpapers.engineItems.length - page.engineUsable.length) }
                        ]
                        Chip {
                            required property var modelData
                            visible: modelData.value !== "web" || page.count("web") > 0
                            text: modelData.label
                            on: page.engineFilter === modelData.value
                            onClicked: { page.engineFilter = modelData.value; page.engineShown = 48 }
                        }
                    }
                }

                // Where Wallpaper Engine was found, and what can draw it.
                ColumnLayout {
                    visible: page.source === "engine" && (page.engineDetails || !Wallpapers.enginePath || !EngineRenderer.installed || !!Wallpapers.engineError)
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    Layout.bottomMargin: 0
                    spacing: 8
                    Label {
                        visible: !Wallpapers.engineScanned || !!Wallpapers.engineError || !Wallpapers.enginePath
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        font.pixelSize: Theme.textLabel + 1
                        color: Wallpapers.engineError ? M3.Md.error : M3.Md.surfaceVariantInk
                        text: Wallpapers.engineError ? Lang.t("The search failed: %1", Wallpapers.engineError)
                            : !Wallpapers.engineScanned ? Lang.t("Looking through your Steam libraries…")
                            : Wallpapers.steamLibraries.length === 0 ? Lang.t("No Steam library found. Voidline looks in ~/.local/share/Steam, ~/.steam and the Flatpak Steam.")
                            : Lang.t("Wallpaper Engine is not installed. Downloaded workshop items still show.")
                    }
                    Repeater {
                        model: page.engineDetails ? Wallpapers.steamLibraries : []
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 10
                            MIcon { icon: modelData.present ? "hard_drive" : "hard_drive_2"; size: 18; color: modelData.present ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk }
                            Label {
                                Layout.fillWidth: true
                                elide: Text.ElideMiddle
                                text: modelData.path.replace(Wallpapers.home, "~")
                                font.pixelSize: Theme.textLabel + 1
                                color: modelData.present ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk
                            }
                            Label {
                                text: !modelData.present ? Lang.t("drive not mounted") : (modelData.engine ? Lang.t("Wallpaper Engine installed here") : Lang.t("Steam library"))
                                font.pixelSize: Theme.textLabel
                                color: modelData.engine ? M3.Md.primary : M3.Md.surfaceVariantInk
                            }
                        }
                    }
                    Repeater {
                        model: page.engineDetails || !EngineRenderer.installed ? [
                            { ok: Wallpapers.renderers.video, text: Wallpapers.renderers.video ? Lang.t("Videos play in Voidline") : Lang.t("Videos need qt6-multimedia") },
                            { ok: EngineRenderer.installed && !!Wallpapers.engineAssets, text: !EngineRenderer.installed ? Lang.t("Scenes need rl-wallpaper-engine")
                                : (Wallpapers.engineAssets ? Lang.t("Scenes run through rl-wallpaper-engine") : Lang.t("Scenes need the Wallpaper Engine app from Steam")) },
                            { ok: false, text: Lang.t("Web wallpapers show their preview picture") },
                            { ok: false, text: Lang.t("Application wallpapers are Windows programs and cannot run here") }
                        ] : []
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 10
                            MIcon { icon: modelData.ok ? "check_circle" : "block"; size: 18; filled: modelData.ok; color: modelData.ok ? M3.Md.primary : M3.Md.surfaceVariantInk }
                            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: modelData.text; font.pixelSize: Theme.textLabel + 1; color: modelData.ok ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk }
                        }
                    }
                }

                // Why the wallpaper just clicked was not applied.
                Rectangle {
                    visible: page.notice.length > 0
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    Layout.bottomMargin: 0
                    implicitHeight: noticeRow.implicitHeight + 24
                    radius: Theme.cornerL
                    color: M3.Md.errorContainer
                    RowLayout {
                        id: noticeRow
                        x: 16
                        y: 12
                        width: parent.width - 24
                        spacing: 12
                        MIcon { icon: "info"; size: 22; filled: true; color: M3.Md.errorContainerInk }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label { Layout.fillWidth: true; elide: Text.ElideRight; text: Lang.t("%1 was not applied", page.noticeTitle); font.weight: Font.Bold; color: M3.Md.errorContainerInk }
                            Label { Layout.fillWidth: true; wrapMode: Text.Wrap; text: page.notice; font.pixelSize: Theme.textLabel; color: M3.Md.errorContainerInk }
                        }
                        IconBtn { icon: "close"; label: Lang.t("Close"); onClicked: page.notice = "" }
                    }
                }

                // Pictures
                GridLayout {
                    visible: (page.source === "pictures" || page.source === "all")
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    columns: library.columns
                    columnSpacing: 12
                    rowSpacing: 12
                    Tile {
                        visible: page.matches(Lang.t("No wallpaper"))
                        glyph: "hide_image"
                        title: Lang.t("No wallpaper")
                        caption: Lang.t("Compositor background")
                        current: page.applied === ""
                        onClicked: page.choose({ kind: "none", still: "", title: Lang.t("No wallpaper"), state: "ready" })
                    }
                    Repeater {
                        model: Wallpapers.files.filter(f => page.matches(page.baseName(f)))
                        Tile {
                            required property string modelData
                            still: modelData
                            title: page.baseName(modelData)
                            caption: modelData.includes("/voidline/wallpapers/") ? Lang.t("Voidline") : Lang.t("Your picture")
                            current: page.kindNow === "image" && page.stillNow === modelData
                            onClicked: page.choose({ kind: "image", still: modelData, title: title, state: "ready" })
                        }
                    }
                    Tile {
                        visible: page.search.length === 0
                        dashed: true
                        glyph: "add_photo_alternate"
                        caption: Lang.t("Add picture")
                        onClicked: if (!addPicture.running) addPicture.running = true
                    }
                }

                // Live wallpapers
                GridLayout {
                    visible: (page.source === "live" || page.source === "all") && Wallpapers.live.length > 0
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    columns: library.columns
                    columnSpacing: 12
                    rowSpacing: 12
                    Repeater {
                        model: Wallpapers.live.filter(w => page.matches(w.name))
                        Tile {
                            required property var modelData
                            still: modelData.preview
                            title: modelData.name
                            caption: page.target ? Lang.t("For all screens only") : (modelData.author ? Lang.t("By %1", modelData.author) : Lang.t("Live wallpaper"))
                            dim: page.target !== ""
                            current: Config.liveId === modelData.id && !page.ownOf(page.target)
                            onClicked: page.choose({ kind: "live", live: modelData.id, still: modelData.preview, title: modelData.name, state: "ready" })
                        }
                    }
                }

                // Wallpaper Engine
                GridLayout {
                    visible: (page.source === "engine" || page.source === "all") && page.engineList.length > 0
                    Layout.fillWidth: true
                    Layout.topMargin: 12
                    columns: library.columns
                    columnSpacing: 12
                    rowSpacing: 12
                    Repeater {
                        model: page.source === "engine" || page.source === "all" ? page.engineList.slice(0, page.engineShown) : []
                        Tile {
                            required property var modelData
                            still: Wallpapers.shotOf(modelData)
                            title: modelData.title
                            glyph: modelData.preview ? "" : "image_not_supported"
                            dim: modelData.state !== "ready"
                            caption: modelData.state !== "ready" ? Lang.t("Cannot be used")
                                : (({ video: Lang.t("Video"), scene: Lang.t("Scene"), web: Lang.t("Web") })[modelData.kind] ?? "")
                                    + (modelData.properties.some(p => p.type !== "group") ? "  ·  " + Lang.t("%1 settings", modelData.properties.filter(p => p.type !== "group").length) : "")
                            current: (Config.videoOf(page.applied) === modelData.file && modelData.file.length > 0)
                                || Config.engineOf(page.applied) === modelData.dir
                            onClicked: page.choose({
                                kind: modelData.kind === "video" ? "video" : (modelData.kind === "scene" || modelData.kind === "web" ? "engine" : "image"),
                                dir: modelData.dir,
                                still: modelData.preview,
                                video: modelData.kind === "video" ? modelData.file : "",
                                title: modelData.title,
                                state: modelData.state,
                                reason: modelData.state === "ready" ? "" : modelData.reason
                            })
                        }
                    }
                }
                Pressable {
                    visible: (page.source === "engine" || page.source === "all") && page.engineList.length > page.engineShown
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 16
                    implicitWidth: moreLabel.implicitWidth + 48
                    implicitHeight: 44
                    label: Lang.t("Show more")
                    color: M3.Md.secondaryContainer
                    onClicked: page.engineShown += 48
                    Label { id: moreLabel; anchors.centerIn: parent; text: Lang.t("Show %1 more", Math.min(48, page.engineList.length - page.engineShown)); font.weight: Font.Bold; color: M3.Md.secondaryContainerInk }
                }
                Label {
                    readonly property bool empty: page.source === "all" ? false : page.source === "engine" ? Wallpapers.engineScanned && page.engineList.length === 0
                        : page.source === "live" ? Wallpapers.live.filter(w => page.matches(w.name)).length === 0
                        : page.search.length > 0 && Wallpapers.files.filter(f => page.matches(page.baseName(f))).length === 0
                    visible: empty
                    Layout.fillWidth: true
                    Layout.margins: 24
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: page.search.length > 0 ? Lang.t("Nothing matches “%1”.", page.search)
                        : page.source === "live" ? Lang.t("No live wallpapers yet.") : Lang.t("Nothing here.")
                    color: M3.Md.surfaceVariantInk
                }
                Label {
                    visible: page.source === "pictures" || page.source === "live"
                    Layout.fillWidth: true
                    Layout.leftMargin: 20
                    Layout.rightMargin: 20
                    Layout.bottomMargin: 16
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.textLabel
                    color: M3.Md.surfaceVariantInk
                    text: page.source === "pictures"
                        ? Lang.t("Your own pictures go in %1 or ~/Pictures/Wallpapers.", Wallpapers.dataDir.replace(Wallpapers.home, "~"))
                        : Lang.t("Live wallpapers are small programs. Only add ones you trust, in %1.", Config.liveDir.replace(Wallpapers.home, "~"))
                }
            }
        }
    }


    // ---- options: light and dark, apps, icons, pointer, night light ------------------
    property string open: ""
    // An extra row under a list item: choices that open below it.
    component Below: Rectangle {
        default property alias content: belowCol.data
        property bool first: false
        property bool last: false
        width: parent?.width ?? 0
        height: belowCol.implicitHeight + 24
        topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS
        topRightRadius: topLeftRadius
        bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS
        bottomRightRadius: bottomLeftRadius
        color: M3.Md.surfaceContainer
        Column {
            id: belowCol
            x: 16
            y: 12
            width: parent.width - 32
            spacing: 12
        }
    }
    M3.ListGroup {
        visible: page.tabNow === "options"
        Layout.fillWidth: true
        title: Lang.t("Options")
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "dark_mode"; accent: 4; lobes: 5
            headline: Lang.t("Design")
            supporting: Config.autoTheme ? Lang.t("Light from 7:00, dark from 19:00.") : Lang.t("Light, dark or by the clock")
            trailing: Component {
                M3.Segmented {
                    options: [{ id: "light", label: Lang.t("Light"), icon: "light_mode" }, { id: "dark", label: Lang.t("Dark"), icon: "dark_mode" },
                        { id: "auto", label: Lang.t("By the clock"), icon: "brightness_auto" }]
                    value: Config.autoTheme ? "auto" : Config.dark ? "dark" : "light"
                    onPicked: id => {
                        Config.autoTheme = id === "auto"
                        if (id !== "auto") Config.dark = id === "dark"
                    }
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "format_paint"; accent: 2; lobes: 8
            headline: Lang.t("Colour other apps")
            supporting: Lang.t("GTK and Qt apps get the same colours. Off undoes Voidline's theme changes.")
            toggle: true; checked: Config.themeExternal
            onClicked: Config.themeExternal = !Config.themeExternal
        }
        M3.ListItem {
            visible: Config.themeExternal
            width: parent?.width ?? 0
            icon: "contrast"; accent: 5; lobes: 5
            headline: Lang.t("Apps follow dark and light")
            supporting: Lang.t("Sync the desktop colour scheme and the GTK 3 dark preference.")
            toggle: true; checked: Config.syncAppTheme
            onClicked: Config.syncAppTheme = !Config.syncAppTheme
        }
        M3.ListItem {
            visible: Config.themeExternal
            width: parent?.width ?? 0
            icon: "format_color_fill"; accent: 4; lobes: 4
            headline: Lang.t("Apps use Voidline's colours")
            supporting: Lang.t("Apply the shell palette to GTK apps and file dialogs.")
            toggle: true; checked: Config.appColors
            onClicked: Config.appColors = !Config.appColors
        }
        M3.ListItem {
            visible: Config.themeExternal && Config.appColors
            width: parent?.width ?? 0
            icon: "folder"; accent: 1; lobes: 0
            headline: Lang.t("Include Files (Nautilus) and GTK 4 apps")
            supporting: Lang.t("GTK 4 shares a stylesheet. This affects other GTK 4 apps too.")
            toggle: true; checked: Config.tintGtk4
            onClicked: Config.tintGtk4 = !Config.tintGtk4
        }
        M3.ListItem {
            visible: Config.themeExternal
            width: parent?.width ?? 0
            icon: Appearance.themeError ? "warning" : "backup"; accent: 2; lobes: 6
            headline: Appearance.themeError ? Lang.t("Could not apply the app theme")
                : Appearance.themeReady ? Lang.t("Original snapshot saved") : Lang.t("Checking theme backup…")
            supporting: Appearance.themeError ? Lang.t("Check the backup and file permissions before retrying.")
                : Lang.t("Saved once before syncing. Later edits are kept.")
            chevron: Appearance.themeReady
            onClicked: if (Appearance.themeReady) Quickshell.execDetached(["xdg-open", Appearance.backupDir])
        }
        M3.ListItem {
            visible: Appearance.available
            width: parent?.width ?? 0
            icon: "interests"; accent: 5; lobes: 9
            headline: Lang.t("Icons")
            supporting: Lang.t("The icon set of apps and the menu")
            value: Appearance.iconTheme || Lang.t("Default")
            chevron: true
            onClicked: page.open = page.open === "icons" ? "" : "icons"
        }
        Below {
            visible: Appearance.available && page.open === "icons"
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: page.open === "icons" ? Appearance.iconThemes : []
                    M3.Chip {
                        required property string modelData
                        text: modelData
                        selected: modelData === Appearance.iconTheme
                        onClicked: Appearance.setIconTheme(modelData)
                    }
                }
            }
        }
        M3.ListItem {
            visible: Appearance.available
            width: parent?.width ?? 0
            icon: "arrow_selector_tool"; accent: 2; lobes: 4
            headline: Lang.t("Mouse pointer")
            supporting: Lang.t("Pointer theme and size")
            value: (Appearance.cursorTheme || Lang.t("Default")) + " · " + Appearance.cursorSize
            chevron: true
            onClicked: page.open = page.open === "cursor" ? "" : "cursor"
        }
        Below {
            visible: Appearance.available && page.open === "cursor"
            M3.Segmented {
                options: [{ id: 16, label: Lang.t("Small") }, { id: 24, label: "Normal" }, { id: 32, label: Lang.t("Large") }, { id: 48, label: Lang.t("Huge") }]
                value: Appearance.cursorSize
                onPicked: id => Appearance.setCursor(Appearance.cursorTheme, id)
            }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: page.open === "cursor" ? Appearance.cursorThemes : []
                    M3.Chip {
                        required property string modelData
                        text: modelData
                        selected: modelData === Appearance.cursorTheme
                        onClicked: Appearance.setCursor(modelData, Appearance.cursorSize)
                    }
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "nightlight"; accent: 4; lobes: 8
            headline: Lang.t("Night light")
            supporting: !Appearance.nightAvailable ? Lang.t("Needs the package “hyprsunset” (Hyprland) or “gammastep”.")
                : Config.nightLightAuto ? Lang.t("Switches on at %1 and off at %2.", Config.nightLightFrom, Config.nightLightTo)
                : Lang.t("Less blue light, easier on the eyes at night.")
            toggle: true; checked: Config.nightLight
            enabled: Appearance.nightAvailable
            onClicked: Config.nightLight = !Config.nightLight
        }
        Below {
            visible: Appearance.nightAvailable && Config.nightLight
            M3.Segmented {
                options: [{ id: 5000, label: Lang.t("Slightly warm") }, { id: 4000, label: "Warm" }, { id: 3200, label: Lang.t("Very warm") }]
                value: Config.nightLightTemp
                onPicked: id => Config.nightLightTemp = id
            }
        }
        M3.ListItem {
            visible: Appearance.nightAvailable
            width: parent?.width ?? 0
            icon: "schedule"; accent: 3; lobes: 6
            headline: Lang.t("Night light by the clock")
            supporting: Lang.t("Switch the night light on in the evening by itself.")
            trailing: Component {
                Row {
                    spacing: 10
                    TimeField { visible: Config.nightLightAuto; anchors.verticalCenter: parent.verticalCenter; value: Config.nightLightFrom; onPicked: v => Config.nightLightFrom = v }
                    TimeField { visible: Config.nightLightAuto; anchors.verticalCenter: parent.verticalCenter; value: Config.nightLightTo; onPicked: v => Config.nightLightTo = v }
                    M3.Switch { anchors.verticalCenter: parent.verticalCenter; checked: Config.nightLightAuto; onToggled: Config.nightLightAuto = !Config.nightLightAuto }
                }
            }
        }
    }

    // ---- moving wallpapers: when they rest --------------------------------------------------
    M3.ListGroup {
        visible: page.tabNow === "options"
        Layout.fillWidth: true
        title: Lang.t("Moving wallpapers")
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "tab_inactive"; accent: 2; lobes: 8
            headline: Lang.t("Pause behind windows")
            supporting: Lang.t("Animate only while the desktop is visible.")
            toggle: true; checked: Config.livePauseWhenCovered
            onClicked: Config.livePauseWhenCovered = !Config.livePauseWhenCovered
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "battery_saver"; accent: 0; lobes: 5
            headline: Lang.t("Pause on battery")
            supporting: Lang.t("Freeze moving wallpapers while the laptop is unplugged.")
            toggle: true; checked: Config.livePauseOnBattery
            onClicked: Config.livePauseOnBattery = !Config.livePauseOnBattery
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "slow_motion_video"; accent: 4; lobes: 4
            headline: Lang.t("Smoothness")
            supporting: Lang.t("Higher is smoother and uses more power.")
            trailing: Component {
                M3.Segmented {
                    options: [{ id: 15, label: "15 fps" }, { id: 30, label: "30 fps" }, { id: 60, label: "60 fps" }]
                    value: Config.liveFps
                    onPicked: id => Config.liveFps = id
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "music_off"; accent: 3; lobes: 9
            headline: Lang.t("Quiet while other apps play sound")
            supporting: Lang.t("Scenes mute themselves while music or a video plays elsewhere.")
            toggle: true; checked: Config.engineAutomute
            onClicked: Config.engineAutomute = !Config.engineAutomute
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "auto_awesome"; accent: 1; lobes: 0
            headline: Lang.t("Particles in scenes")
            supporting: Lang.t("Sparks, snow and dust. Off saves power on weak graphics.")
            toggle: true; checked: Config.engineParticles
            onClicked: Config.engineParticles = !Config.engineParticles
        }
        // Searching the Workshop in the wallpaper picker (Super + W).
        KeyField {
            name: "steam-web-api"
            headline: Lang.t("Steam Web API key")
            link: "steamcommunity.com/dev/apikey"
            onChanged: Wallpapers.checkKeys()
        }
    }
    Row {
        visible: page.tabNow === "library"
        Layout.leftMargin: 4
        spacing: 8
        M3.Button { variant: "tonal"; icon: "wallpaper"; text: Lang.t("Quick pick · Super + W"); onClicked: Shell.toggle("walls") }
        M3.Button { variant: "text"; icon: "web_stories"; text: Lang.t("How it looks"); onClicked: Shell.showScreen("walls") }
    }

    // A list row with room below it for a slider, buttons or a colour field:
    // like M3.ListItem, and it takes its corners from its place in a group.
    component Row3: Rectangle {
        id: r3
        property string icon: ""
        property int accent: 0
        property int lobes: 0
        property string headline: ""
        property string supporting: ""
        property Component trailing: null
        property bool clickable: false
        property bool first: false
        property bool last: false
        signal clicked()
        default property alias below: belowCol.data
        width: parent?.width ?? 0
        implicitHeight: Math.max(supportingTxt.visible ? 72 : 56, headCol.implicitHeight + 24) + (belowCol.visibleChildren.length > 0 ? belowCol.implicitHeight + 12 : 0)
        topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS; topRightRadius: topLeftRadius
        bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS; bottomRightRadius: bottomLeftRadius
        color: M3.Md.surfaceContainer
        readonly property real headHeight: Math.max(supportingTxt.visible ? 72 : 56, headCol.implicitHeight + 24)
        M3.Interactive {
            visible: r3.clickable
            width: parent.width; height: r3.headHeight
            color: "transparent"; restRadius: 0
            onClicked: r3.clicked()
        }
        Blob {
            id: lead
            x: 16; y: (r3.headHeight - height) / 2
            size: 40; lobes: r3.lobes
            fill: M3.Md.accent(r3.accent)
            visible: r3.icon !== ""
            M3.Icon { anchors.centerIn: parent; name: r3.icon; size: 22; filled: true; color: M3.Md.accentInk(r3.accent) }
        }
        Column {
            id: headCol
            x: lead.visible ? 72 : 16
            width: tail.x - x - 16
            y: (r3.headHeight - implicitHeight) / 2
            M3.Txt { width: parent.width; role: "bodyLarge"; text: r3.headline }
            M3.Txt { id: supportingTxt; width: parent.width; role: "bodyMedium"; text: r3.supporting; color: M3.Md.surfaceVariantInk; visible: text !== ""; wrapMode: Text.WordWrap; maximumLineCount: 3 }
        }
        Loader {
            id: tail
            x: parent.width - width - 16
            y: (r3.headHeight - height) / 2
            active: r3.trailing !== null
            sourceComponent: r3.trailing
        }
        Column {
            id: belowCol
            x: lead.visible ? 72 : 16
            y: r3.headHeight - 4
            width: parent.width - x - 16
            spacing: 12
        }
    }
    function seg(list) { return (list || []).map(o => ({ id: o.value, label: o.label })) }

    // ---- the wallpaper in use and its settings -------------------------------------------
    M3.ListGroup {
        visible: page.tabNow === "wallpaper"
        Layout.fillWidth: true
        title: page.target ? Lang.t("In use on %1", page.target) : (page.several ? Lang.t("In use on all screens") : Lang.t("In use"))

        M3.ListItem {
            width: parent?.width ?? 0
            visible: page.stateNow === "failed" || page.stateNow === "missing"
            icon: "error"; accent: 0; lobes: 9
            headline: page.stateNow === "missing" ? Lang.t("rl-wallpaper-engine was not found") : Lang.t("The scene cannot be shown")
            supporting: page.stateNow === "missing" ? Lang.t("Scenes are drawn by rl-wallpaper-engine. Install it (install.sh or the package) or set its path in config.json (engineProgram). The preview picture shows until then.")
                : (page.errNow ? EngineRenderer.errorLabel(page.errNow.code) + " · " + page.errNow.text : EngineRenderer.problem)
            trailing: Component { M3.IconButton { visible: page.stateNow === "missing"; icon: "refresh"; tip: Lang.t("Look again"); onClicked: EngineRenderer.recheck() } }
        }

        // This screen and the others.
        M3.ListItem {
            width: parent?.width ?? 0
            visible: page.target !== ""
            icon: "link"; accent: 4; lobes: 8
            headline: page.ownOf(page.target) ? Lang.t("Own wallpaper on this screen") : Lang.t("Same as the other screens")
            supporting: page.ownOf(page.target) ? Lang.t("Switch back to show what all screens show.") : Lang.t("Pick a wallpaper below to give this screen its own.")
            trailing: Component {
                M3.Button {
                    visible: page.ownOf(page.target).length > 0
                    variant: "tonal"
                    text: Lang.t("Follow all screens")
                    onClicked: Config.setScreenWallpaper(page.target, "")
                }
            }
        }

        // Sound: videos and scenes.
        Row3 {
            visible: page.kindNow === "video" || page.kindNow === "engine"
            icon: Config.wpGet(page.keyNow, "sound", false) ? "volume_up" : "volume_off"; accent: 2; lobes: 5
            headline: Lang.t("Sound")
            supporting: !Config.wpGet(page.keyNow, "sound", false) ? Lang.t("Off. Wallpapers start silent.")
                : (page.kindNow === "video" && page.screensNow.length > 1 ? Lang.t("Plays from one screen, not from each.") : "")
            clickable: true
            onClicked: Config.wpSet(page.keyNow, "sound", !Config.wpGet(page.keyNow, "sound", false))
            trailing: Component { M3.Switch { checked: Config.wpGet(page.keyNow, "sound", false); onToggled: Config.wpSet(page.keyNow, "sound", !checked) } }
            M3.Slider {
                visible: Config.wpGet(page.keyNow, "sound", false)
                width: parent.width
                value: Config.wpGet(page.keyNow, "volume", 50) / 100
                onMoved: v => Config.wpSet(page.keyNow, "volume", Math.round(v * 100))
            }
        }
        Row3 {
            visible: page.kindNow === "video"
            icon: "speed"; accent: 3; lobes: 4
            headline: Lang.t("Speed")
            supporting: Lang.t("How fast the video plays.")
            M3.Segmented {
                width: parent.width; fill: true
                value: Config.wpGet(page.keyNow, "speed", 1)
                options: [{ id: 0.5, label: "0.5×" }, { id: 0.75, label: "0.75×" }, { id: 1, label: "1×" },
                    { id: 1.25, label: "1.25×" }, { id: 1.5, label: "1.5×" }, { id: 2, label: "2×" }]
                onPicked: id => Config.wpSet(page.keyNow, "speed", id)
            }
        }

        // How it fills the screen.
        Row3 {
            visible: page.kindNow !== "none" && page.kindNow !== "live"
            icon: "fit_screen"; accent: 2; lobes: 4
            headline: Lang.t("Fill")
            supporting: ({
                fill: Lang.t("Covers the screen; edges that do not fit are cut off."),
                fit: Lang.t("The whole picture, with bars where the shape differs."),
                stretch: Lang.t("Covers the screen and bends the picture to fit."),
                center: Lang.t("At its own size in the middle."),
                tile: Lang.t("Repeated across the screen at its own size.")
            })[page.place.fit] + (page.target && !page.place.own ? "  " + Lang.t("Same as the other screens.") : "")
            M3.Segmented {
                width: parent.width; fill: true
                value: page.place.fit
                options: page.kindNow === "engine"
                    ? [{ id: "fill", label: Lang.t("Fill") }, { id: "fit", label: Lang.t("Fit") }, { id: "stretch", label: Lang.t("Stretch") }]
                    : [{ id: "fill", label: Lang.t("Fill") }, { id: "fit", label: Lang.t("Fit") },
                        { id: "stretch", label: Lang.t("Stretch") }, { id: "center", label: Lang.t("Centre") },
                        { id: "tile", label: Lang.t("Tile") }]
                onPicked: id => Config.setFit(page.target, id, page.place.align)
            }
        }
        Row3 {
            visible: page.kindNow === "image" && page.place.fit !== "stretch"
            icon: "picture_in_picture_center"; accent: 3; lobes: 5
            headline: Lang.t("Position")
            supporting: Lang.t("Which part stays in view.")
            M3.Segmented {
                width: parent.width; fill: true
                value: page.place.align
                options: [
                    { id: "center", label: Lang.t("Middle") }, { id: "top", label: Lang.t("Top") },
                    { id: "bottom", label: Lang.t("Bottom") }, { id: "left", label: Lang.t("Left") },
                    { id: "right", label: Lang.t("Right") }
                ]
                onPicked: id => Config.setFit(page.target, page.place.fit, id)
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            visible: page.target !== "" && page.place.own
            icon: "undo"; accent: 0; lobes: 0
            headline: Lang.t("Placement of its own")
            supporting: Lang.t("This screen fills and places differently from the others.")
            trailing: Component { M3.IconButton { icon: "restart_alt"; tip: Lang.t("Same as the other screens"); onClicked: Config.clearFit(page.target) } }
        }
    }

    // ---- the scene's own settings -----------------------------------------------------------
    // Found by name, or only the changed ones; in the author's groups, as
    // compact cards in two columns where there is room.
    property string propSearch: ""
    property bool changedOnly: false
    readonly property bool propFiltering: propSearch.length > 0 || changedOnly
    function propMatches(p) {
        if (changedOnly && savedNow[p.key] === undefined) return false
        return propSearch.length === 0 || String(p.label).toLowerCase().includes(propSearch.toLowerCase())
    }
    readonly property var propGroupsShown: propGroups.map(g => Object.assign({}, g, { items: g.items.filter(p => propMatches(p)) }))
        .filter(g => g.items.length > 0)
    function setAllGroups(open) {
        const next = {}
        for (const g of propGroups) next[g.key] = open
        openGroups = next
    }
    readonly property bool allOpen: propGroups.every((g, i) => groupOpen(g, i))
    function decimalsOf(step) { return step >= 1 ? 0 : (step >= 0.1 ? 1 : 2) }

    component PropCell: Rectangle {
        id: cell
        required property var p
        property int columns: 1
        readonly property var value: page.propValue(p)
        readonly property bool own: page.savedNow[p.key] !== undefined
        readonly property real lo: p.min ?? 0
        readonly property real hi: p.max ?? 1
        readonly property real stepSize: p.step > 0 ? p.step : 0.01
        readonly property bool many: p.type === "combo" && (p.options ?? []).length > 3
        property bool editing: false
        function save(v) { Config.wpSetProp(page.keyNow, p.key, v) }
        function reset() {
            const rest = Object.assign({}, Config.wpProps(page.keyNow))
            delete rest[p.key]
            Config.wpSet(page.keyNow, "props", rest)
        }
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.columnSpan: editing ? columns : 1
        Layout.alignment: Qt.AlignTop
        implicitHeight: body.implicitHeight + 20
        radius: M3.Md.cornerL
        color: M3.Md.surfaceContainerHigh
        border.width: own ? 1 : 0
        border.color: M3.Md.alpha(M3.Md.primary, 0.35)

        // A switch or a colour: the whole top line answers a click.
        M3.Interactive {
            visible: cell.p.type === "bool" || cell.p.type === "color"
            width: parent.width; height: head.height + 20
            restRadius: cell.radius
            color: "transparent"
            onClicked: cell.p.type === "bool" ? cell.save(!(cell.value === true)) : (cell.editing = !cell.editing)
        }
        Column {
            id: body
            x: 16; y: 10
            width: parent.width - 28
            spacing: 6
            Item {
                id: head
                width: parent.width
                height: 40
                Rectangle {
                    id: dot
                    visible: cell.own
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8; height: 8; radius: 4
                    color: M3.Md.primary
                }
                M3.Txt {
                    anchors.left: dot.visible ? dot.right : parent.left
                    anchors.leftMargin: dot.visible ? 8 : 0
                    anchors.right: tail.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodyLarge"
                    text: cell.p.label
                    elide: Text.ElideRight
                    color: cell.own ? M3.Md.primary : M3.Md.surfaceInk
                }
                Row {
                    id: tail
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    M3.Txt {
                        visible: cell.p.type === "slider"
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleMedium"; emphasized: true
                        text: Number(cell.value).toFixed(page.decimalsOf(cell.stepSize))
                        color: M3.Md.primary
                    }
                    M3.Switch {
                        visible: cell.p.type === "bool"
                        anchors.verticalCenter: parent.verticalCenter
                        checked: cell.value === true
                        onToggled: cell.save(!checked)
                    }
                    M3.Interactive {
                        visible: cell.p.type === "color"
                        anchors.verticalCenter: parent.verticalCenter
                        width: 32; height: 32
                        restRadius: 16; pressedRadius: 10
                        color: page.toHex(cell.value)
                        border.width: 1; border.color: M3.Md.outlineVariant
                        tip: Lang.t("Pick a colour")
                        onClicked: cell.editing = !cell.editing
                    }
                    M3.IconButton {
                        visible: cell.own
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "restart_alt"
                        tip: Lang.t("Back to the wallpaper's own value")
                        onClicked: cell.reset()
                    }
                }
            }
            M3.Slider {
                visible: cell.p.type === "slider"
                width: parent.width
                trackHeight: 24
                step: Math.max(0.01, cell.stepSize / Math.max(0.0001, cell.hi - cell.lo))
                labelOf: v => Number(cell.lo + v * (cell.hi - cell.lo)).toFixed(page.decimalsOf(cell.stepSize))
                value: (Number(cell.value) - cell.lo) / Math.max(0.0001, cell.hi - cell.lo)
                onMoved: v => {
                    const snapped = Number((Math.round((cell.lo + v * (cell.hi - cell.lo)) / cell.stepSize) * cell.stepSize).toFixed(4))
                    if (Math.abs(snapped - Number(cell.value)) > 0.00001) cell.save(snapped)
                }
            }
            M3.Segmented {
                visible: cell.p.type === "combo" && !cell.many
                width: parent.width; fill: true
                options: page.seg(cell.p.options)
                value: String(cell.value)
                onPicked: id => cell.save(id)
            }
            Dropdown {
                visible: cell.many
                width: parent.width
                options: cell.p.options ?? []
                value: String(cell.value)
                onPicked: v => cell.save(v)
            }
            Rectangle {
                visible: cell.p.type === "textinput"
                width: parent.width; height: 40; radius: 20
                color: M3.Md.surfaceContainerHighest
                TextInput {
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 16
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: M3.Md.surfaceInk
                    font.family: Theme.font
                    font.pixelSize: Theme.textBody
                    selectByMouse: true
                    text: String(cell.value ?? "")
                    onEditingFinished: cell.save(text)
                }
            }
            // A file or a folder: what is set, with a picture of it, and a button to choose.
            Rectangle {
                id: pathBox
                readonly property bool folder: cell.p.type === "directory"
                readonly property string path: String(cell.value ?? "")
                readonly property bool picture: !folder && /\.(png|jpe?g|webp|gif|bmp|svg)$/i.test(path)
                visible: cell.p.type === "file" || folder
                width: parent.width; height: 64
                radius: M3.Md.cornerM
                color: M3.Md.surfaceContainerHighest
                M3.Interactive {
                    anchors.fill: parent
                    restRadius: parent.radius
                    color: "transparent"
                    tip: pathBox.path || (pathBox.folder ? Lang.t("Choose a folder") : Lang.t("Choose a file"))
                    onClicked: page.pickPath(cell.p.key, pathBox.folder, cell.p.label, pathBox.path)
                }
                ClippingRectangle {
                    id: thumb
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    width: 48; height: 48; radius: M3.Md.cornerS
                    color: M3.Md.secondaryContainer
                    Image {
                        id: thumbPic
                        anchors.fill: parent
                        visible: pathBox.picture && status === Image.Ready
                        source: pathBox.picture ? "file://" + pathBox.path : ""
                        sourceSize.width: 96
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    M3.Icon {
                        anchors.centerIn: parent
                        visible: !thumbPic.visible
                        name: pathBox.folder ? (pathBox.path ? "folder_open" : "create_new_folder")
                            : (pathBox.path ? (/\.(mp4|webm|mkv|mov|avi)$/i.test(pathBox.path) ? "movie" : "draft") : "add_photo_alternate")
                        size: 24; filled: true
                        color: M3.Md.secondaryContainerInk
                    }
                }
                Column {
                    anchors.left: thumb.right; anchors.leftMargin: 12
                    anchors.right: pickBtn.left; anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    M3.Txt {
                        width: parent.width; elide: Text.ElideMiddle
                        role: "bodyMedium"; emphasized: pathBox.path.length > 0
                        text: pathBox.path ? pathBox.path.slice(pathBox.path.lastIndexOf("/") + 1) || pathBox.path
                            : (pathBox.folder ? Lang.t("No folder chosen") : Lang.t("No file chosen"))
                        color: pathBox.path ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk
                    }
                    M3.Txt {
                        width: parent.width; elide: Text.ElideMiddle
                        visible: pathBox.path.length > 0
                        role: "bodySmall"
                        text: pathBox.path.slice(0, pathBox.path.lastIndexOf("/")).replace(Quickshell.env("HOME"), "~") || "/"
                        color: M3.Md.surfaceVariantInk
                    }
                }
                M3.Button {
                    id: pickBtn
                    anchors.right: parent.right; anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    variant: "tonal"
                    enabled: !pathPick.running
                    icon: pathBox.folder ? "folder" : "upload_file"
                    text: page.pickingProp === cell.p.key ? Lang.t("Choosing…") : (pathBox.path ? Lang.t("Change") : Lang.t("Choose"))
                    onClicked: page.pickPath(cell.p.key, pathBox.folder, cell.p.label, pathBox.path)
                }
            }
            ColourEdit {
                visible: cell.editing
                width: parent.width
                value: cell.p.type === "color" ? page.toHex(cell.value) : "#000000"
                onEdited: v => cell.save(page.fromHex(v))
            }
            Item { width: 1; height: 4; visible: cell.p.type !== "bool" && cell.p.type !== "color" }
        }
    }

    // ---- a web wallpaper's text: the answer when the page asks for one ----------
    // (prompt(), "Show Text" in a visualizer). The page asks once, so the
    // renderer reloads it after a change (EngineRenderer).
    Rectangle {
        id: promptCard
        visible: page.tabNow === "wallpaper" && !!page.itemNow && page.itemNow.kind === "web"
        readonly property string saved: String(Config.wpProps(page.keyNow).prompt ?? "")
        function save(t) {
            const rest = Object.assign({}, Config.wpProps(page.keyNow))
            if (t.length > 0) rest.prompt = t
            else delete rest.prompt
            Config.wpSet(page.keyNow, "props", rest)
        }
        Layout.fillWidth: true
        Layout.topMargin: 8
        implicitHeight: promptCol.implicitHeight + 32
        radius: M3.Md.cornerXL
        color: M3.Md.surfaceContainer
        ColumnLayout {
            id: promptCol
            x: 16; y: 16; width: parent.width - 32
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Rectangle {
                    implicitWidth: 40; implicitHeight: 40; radius: 20
                    color: M3.Md.secondaryContainer
                    M3.Icon { anchors.centerIn: parent; name: "text_fields"; size: 22; color: M3.Md.secondaryContainerInk }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    M3.Txt { role: "titleMedium"; text: Lang.t("Text") }
                    M3.Txt { Layout.fillWidth: true; role: "bodySmall"; wrapMode: Text.Wrap; color: M3.Md.surfaceVariantInk
                        text: Lang.t("What the wallpaper shows when it asks for a text, for example with Show Text.") }
                }
                M3.IconButton {
                    visible: promptCard.saved.length > 0
                    icon: "restart_alt"
                    tip: Lang.t("Remove the text")
                    onClicked: { promptField.text = ""; promptCard.save("") }
                }
            }
            // An outlined text field: the label sits in the border once there is text.
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 56
                radius: M3.Md.cornerXS
                color: "transparent"
                border.width: promptField.activeFocus ? 2 : 1
                border.color: promptField.activeFocus ? M3.Md.primary : M3.Md.outline
                TextInput {
                    id: promptField
                    anchors.fill: parent
                    anchors.leftMargin: 16; anchors.rightMargin: 48
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    color: M3.Md.surfaceInk
                    selectionColor: M3.Md.primaryContainer
                    font.family: Theme.font
                    font.pixelSize: Theme.textBody
                    selectByMouse: true
                    text: promptCard.saved
                    Connections {
                        target: promptCard
                        function onSavedChanged() { if (!promptField.activeFocus) promptField.text = promptCard.saved }
                    }
                    onEditingFinished: if (text !== promptCard.saved) promptCard.save(text)
                    M3.Txt {
                        visible: promptField.text.length === 0 && !promptField.activeFocus
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyLarge"
                        text: Lang.t("Text")
                        color: M3.Md.surfaceVariantInk
                    }
                }
                Rectangle {
                    visible: promptField.text.length > 0 || promptField.activeFocus
                    x: 12; y: -8; height: 16
                    width: promptLabel.implicitWidth + 8
                    color: M3.Md.surfaceContainer
                    M3.Txt { id: promptLabel; anchors.centerIn: parent; role: "bodySmall"; text: Lang.t("Text")
                        color: promptField.activeFocus ? M3.Md.primary : M3.Md.surfaceVariantInk }
                }
                M3.IconButton {
                    anchors.right: parent.right; anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    visible: promptField.text !== promptCard.saved
                    icon: "check"
                    tip: Lang.t("Use this text")
                    onClicked: { promptCard.save(promptField.text); promptField.focus = false }
                }
            }
        }
    }

    ColumnLayout {
        visible: page.tabNow === "wallpaper" && page.propsShown.length > 0
        Layout.fillWidth: true
        spacing: 12

        // Title, then: find a setting, only the changed ones, open or close all, restore.
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 8
            spacing: 8
            M3.Txt { Layout.leftMargin: 16; role: "titleSmall"; text: Lang.t("Settings of this wallpaper"); color: M3.Md.primary }
            M3.Txt { role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                text: page.changedNow > 0 ? Lang.t("%1 of %2 changed", page.changedNow, page.propsShown.length) : Lang.t("%1 settings", page.propsShown.length) }
            Item { Layout.fillWidth: true }
            M3.Button {
                visible: page.propGroups.filter(g => g.label !== "").length > 1 && !page.propFiltering
                variant: "text"
                icon: page.allOpen ? "unfold_less" : "unfold_more"
                text: page.allOpen ? Lang.t("Close all") : Lang.t("Open all")
                onClicked: page.setAllGroups(!page.allOpen)
            }
            M3.Button {
                visible: page.changedNow > 0
                variant: "text"
                icon: "restart_alt"
                text: Lang.t("Restore all")
                onClicked: Config.wpSet(page.keyNow, "props", {})
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            M3.SearchBar {
                Layout.fillWidth: true
                Layout.maximumWidth: 520
                implicitHeight: 48
                radius: 24
                placeholder: Lang.t("Find a setting")
                text: page.propSearch
                onTextChanged: page.propSearch = text
            }
            M3.Chip {
                visible: page.changedNow > 0
                icon: "edit"
                text: Lang.t("Changed") + " · " + page.changedNow
                selected: page.changedOnly
                onClicked: page.changedOnly = !page.changedOnly
            }
            Item { Layout.fillWidth: true }
        }
        M3.Txt {
            visible: page.propGroupsShown.length === 0
            Layout.leftMargin: 16
            role: "bodyMedium"
            color: M3.Md.surfaceVariantInk
            text: Lang.t("No setting matches.")
        }

        Repeater {
            model: page.propGroupsShown

            ColumnLayout {
                id: group
                required property var modelData
                required property int index
                readonly property int at: page.propGroups.findIndex(g => g.key === modelData.key)
                readonly property bool open: page.propFiltering || page.groupOpen(page.propGroups[at] ?? modelData, at)
                readonly property int changed: modelData.items.filter(p => page.savedNow[p.key] !== undefined).length
                Layout.fillWidth: true
                spacing: 8

                M3.Txt {
                    visible: group.modelData.caption !== ""
                    Layout.leftMargin: 16; Layout.topMargin: 8
                    role: "labelLarge"
                    text: group.modelData.caption
                    color: M3.Md.surfaceVariantInk
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: groupCol.implicitHeight + (group.modelData.label !== "" ? 0 : 0)
                    radius: M3.Md.cornerXL
                    color: M3.Md.surfaceContainer
                    ColumnLayout {
                        id: groupCol
                        width: parent.width
                        spacing: 0
                        // The group's heading: opens and closes it.
                        M3.Interactive {
                            visible: group.modelData.label !== ""
                            Layout.fillWidth: true
                            implicitHeight: 60
                            restRadius: M3.Md.cornerXL
                            color: "transparent"
                            onClicked: if (!page.propFiltering) page.toggleGroup(page.propGroups[group.at], group.at)
                            M3.Txt {
                                x: 20
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - x - groupTail.width - 24
                                role: "titleMedium"
                                text: group.modelData.label
                                elide: Text.ElideRight
                            }
                            Row {
                                id: groupTail
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 8
                                Rectangle {
                                    visible: group.changed > 0
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: chTxt.implicitWidth + 16; height: 24; radius: 12
                                    color: M3.Md.secondaryContainer
                                    M3.Txt { id: chTxt; anchors.centerIn: parent; role: "labelMedium"; color: M3.Md.secondaryContainerInk
                                        text: Lang.t("%1 changed", group.changed) }
                                }
                                M3.Txt {
                                    anchors.verticalCenter: parent.verticalCenter
                                    role: "labelLarge"; color: M3.Md.surfaceVariantInk
                                    text: group.modelData.items.length
                                }
                                M3.Icon {
                                    visible: !page.propFiltering
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: group.open ? "expand_less" : "expand_more"
                                    size: 24
                                    color: M3.Md.surfaceVariantInk
                                }
                            }
                        }
                        GridLayout {
                            id: cells
                            visible: group.open
                            Layout.fillWidth: true
                            Layout.leftMargin: 8; Layout.rightMargin: 8
                            Layout.topMargin: group.modelData.label !== "" ? 0 : 8
                            Layout.bottomMargin: 8
                            columns: page.width >= 760 ? 2 : 1
                            columnSpacing: 6
                            rowSpacing: 6
                            Repeater {
                                model: group.open ? group.modelData.items : []
                                PropCell {
                                    required property var modelData
                                    p: modelData
                                    columns: cells.columns
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- live wallpaper options (QML packages) ----------------------------------------------
    M3.ListGroup {
        id: liveOptions
        readonly property var info: Wallpapers.liveInfo(Config.liveId)
        readonly property var values: Wallpapers.liveValues(Config.liveId)
        visible: !!info && page.kindNow === "live" && page.tabNow === "wallpaper"
        Layout.fillWidth: true
        title: Lang.t("Settings of this wallpaper")

        Repeater {
            model: liveOptions.info ? liveOptions.info.options : []

            Row3 {
                id: opt
                required property var modelData
                required property int index
                readonly property var value: liveOptions.values[modelData.key]
                readonly property string kind: modelData.type || (typeof modelData.default === "boolean" ? "toggle" : "slider")
                readonly property real lo: modelData.min ?? 0
                readonly property real hi: modelData.max ?? 1
                readonly property real stepSize: modelData.step ?? 0.01
                function save(v) { Config.setLiveOption(Config.liveId, modelData.key, String(v)) }

                icon: kind === "toggle" ? "toggle_on" : (kind === "choice" ? "format_list_bulleted" : "tune")
                accent: index + 1
                lobes: [8, 4, 0, 5][index % 4]
                headline: modelData.label || modelData.key
                clickable: kind === "toggle"
                onClicked: save(!(value === true))
                trailing: Component {
                    Row {
                        spacing: 8
                        M3.Txt {
                            visible: opt.kind === "slider"
                            anchors.verticalCenter: parent.verticalCenter
                            role: "titleMedium"; emphasized: true
                            text: Number(opt.value ?? 0).toFixed(opt.stepSize >= 1 ? 0 : (opt.stepSize >= 0.1 ? 1 : 2))
                            color: M3.Md.primary
                        }
                        M3.Switch {
                            visible: opt.kind === "toggle"
                            anchors.verticalCenter: parent.verticalCenter
                            checked: opt.value === true
                            onToggled: opt.save(!checked)
                        }
                    }
                }
                M3.Slider {
                    visible: opt.kind === "slider"
                    width: parent.width
                    trackHeight: 32
                    step: Math.max(0.01, opt.stepSize / Math.max(0.0001, opt.hi - opt.lo))
                    labelOf: v => Number(opt.lo + v * (opt.hi - opt.lo)).toFixed(opt.stepSize >= 1 ? 0 : (opt.stepSize >= 0.1 ? 1 : 2))
                    value: (Number(opt.value ?? opt.lo) - opt.lo) / Math.max(0.0001, opt.hi - opt.lo)
                    onMoved: v => {
                        const snapped = Math.round((opt.lo + v * (opt.hi - opt.lo)) / opt.stepSize) * opt.stepSize
                        if (Math.abs(snapped - Number(opt.value)) > 0.00001) opt.save(Number(snapped.toFixed(4)))
                    }
                }
                M3.Segmented {
                    visible: opt.kind === "choice"
                    width: parent.width; fill: true
                    value: opt.value
                    options: page.seg(opt.modelData.choices)
                    onPicked: id => opt.save(id)
                }
            }
        }
    }
}
