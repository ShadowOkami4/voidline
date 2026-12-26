pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// User settings. Stored as plain JSON in ~/.config/voidline/config.json so they
// can be edited by hand, by the shell, or by voidlinectl. Unknown keys are kept.
Singleton {
    id: root

    readonly property string dir: (Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/voidline"
    readonly property string path: dir + "/config.json"

    // "voidline" | "windows" | "macos"
    property alias style: data.style
    property alias dark: data.dark
    property alias accent: data.accent
    // 0 (subtle) .. 1 (vivid); 0.5 is the standard strength of the palette.
    property alias colorIntensity: data.colorIntensity
    // The scene on the lock screen: frames per second (0 = every frame) and
    // the width of the copy in pixels (0 = the screen's own).
    property alias lockFps: data.lockFps
    property alias lockSharp: data.lockSharp
    property alias wallpaper: data.wallpaper
    property alias wallpaperColors: data.wallpaperColors
    // Which of the wallpaper's colour schemes is in use (Theme.wallSeeds).
    property alias wallPick: data.wallPick
    // Material colour style of the Starlight scheme: tonal | vibrant | expressive | neutral.
    property alias colorStyle: data.colorStyle
    property alias clock24h: data.clock24h
    property alias reduceMotion: data.reduceMotion
    // The best round of the About page's little game.
    property alias voidBest: data.voidBest
    property alias doNotDisturb: data.doNotDisturb
    // Popups: seconds on screen, how many at once, urgent ones stay until dismissed.
    property alias notifTimeout: data.notifTimeout
    property alias notifMaxPopups: data.notifMaxPopups
    property alias notifKeepUrgent: data.notifKeepUrgent
    property alias clockSeconds: data.clockSeconds
    // Changed shortcuts, one "action=SUPER+SHIFT+N" entry each ("action=" is off).
    property alias keybinds: data.keybinds
    property alias pinnedApps: data.pinnedApps
    property alias workspaceCount: data.workspaceCount
    // Close / minimise / fill buttons for the active window, in the bar.
    property alias windowButtons: data.windowButtons
    property alias trayMenuFirst: data.trayMenuFirst
    property alias bellZone: data.bellZone
    property alias windowTones: data.windowTones
    property alias barOpacity: data.barOpacity
    property alias dockOpacity: data.dockOpacity
    property alias clockZone: data.clockZone
    property alias workspaceZone: data.workspaceZone
    property alias barClockLayout: data.barClockLayout
    property alias clockFirst: data.clockFirst
    property alias barPairGap: data.barPairGap
    property alias workspaceStep: data.workspaceStep
    property alias workspaceNumbers: data.workspaceNumbers
    property alias barBlur: data.barBlur
    property alias dockBlur: data.dockBlur
    property alias tintGtk4: data.tintGtk4
    property alias themeExternal: data.themeExternal
    property alias barTint: data.barTint
    property alias barTone: data.barTone
    property alias tabletIdentity: data.tabletIdentity
    // Whole-shell size factor (0.5 - 1.5). Applied at start by start.sh.
    property alias uiScale: data.uiScale
    // Terminal used for apps that need one (launched as: <terminal> -e <command>).
    property alias terminal: data.terminal
    property bool loaded: false

    // Minutes of inactivity before each step; 0 switches the step off.
    property alias lockAfter: data.lockAfter
    property alias screenOffAfter: data.screenOffAfter
    property alias sleepAfter: data.sleepAfter
    property alias lockOnSleep: data.lockOnSleep
    property alias nightLight: data.nightLight
    property alias nightLightTemp: data.nightLightTemp
    // Keep GTK/libadwaita apps in step with the shell's dark or light theme.
    property alias syncAppTheme: data.syncAppTheme
    // Give GTK apps (the file manager, settings dialogs, ...) Voidline's colours.
    property alias appColors: data.appColors
    property alias terminalColors: data.terminalColors
    // Do not disturb switches itself off at this time (ms since 1970); 0 = stays on.
    property alias dndUntil: data.dndUntil
    // By the clock: night light in the evening, do not disturb at night.
    property alias nightLightAuto: data.nightLightAuto
    property alias nightLightFrom: data.nightLightFrom
    property alias nightLightTo: data.nightLightTo
    property alias dndAuto: data.dndAuto
    property alias dndFrom: data.dndFrom
    property alias dndTo: data.dndTo
    // Apps whose notifications never pop up (they still land in the list).
    property alias notifMuted: data.notifMuted
    property alias desktopIcons: data.desktopIcons
    property alias batteryWarnings: data.batteryWarnings
    // Stronger text and outlines.
    property alias highContrast: data.highContrast
    // On-screen keyboard on show, and the screen reader (Orca) running.
    property alias onScreenKeyboard: data.onScreenKeyboard
    property alias screenReader: data.screenReader
    // Magnifier: how far the screen is zoomed around the pointer (1 = off).
    property alias zoom: data.zoom
    // Colour filter for the whole screen: "" | grayscale | invert | protan | deutan | tritan
    property alias colourFilter: data.colourFilter
    // Tablet mode: a keyboard button in the bar and swiping between
    // workspaces on a touch screen.
    property alias tabletMode: data.tabletMode
    // Windows style: the taskbar hides until the pointer reaches the bottom
    // edge; its buttons centred or on the left; a smaller taskbar; the
    // workspaces on it or not.
    property alias winAutoHide: data.winAutoHide
    property alias winAlign: data.winAlign
    property alias winSmall: data.winSmall
    // "small" | "normal" | "big"; empty: from winSmall (older settings).
    property alias winSize: data.winSize
    // Voidline style: the bar "small" | "normal" | "big".
    property alias voidSize: data.voidSize
    // macOS style: the dock hides until the pointer reaches the bottom edge.
    property alias macDockAutoHide: data.macDockAutoHide
    property alias experimentalMinimize: data.experimentalMinimize
    property alias winWorkspaces: data.winWorkspaces
    // Windows style: one bar ("taskbar") or three floating pills ("pills").
    // Each pill lists what it holds, in order: start, tasks, workspaces,
    // clock, tray, status, windows. Bar widgets of the same zone follow.
    property alias winVariant: data.winVariant
    property alias winPillsLeft: data.winPillsLeft
    property alias winPillsCenter: data.winPillsCenter
    property alias winPillsRight: data.winPillsRight
    // Room between the things in one pill, in pixels.
    property alias winPillGap: data.winPillGap
    // Windows and macOS: the start button shows the style's own symbol, the
    // Voidline logo ("logo") or the logo in one colour ("mono").
    property alias startIcon: data.startIcon
    // Open a screenshot in the editor (swappy) before saving, when installed.
    property alias screenshotEdit: data.screenshotEdit
    // The screenshot picker adds a strip with what was taken, where and when (for feedback).
    property alias screenshotDetails: data.screenshotDetails
    // Notifications, the volume pill and the reload hint never show up in a screen share.
    property alias shareHidesNotes: data.shareHidesNotes
    // Emoji picked last, newest first (the emoji picker's "Recent").
    property alias emojiRecent: data.emojiRecent
    // Town for the weather in the calendar; empty = no weather, nothing is requested.
    property alias weatherPlace: data.weatherPlace
    // Where the launcher's "search the web" goes; %s stands for the words.
    property alias webSearch: data.webSearch
    // iCal addresses of calendars shown next to your own events.
    property alias calendars: data.calendars
    // Alarms, "HH:MM|repeat|on", and clocks for other places (time zones).
    property alias alarms: data.alarms
    property alias worldClocks: data.worldClocks
    // A notification ten minutes before an event with a time.
    property alias eventReminders: data.eventReminders
    // Language of the shell: "" follows the system, otherwise "en", "de", ...
    property alias language: data.language
    // A different picture on single screens, one "screen name=path" entry each.
    property alias screenWallpapers: data.screenWallpapers
    // The Workshop's age ratings shown in the wallpaper picker, as Wallpaper
    // Engine's filter has them; Mature only after confirming 18+ once.
    property alias workshopRatings: data.workshopRatings
    property alias workshopAdult: data.workshopAdult
    function screenWallpaper(name) {
        const e = screenWallpapers.find(x => x.startsWith(name + "="))
        return e ? e.slice(name.length + 1) : ""
    }
    function setScreenWallpaper(name, path) {
        const rest = screenWallpapers.filter(x => !x.startsWith(name + "="))
        screenWallpapers = path.length > 0 ? rest.concat([name + "=" + path]) : rest
    }
    // Names for workspaces, one "number=name" entry each.
    property alias workspaceNames: data.workspaceNames
    function workspaceName(index) {
        const e = workspaceNames.find(x => x.startsWith(index + "="))
        return e ? e.slice(String(index).length + 1) : ""
    }
    function setWorkspaceName(index, name) {
        const rest = workspaceNames.filter(x => !x.startsWith(index + "="))
        const clean = String(name).trim().slice(0, 24)
        workspaceNames = clean.length > 0 ? rest.concat([index + "=" + clean]) : rest
    }
    // Make plugged-in drives ready and offer to open them.
    property alias automount: data.automount
    // A notification when updates are waiting.
    property alias updateNotify: data.updateNotify
    property alias snapshotBeforeUpdate: data.snapshotBeforeUpdate
    property alias lastSnapshot: data.lastSnapshot
    // Also search the AUR (packages made by other Arch users, not checked).
    property alias aurSearch: data.aurSearch
    // The day the last update notice was shown, so restarts do not repeat it.
    property alias updateToldOn: data.updateToldOn
    // The VPN the quick settings tile switched on last.
    property alias vpnLast: data.vpnLast
    property alias phoneFirewall: data.phoneFirewall
    property alias remoteAllowed: data.remoteAllowed
    property alias remoteImported: data.remoteImported
    property alias welcomed: data.welcomed
    // Light during the day (7:00 to 19:00), dark at night.
    property alias autoTheme: data.autoTheme
    // Font for the shell; "" picks the best one installed.
    property alias font: data.font
    // Game mode: effects off, live wallpaper paused, no popups.
    property alias gameMode: data.gameMode
    property alias gameModePolicy: data.gameModePolicy
    property alias gameStillWidgets: data.gameStillWidgets
    // The start profile (Settings > Games, shown on the game screen):
    // "gamemode", "mangohud", "gamescope", "lsfg"; frame generation ×2–4.
    property alias gameProfile: data.gameProfile
    property alias gameMultiplier: data.gameMultiplier
    // Where each screen sits: "name=x,y", or "name=off" / "name=mirror",
    // optionally with the place it had before: "name=off@x,y".
    property alias displayPlaces: data.displayPlaces

    // Window-manager settings. `desktop` is shared by every compositor so the
    // look carries over when you switch; `hyprland` and `niri` hold extras.
    property alias desktop: data.desktop
    property alias hyprland: data.hyprland
    property alias niri: data.niri
    // Saved display modes, one "name|mode|scale" entry per output.
    property alias displays: data.displays
    // The display setup of every set of screens seen so far, one JSON entry
    // each: { key, places, displays }. Kept up to date by WmConfig.
    property alias displayProfiles: data.displayProfiles
    // Several screens: the one for notifications and for panels opened
    // before any screen had the focus ("" = the first one).
    property alias mainScreen: data.mainScreen
    // Screens without bar (and dock), by name, e.g. a pen display.
    property alias barHidden: data.barHidden
    // The screen a drawing tablet's pen works on ("" = all screens).
    property alias tabletScreen: data.tabletScreen
    // OpenTabletDriver, once installed, is kept running after every login.
    property alias tabletDaemon: data.tabletDaemon
    // The full surface of each tablet seen, in mm: { name: [w, h] }.
    property alias tabletSizes: data.tabletSizes
    // The screen each workspace belongs on: { "3": "HDMI-A-1" }. A workspace
    // moved away because its screen went off goes back when it returns.
    property alias screenHomes: data.screenHomes

    // "default" is the bundled Orbit wallpaper, "" is none, "live:<id>" a live
    // wallpaper package, anything else an image path.
    readonly property string liveDir: wallpaperDir + "/live"
    readonly property string liveId: wallpaper.startsWith("live:") ? wallpaper.slice(5).replace(/[^A-Za-z0-9_-]/g, "") : ""
    property alias liveOptions: data.liveOptions
    property alias livePauseOnBattery: data.livePauseOnBattery
    property alias livePauseWhenCovered: data.livePauseWhenCovered
    property alias liveFps: data.liveFps

    // Saved option values of live wallpaper `id`, as { key: "value" }.
    function liveSaved(id) {
        const out = {}
        for (const e of liveOptions) {
            const m = e.match(/^([^.=]+)\.([^.=]+)=(.*)$/)
            if (m && m[1] === id) out[m[2]] = m[3]
        }
        return out
    }
    function setLiveOption(id, key, value) {
        const prefix = id + "." + key + "="
        liveOptions = liveOptions.filter(e => !e.startsWith(prefix)).concat([prefix + value])
    }

    readonly property string wallpaperDir: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/voidline/wallpapers"
    function aspectDir(screen) {
        return screen && screen.height > 0 && screen.width / screen.height < 1.69 ? "16x10" : "16x9"
    }
    // The file to show on `screen`: bundled wallpapers switch to the
    // composition made for that screen's aspect ratio.
    function wallpaperFor(screen) {
        const dir = wallpaperDir + "/" + aspectDir(screen) + "/"
        // A picture chosen for this screen alone wins.
        const own = screen ? screenWallpaper(screen.name) : ""
        if (own.startsWith("video:") || own.startsWith("engine:")) return stillOf(own)
        if (own.length > 0) {
            const mine = own.match(/\/voidline\/wallpapers\/16x(?:9|10)\/([^\/]+)$/)
            return mine ? dir + mine[1] : own
        }
        if (wallpaper === "default") return dir + "voidline-orbit.png"
        // Videos: their still picture stands in while loading, on the lock
        // screen and for the palette.
        if (wallpaper.startsWith("video:") || wallpaper.startsWith("engine:")) return stillOf(wallpaper)
        // Live wallpapers: the still preview stands in while loading and
        // provides the colours for the palette.
        if (liveId.length > 0) return liveDir + "/" + liveId + "/preview.png"
        const bundled = wallpaper.match(/\/voidline\/wallpapers\/16x(?:9|10)\/([^\/]+)$/)
        return bundled ? dir + bundled[1] : wallpaper
    }
    readonly property string wallpaperPath: wallpaperFor(Quickshell.screens[0] ?? null)

    // A video wallpaper is saved as "video:<video file>|<still picture>".
    function videoEntry(video, still) { return "video:" + video + "|" + still }
    function videoOf(entry) { return entry.startsWith("video:") ? entry.slice(6).split("|")[0] : "" }
    function stillOf(entry) {
        if (entry.startsWith("video:")) return entry.slice(6).split("|")[1] || ""
        if (entry.startsWith("engine:")) return entry.slice(7).split("|")[1] || ""
        return entry
    }
    // A Wallpaper Engine scene or web wallpaper, drawn by rl-wallpaper-engine:
    // "engine:<folder>|<preview picture>". The preview stands in for it.
    function engineEntry(dir, still) { return "engine:" + dir + "|" + still }
    function engineOf(entry) { return entry.startsWith("engine:") ? entry.slice(7).split("|")[0] : "" }
    function entryFor(name) { return (name ? screenWallpaper(name) : "") || wallpaper }

    // Settings of one wallpaper, kept per wallpaper (its folder or video file):
    // { sound, volume (0-100), speed, props: { name: value } }.
    property alias wallpaperSettings: data.wallpaperSettings
    // Goes up when engine-preview.py rendered a Wallpaper Engine item anew,
    // so the palette reads the new picture (not saved).
    property int previewStamp: 0
    function keyOf(entry) { return videoOf(entry) || engineOf(entry) }
    function wpGet(key, name, fallback) {
        const s = key ? wallpaperSettings[key] : undefined
        return s && s[name] !== undefined ? s[name] : fallback
    }
    function wpSet(key, name, value) {
        if (!key) return
        const all = Object.assign({}, wallpaperSettings)
        all[key] = Object.assign({}, all[key] ?? {})
        all[key][name] = value
        wallpaperSettings = all
    }
    function wpProps(key) { return wpGet(key, "props", {}) }
    function wpSetProp(key, prop, value) { wpSet(key, "props", Object.assign({}, wpProps(key), { [prop]: value })) }
    function wpReset(key) {
        const all = Object.assign({}, wallpaperSettings)
        delete all[key]
        wallpaperSettings = all
    }
    // Wallpaper Engine scenes: mute while another app plays sound, particles.
    property alias engineAutomute: data.engineAutomute
    property alias engineParticles: data.engineParticles
    // The rl-wallpaper-engine program; "" = the one on PATH.
    property alias engineProgram: data.engineProgram
    // Sound effects and filters (Audio.qml): short system sounds, an
    // equaliser in front of the output in use (gains per output, by its
    // PipeWire name), and a noise filter on the microphone.
    property alias systemSounds: data.systemSounds
    property alias quietInGames: data.quietInGames
    property alias eqOn: data.eqOn
    property alias eqBands: data.eqBands
    property alias noiseFilter: data.noiseFilter
    property alias noiseVad: data.noiseVad
    // The video to play on `screen`, or "".
    function videoFor(screen) {
        const own = screen ? screenWallpaper(screen.name) : ""
        return videoOf(own.length > 0 ? own : wallpaper)
    }

    // How the picture fills the screen: "fill" (crop), "fit", "stretch",
    // "center" or "tile", and where it sits: "center", "top", "bottom",
    // "left" or "right". One screen may differ: "name=fit/align" entries.
    property alias wallpaperFit: data.wallpaperFit
    property alias wallpaperAlign: data.wallpaperAlign
    property alias screenFits: data.screenFits
    readonly property var fits: ["fill", "fit", "stretch", "center", "tile"]
    readonly property var aligns: ["center", "top", "bottom", "left", "right"]
    function fitFor(name) {
        const e = (name ? screenFits.find(x => x.startsWith(name + "=")) : null)
        const own = e ? e.slice(name.length + 1).split("/") : []
        const fit = fits.includes(own[0]) ? own[0] : (fits.includes(wallpaperFit) ? wallpaperFit : "fill")
        const align = aligns.includes(own[1]) ? own[1] : (aligns.includes(wallpaperAlign) ? wallpaperAlign : "center")
        return { fit: fit, align: align, own: !!e }
    }
    // name "" sets it for every screen that has no setting of its own.
    function setFit(name, fit, align) {
        if (!name) { wallpaperFit = fit; wallpaperAlign = align; return }
        screenFits = screenFits.filter(x => !x.startsWith(name + "=")).concat([name + "=" + fit + "/" + align])
    }
    function clearFit(name) { screenFits = screenFits.filter(x => !x.startsWith(name + "=")) }

    readonly property var styles: ["voidline", "windows", "macos"]

    function cycleStyle() {
        style = styles[(styles.indexOf(style) + 1) % styles.length]
    }

    FileView {
        id: file
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.loaded = true
        onAdapterUpdated: writeAdapter()
        // First run: the file does not exist yet, write the defaults.
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) { writeAdapter(); root.loaded = true } }

        JsonAdapter {
            id: data
            property string style: "voidline"
            property bool dark: true
            property string accent: "#8E6BFF"
            property real colorIntensity: 0.5
            property string colorStyle: "tonal"
            property int lockFps: 0
            property int lockSharp: 0
            property string wallpaper: "default"
            property bool wallpaperColors: true
            property int wallPick: 0
            property bool clock24h: true
            property bool reduceMotion: false
            property int voidBest: 0
            property bool doNotDisturb: false
            property int notifTimeout: 5
            property int notifMaxPopups: 3
            property bool notifKeepUrgent: true
            property bool clockSeconds: false
            property list<string> keybinds: []
            property int lockAfter: 10
            property int screenOffAfter: 15
            property int sleepAfter: 0
            property bool lockOnSleep: true
            property bool nightLight: false
            property int nightLightTemp: 4000
            property bool syncAppTheme: true
            property bool appColors: true
            property bool terminalColors: true
            property real dndUntil: 0
            property bool nightLightAuto: false
            property string nightLightFrom: "20:00"
            property string nightLightTo: "07:00"
            property bool dndAuto: false
            property string dndFrom: "22:00"
            property string dndTo: "07:00"
            property list<string> notifMuted: []
            property bool desktopIcons: true
            property bool batteryWarnings: true
            property bool highContrast: false
            property bool onScreenKeyboard: false
            property bool screenReader: false
            property real zoom: 1
            property string colourFilter: ""
            property bool tabletMode: false
            property bool winAutoHide: false
            property string winAlign: "center"
            property bool winSmall: false
            property string winSize: ""
            property string voidSize: "normal"
            property bool macDockAutoHide: false
            property bool experimentalMinimize: true
            property bool winWorkspaces: true
            property string winVariant: "taskbar"
            property list<string> winPillsLeft: ["workspaces"]
            property list<string> winPillsCenter: ["start", "tasks"]
            property list<string> winPillsRight: ["tray", "status", "clock"]
            property int winPillGap: 6
            property string startIcon: "symbol"
            property bool screenshotEdit: false
            property bool screenshotDetails: false
            property bool shareHidesNotes: true
            property string weatherPlace: ""
            property string webSearch: "https://duckduckgo.com/?q=%s"
            property list<string> calendars: []
            property list<string> alarms: []
            property list<string> worldClocks: []
            property list<string> emojiRecent: []
            property bool eventReminders: true
            property string language: ""
            property list<string> screenWallpapers: []
            property list<string> workshopRatings: ["Everyone"]
            property bool workshopAdult: false
            property string wallpaperFit: "fill"
            property string wallpaperAlign: "center"
            property list<string> screenFits: []
            property var wallpaperSettings: ({})
            property bool engineAutomute: true
            property bool engineParticles: true
            property string engineProgram: ""
            property bool systemSounds: false
            // Game mode holds notification popups back.
            property bool quietInGames: true
            property bool eqOn: false
            property var eqBands: ({})
            property bool noiseFilter: false
            property int noiseVad: 50
            property bool automount: true
            property bool updateNotify: true
            property bool snapshotBeforeUpdate: true
            property string lastSnapshot: ""
            property bool aurSearch: false
            property string updateToldOn: ""
            property string vpnLast: ""
            property bool phoneFirewall: false
            property list<string> remoteAllowed: []
            property bool remoteImported: false
            property bool welcomed: false
            property bool autoTheme: false
            property string font: ""
            property bool gameMode: false
            property string gameModePolicy: ""
            property bool gameStillWidgets: true
            property list<string> gameProfile: []
            property int gameMultiplier: 2
            property list<string> displayPlaces: []
            property list<string> pinnedApps: []
            property int workspaceCount: 5
            property list<string> workspaceNames: []
            property bool windowButtons: true
            property bool trayMenuFirst: false
            property string bellZone: ""
            property list<string> windowTones: []
            property int barOpacity: -1
            property int dockOpacity: 82
            property string clockZone: ""
            property string workspaceZone: ""
            property string barClockLayout: ""
            property bool clockFirst: true
            property int barPairGap: 12
            property int workspaceStep: 14
            property bool workspaceNumbers: false
            property bool barBlur: true
            property bool dockBlur: false
            property bool tintGtk4: true
            property bool themeExternal: true
            property string barTint: ""
            // neutral | tinted | accent | glass ("" = neutral, or barTint when set)
            property string barTone: ""
            property string tabletIdentity: ""
            property real uiScale: 0.75
            property string terminal: "ghostty"

            property list<string> displays: []
            property list<string> displayProfiles: []
            property string mainScreen: ""
            property list<string> barHidden: []
            property string tabletScreen: ""
            property bool tabletDaemon: true
            property var tabletSizes: ({})
            property var screenHomes: ({})
            property list<string> liveOptions: []
            property bool livePauseOnBattery: true
            property bool livePauseWhenCovered: true
            property int liveFps: 30

            property JsonObject desktop: JsonObject {
                // false: Voidline writes nothing and your own config decides.
                property bool managed: true
                // Space around the screen edge; between windows (-1: the same).
                property int gaps: 10
                property int windowGaps: -1
                property int border: 2
                property int rounding: 14
                property bool themedBorders: true
                // Border colours: "theme", "custom" (the colours below) or
                // "wm" (the window manager's own); "": from themedBorders.
                property string borderColours: ""
                // The focused window's border: one colour, or two or three
                // as a gradient at borderAngle degrees.
                property list<string> borderActive: ["#8e6bff", "#4fd6e8"]
                property string borderInactive: "#3a3a46"
                property int borderAngle: 45
                // Unfocused windows, the same way; empty: borderInactive alone.
                property list<string> borderOthers: []
                property int borderOthersAngle: 45
                property bool animations: true
                property string kbLayout: ""
                property bool naturalScroll: true
                property bool tapToClick: true
                property bool focusFollowsMouse: true
                property real pointerSpeed: 0
            }
            property JsonObject hyprland: JsonObject {
                property string layout: "dwindle"
                // Window animations: "own" (from your hyprland.lua) or one of
                // WmConfig.animStyles; animSpeed: "slow", "normal", "fast".
                property string animStyle: "own"
                property string animSpeed: "normal"
                property bool blur: true
                property bool shadows: true
                property bool dimInactive: false
                property bool vrr: true
                // Touchpad gestures: fingers used, and what each swipe does
                // ("" = nothing; see Keybinds.gestureActions).
                property int gestureFingers: 3
                property bool gestureWorkspaces: true
                property string gestureUp: "switcher"
                property string gestureDown: "minimize"
            }
            property JsonObject niri: JsonObject {
                property bool hideTitleBars: true
                property string centerColumn: "never"
                property int focusScroll: -1
                property real columnWidth: 0.5
            }
        }
    }
}
