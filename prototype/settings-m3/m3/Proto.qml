pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// State of the settings prototype. Nothing is written back to Config: the
// style, variant, intensity and the monitor layout are chosen here only.
Singleton {
    id: p

    // This redesign is Voidline 0.4.2 "Starlight" (the shell itself still
    // reports Shell.version until it ships).
    readonly property string version: "0.4.2"
    readonly property string codename: "Starlight"
    property string page: "home"
    property string query: ""
    property string style: ["voidline", "windows", "macos"].includes(Config.style) ? Config.style : "voidline"
    property var variants: ({ voidline: ["small", "normal", "big"].includes(Config.voidSize) ? Config.voidSize : "normal", windows: Config.winVariant === "pills" ? "pills" : "taskbar", macos: "dock" })
    function variantOf(s) { return variants[s] }
    function setVariant(s, v) { const o = Object.assign({}, variants); o[s] = v; variants = o }
    property real intensity: Config.colorIntensity
    property bool dark: Config.dark
    function intensityName(i) { return i < 0.2 ? "Dezent" : i < 0.4 ? "Sanft" : i <= 0.6 ? "Standard" : i <= 0.8 ? "Satt" : "Kräftig" }
    readonly property var styleNames: ({ voidline: "Voidline", windows: "Windows", macos: "macOS" })

    // Destinations grouped by task. The redesign folds the 30 pages of the
    // current settings into 15 (see `merged` for where each one went).
    readonly property var groups: [
        { title: "", items: [{ id: "home", icon: "home", label: "Start" }] },
        { title: "Aussehen", items: [
            { id: "styles", icon: "dashboard_customize", label: "Styles" },
            { id: "colours", icon: "palette", label: "Hintergrund & Farben" },
            { id: "windows", icon: "select_window", label: "Fenster & Leiste" },
            { id: "widgets", icon: "widgets", label: "Widgets" }] },
        { title: "Verbinden", items: [
            { id: "network", icon: "lan", label: "Netzwerk" },
            { id: "devices", icon: "devices_other", label: "Geräte" },
            { id: "sound", icon: "volume_up", label: "Ton" },
            { id: "displays", icon: "monitor", label: "Displays" }] },
        { title: "Apps", items: [
            { id: "apps", icon: "apps", label: "Apps" },
            { id: "games", icon: "sports_esports", label: "Spiele" },
            { id: "notifications", icon: "notifications", label: "Benachrichtigungen" }] },
        { title: "Bedienen", items: [
            { id: "input", icon: "keyboard", label: "Tastatur & Maus" },
            { id: "access", icon: "accessibility_new", label: "Barrierefreiheit" }] },
        { title: "System", items: [
            { id: "power", icon: "bolt", label: "Energie & Sperre" },
            { id: "account", icon: "person", label: "Konto & Zeit" },
            { id: "about", icon: "info", label: "Info" }] }
    ]
    readonly property var built: ["home", "styles", "colours", "windows", "widgets", "network", "devices", "streamdeck", "tablet", "desktop", "screens", "sound", "displays",
        "apps", "games", "notifications", "input", "access", "power", "account", "about"]
    // Old page (shell/settings/Pages.qml) → new page. Every old id is here.
    readonly property var merged: ({
        home: "home", style: "styles", colours: "colours", appslook: "colours", interface: "windows", wm: "windows",
        widgets: "widgets", lockscreen: "power", network: "network", bluetooth: "devices", phone: "devices",
        printers: "devices", drives: "devices", tablet: "tablet", streamdeck: "streamdeck", sound: "sound",
        display: "displays", install: "apps", apps: "apps", menu: "apps", notifications: "notifications",
        games: "games", shortcuts: "input", access: "access", power: "power", users: "account",
        datetime: "account", about: "about"
    })

    // ---- widgets (preview only) ----
    // expressive: solid tonal surfaces (the default); frosted: see-through;
    // liquid: glass with a light rim, only while the experimental flag is on.
    property string widgetLook: "expressive"
    // ---- desktop (Config.barTint / barOpacity / winSize) ----
    property string barTone: "neutral"          // neutral | tinted | accent | glass
    property real barAlpha: -1                  // -1 = the style's own
    // Willkommen / Sperrbildschirm / Anmeldung (SDDM) on the screens page.
    property string screen: "welcome"           // welcome | lock | login
    property real introT: -1                    // >= 0 freezes the intro at that second
    property bool loginAsk: false               // login: resting or asking
    // Widgets page: zoom on one screen ("" = all), unplugged screens (simulated).
    property string deskView: ""
    property var deskGone: []
    // Game launcher: the art chooser (SteamGridDB) open.
    property bool gameArt: false
    // Wallpaper picker tab: all | image | live | engine | workshop
    property string wallTab: "all"
    property string deskPanel: ""               // "" | "launcher" | "quick" on the desktop page
    property string winSize: ["small", "normal", "big"].includes(Config.winSize) ? Config.winSize : "normal"
    // Rounded heavy numerals like the reference need Nunito (package
    // ttf-nunito); without it Inter Display stands in.
    readonly property bool roundFont: Qt.fontFamilies().indexOf("Nunito") >= 0
    readonly property string displayFont: roundFont ? "Nunito" : "Inter Display"
    // Recording (simulated): screen via wf-recorder, or OBS via obs-websocket.
    property string widgetPick: ""
    property string widgetOpt: ""
    property string widgetVar: ""     // "id=1" / "id=0" from IPC
    property bool recording: false
    property string recSource: "screen"         // screen | obs
    property real recSince: 0
    property bool glassLab: false
    onGlassLabChanged: if (!glassLab && widgetLook === "liquid") widgetLook = "expressive"

    // ---- wallpaper and colours (preview only; Config is not written) ----
    property string wallpaper: Config.wallpaperPath
    property string wallpaperName: "Aktueller Hintergrund"
    // What was picked in the gallery: a Wallpaper Engine folder or a picture.
    property string wallpaperKey: ""

    // ---- Wallpaper Engine previews that fit your settings ----
    // engine-preview.py renders a scene once with its saved properties and
    // keeps the picture in ~/.config/voidline/previews; the workshop's own
    // preview only shows the defaults. Every page that shows the wallpaper
    // (this, the widgets desk, the style previews) uses that picture.
    readonly property string realConf: Quickshell.env("HOME") + "/.config/voidline"
    readonly property string previewTool: Quickshell.shellDir + "/engine-preview.py"
    property var engineItems: []
    property string capturing: ""          // the folder being rendered
    readonly property string currentEngine: Config.wallpaper.startsWith("engine:") ? Config.wallpaper.slice(7).split("|")[0] : ""
    function engineShown(it) { return it.shot && it.fresh ? it.shot : it.thumb }
    function engineOf(dir) { return engineItems.find(i => i.dir === dir) || null }
    function captureEngine(dir) { if (capturing) return; capturing = dir; capture.running = true }
    Process {
        id: engineList
        running: true
        environment: ({ VOIDLINE_CONF: p.realConf })
        command: ["python3", "-I", p.previewTool, "list"]
        stdout: StdioCollector { onStreamFinished: {
            p.engineItems = text.split("\n").filter(l => l).map(l => JSON.parse(l))
            // the wallpaper in use: show it as it really looks
            const cur = p.engineOf(p.currentEngine)
            if (cur && (p.wallpaperKey === "" || p.wallpaperKey === cur.dir)) {
                p.wallpaperKey = cur.dir; p.wallpaperName = cur.name; p.wallpaper = p.engineShown(cur)
            } else if (p.wallpaperKey) {
                const it = p.engineOf(p.wallpaperKey)
                if (it) p.wallpaper = p.engineShown(it)
            }
        } }
    }
    Process {
        id: capture
        environment: ({ VOIDLINE_CONF: p.realConf })
        command: ["python3", "-I", p.previewTool, "capture", p.capturing]
        onExited: { p.capturing = ""; engineList.running = true }
    }
    property string colorSource: "wallpaper"     // wallpaper | custom
    property int wallPick: 0
    property color accent: Config.accent
    property string schemeStyle: "tonal"        // tonal | vibrant | expressive | neutral
    readonly property var schemeStyles: [
        { id: "tonal", label: "Tonal", text: "Ruhig, eine Farbe in Abstufungen" },
        { id: "vibrant", label: "Lebendig", text: "Kräftige Akzente, nahe Farbtöne" },
        { id: "expressive", label: "Ausdrucksstark", text: "Kontrastfarbe als dritte Farbe" },
        { id: "neutral", label: "Neutral", text: "Fast grau, Farbe nur als Hauch" }
    ]
    // Up to four distinct seeds from the wallpaper: colourful first, each
    // hue at least 30° from the ones already taken.
    readonly property var wallColors: {
        const cs = quant.colors.map(c => ({ c: c, l: Md.lchOf(c) })).filter(x => x.l.l > 12 && x.l.l < 94 && x.l.c > 10)
        cs.sort((a, b) => b.l.c - a.l.c)
        const out = []
        for (const x of cs) {
            if (out.every(o => { const d = Math.abs(o.l.h - x.l.h); return Math.min(d, 360 - d) > 30 })) out.push(x)
            if (out.length === 4) break
        }
        // Fewer than four: fill up with turns of the strongest hue, as
        // Android does, so there is always a choice.
        const res = out.map(x => x.c)
        if (out.length) for (const turn of [60, 180, 300]) {
            if (res.length >= 4) break
            const b = out[0].l
            res.push(Md.tone({ h: (b.h + turn) % 360, c: Math.max(b.c, 30) }, Math.max(40, Math.min(70, b.l))))
        }
        return res
    }
    readonly property color seed: colorSource === "wallpaper" && wallColors.length ? wallColors[Math.min(wallPick, wallColors.length - 1)] : accent
    property ColorQuantizer quant: ColorQuantizer {
        source: p.wallpaper ? "file://" + p.wallpaper : ""
        depth: 4
        rescaleSize: 96
    }

    // Energy and lock (simulated; nothing here reaches the system). This
    // PC has no battery: the PC design is the default, the laptop a preview.
    property bool laptop: false
    property var battery: ({ percent: 72, charging: false, left: 223 })
    property string powerMode: "balanced"
    // Example times: the real config may have every step off, which would
    // leave the timeline empty in a design preview.
    property int lockAfter: 5
    property int screenOffAfter: 10
    property int sleepAfter: 30
    property bool lockOnSleep: Config.lockOnSleep
    property bool lockLive: true
    property int lockFps: Config.lockFps
    property bool chargeLimit: true
    property bool batteryWarnings: Config.batteryWarnings
    readonly property var minuteSteps: [0, 1, 2, 5, 10, 15, 30, 60]
    function minutesName(m) { return m === 0 ? "Nie" : m === 60 ? "1 Std" : m + " Min" }
    // Detail pages under a destination: reached from it, shown with a back
    // arrow, its destination stays marked in the navigation.
    readonly property var subpages: ({
        streamdeck: { id: "streamdeck", label: "Stream Deck", icon: "grid_view", parent: "devices" },
        tablet: { id: "tablet", label: "Zeichentablett", icon: "stylus", parent: "devices" },
        desktop: { id: "desktop", label: "Desktop", icon: "desktop_windows", parent: "styles" },
        screens: { id: "screens", label: "Bildschirme der Shell", icon: "wallpaper", parent: "styles" }
    })
    function parentOf(id) { return subpages[id] ? subpages[id].parent : id }
    function itemOf(id) {
        for (const g of groups) for (const it of g.items) if (it.id === id) return it
        return subpages[id] || null
    }

    // Simulated displays. Logical size = pixels / scale, swapped when turned.
    property var monitors: [
        { name: "DP-3", model: "27\" QHD", w: 2560, h: 1440, hz: 165, scale: 1.0, turn: 0, x: 0, y: 0, primary: true },
        { name: "DP-2", model: "24\" Full HD", w: 1920, h: 1080, hz: 144, scale: 1.0, turn: 0, x: 2560, y: 360, primary: false },
        { name: "HDMI-A-1", model: "22\" Full HD", w: 1920, h: 1080, hz: 60, scale: 1.25, turn: 90, x: -864, y: -96, primary: false }
    ]
    property var applied: JSON.parse(JSON.stringify(monitors))
    readonly property bool dirty: JSON.stringify(monitors) !== JSON.stringify(applied)
    property int selected: 0
    function size(m) {
        const t = m.turn % 180 !== 0
        return { w: Math.round((t ? m.h : m.w) / m.scale), h: Math.round((t ? m.w : m.h) / m.scale) }
    }
    function update(i, change) {
        const list = monitors.map(m => Object.assign({}, m))
        Object.assign(list[i], change)
        monitors = list
    }
}
