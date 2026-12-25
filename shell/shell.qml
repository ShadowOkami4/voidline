//@ pragma UseQApplication

import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import QtQuick
import qs.core
import qs.compositor
import qs.bar
import qs.panels
import qs.settings
import qs.services

// Voidline 0.4 - a Material 3 Expressive desktop shell for Hyprland and Niri.
ShellRoot {
    id: root
    // Keep the lock surface intact and never read a half-installed QML tree.
    readonly property bool canReload: Shell.lockKnown && !Shell.locked && !installPause.running && !rearm.running
    readonly property bool autoReload: canReload && Quickshell.env("VOIDLINE_HOT_RELOAD") !== "0"
    Component.onCompleted: Quickshell.watchFiles = autoReload
    onAutoReloadChanged: Quickshell.watchFiles = autoReload
    Timer { id: installPause; interval: 120000 }
    // Reattach the watcher to the surviving generation after a parse error.
    Timer { id: rearm; interval: 150 }
    Connections {
        target: Quickshell
        function onReloadFailed(errorString) { rearm.restart() }
    }
    Timer { id: manualReload; interval: 50; onTriggered: if (root.canReload) Quickshell.reload(false) }
    ReloadNotice {}

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property var modelData

            LazyLoader {
                active: Config.wallpaper.length > 0
                Wallpaper { screen: perScreen.modelData }
            }

            // A screen can go without bar, e.g. a pen display.
            readonly property bool withBar: !Config.barHidden.includes(modelData.name)

            LazyLoader {
                active: perScreen.withBar
                Bar { screen: perScreen.modelData }
            }

            LazyLoader {
                active: Style.framed && perScreen.withBar
                Frame { screen: perScreen.modelData }
            }

            LazyLoader {
                active: Style.dock && perScreen.withBar
                Dock { screen: perScreen.modelData }
            }
        }
    }

    // First the wallpaper and the bar, so something is on screen quickly;
    // everything that is only needed later comes a moment after.
    property bool settled: false
    Timer { interval: 400; running: true; onTriggered: root.settled = true }

    // One host for the panels, on the screen they are opened on (it moves
    // there). One per screen cost start time and memory for every monitor.
    LazyLoader {
        active: root.settled
        PanelHost { screen: Shell.screen || Shell.mainScreen }
    }

    Binding { target: Shell; property: "focusedOutput"; value: Compositor.focusedOutput }

    NotificationPopups { screen: Shell.mainScreen }
    LockScreen {}
    LazyLoader { active: root.settled; AuthDialog {} }
    LazyLoader { active: root.settled; PairDialog {} }
    LazyLoader { active: root.settled; OpenWithDialog {} }
    // The game screen (Super + G): its own full-screen window.
    LazyLoader { active: root.settled; GameScreen {} }
    LazyLoader { active: root.settled; SharePicker {} }
    LazyLoader { active: root.settled; Keyboard {} }
    LazyLoader { active: root.settled; Osd {} }
    // Picking part of the screen for a screenshot (windows only while picking).
    ScreenshotPicker {}

    LazyLoader {
        active: Config.loaded && (!Config.welcomed || Shell.welcomeAgain)
        Welcome {}
    }

    // Background services start by being mentioned once.
    readonly property var services: !settled ? [] : [Tablet.ready, Idle.hasSwayidle, Clipboard.available, Appearance.available, Autostart.launched, Capture.canShoot, Access.ready, Events.ready, Drives.ready, Packages.available, Schedule.ready, LockKeys.ready, Clocks.ready]

    LazyLoader {
        active: Shell.settingsOpen
        SettingsWindow {}
    }

    // Keeps the compositor's generated settings file in step with the config.
    readonly property string wmSettingsPath: WmConfig.path

    // The UI scale is fixed when the process starts. When the setting no
    // longer matches what we were started with, restart through start.sh.
    readonly property real startedScale: parseFloat(Quickshell.env("VOIDLINE_UI_SCALE") || "0")
    readonly property real wantedScale: Math.max(0.5, Math.min(1.5, Config.uiScale))
    readonly property bool scaleStale: Config.loaded && startedScale > 0 && Math.abs(wantedScale - startedScale) > 0.004
    // Waits a moment first: the config file is written in the background, and
    // start.sh reads the scale from it. Restarting at once could read the old
    // value (or kill the shell before the new one is saved). Quick changes in
    // a row also end in one restart instead of several racing each other.
    onScaleStaleChanged: if (scaleStale) restartTimer.restart(); else restartTimer.stop()
    Timer {
        id: restartTimer
        interval: 900
        onTriggered: if (root.scaleStale) Quickshell.execDetached(["sh", Quickshell.shellDir + "/start.sh"])
    }

    // Control surface for keybinds and voidlinectl:
    //   qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell toggle launcher
    IpcHandler {
        target: "shell"

        function reload(): string {
            if (!root.canReload) return "busy"
            manualReload.restart()
            return "scheduled"
        }
        function pauseReload(): void { installPause.restart() }
        function resumeReload(): void { installPause.stop() }

        function toggle(panel: string): void { Shell.toggle(panel, null) }
        function close(): void { Shell.close() }
        function style(name: string): void {
            if (name === "next") Config.cycleStyle()
            else if (Config.styles.includes(name)) Config.style = name
        }
        function settings(): void { Shell.openSettings() }
        function settingsPage(page: string): void { Shell.openSettings(page) }
        // 0 = top of the page, 1 = bottom.
        function settingsScroll(where: string): void { Shell.settingsScrollAsked(Number(where) || 0) }
        // Change one setting, e.g.  set desktop.gaps 16   or   set style macos
        function set(key: string, value: string): string {
            const parts = key.split(".")
            let target = Config
            for (let i = 0; i < parts.length - 1; ++i) {
                target = target[parts[i]]
                if (!target) return "unknown setting: " + key
            }
            const name = parts[parts.length - 1]
            const old = target[name]
            if (old === undefined || typeof old === "function" || typeof old === "object") return "unknown setting: " + key
            if (typeof old === "boolean") target[name] = value === "true" || value === "on" || value === "1"
            else if (typeof old === "number") { if (isNaN(Number(value))) return "not a number: " + value; target[name] = Number(value) }
            else target[name] = value
            return "ok"
        }
        function lock(): void { Shell.lock() }
        // The lock screen as a preview (nothing locked, no password check) – for demos and screenshots.
        function lockPreview(): void { Shell.lockPreview() }
        // The panel of a bar widget, as a click on it opens it (for demos and screenshots):
        //   widget weather   or   widget weather settings   (its options, like a right click)
        function widget(kind: string, how: string): void { Shell.widgetAsked(kind, how === "settings") }
        // The welcome screen with its logo intro, as on the first start.
        function welcome(): void { Shell.welcome() }
        // Put the active window somewhere, for scripts and own shortcuts:
        //   snap left | right | top-left | top-right | bottom-left | bottom-right | centre | fill | tile
        function snap(where: string): string {
            const win = Compositor.focusedWindow
            if (!win) return "no active window"
            const zones = {
                "left": [0, 0, 0.5, 1], "right": [0.5, 0, 0.5, 1],
                "top-left": [0, 0, 0.5, 0.5], "top-right": [0.5, 0, 0.5, 0.5],
                "bottom-left": [0, 0.5, 0.5, 0.5], "bottom-right": [0.5, 0.5, 0.5, 0.5],
                "centre": [0.15, 0.1, 0.7, 0.8]
            }
            if (where === "fill") Compositor.toggleMaximize(win.id)
            else if (where === "tile") Compositor.tile(win.id)
            else if (zones[where]) { const z = zones[where]; Compositor.snap(win.id, { x: z[0], y: z[1], w: z[2], h: z[3] }) }
            else return "unknown place"
            return "ok"
        }
        // Send the active window to workspace n (1 = first); the view stays.
        function moveWindow(workspace: string): string {
            const win = Compositor.focusedWindow
            const ws = Compositor.workspaces[Number(workspace) - 1]
            if (!win) return "no active window"
            if (!ws) return "no such workspace"
            Compositor.moveToWorkspace(win.id, ws)
            return "ok"
        }
        // Name workspace n; an empty name removes it.
        function nameWorkspace(workspace: string, name: string): void { Config.setWorkspaceName(Number(workspace), name) }
        // Open the menu of workspace n (what a right click on its dot does).
        function workspaceMenu(workspace: string): void { Shell.openWorkspace(Compositor.workspaces[Number(workspace) - 1], null) }
        // Install paru so AUR packages go through it.
        function setupAur(): void { Shell.openSettings("install"); Packages.setupAurHelper() }
        // Open the terminal chosen in Settings (also what Super + T does).
        function terminal(): void { Apps.openTerminal() }
        // Brightness keys: up | down, then all | external (only monitors on a cable).
        function brightness(dir: string, which: string): void { Brightness.step(dir === "up", which !== "external") }
        // Open the page for installing apps and search for something.
        function install(query: string): void { Shell.findApp(query) }
        // Screen sharing, called by share-picker.sh for the portal: ask what to
        // share and write the choice into the file `answer`.
        function sharePick(answer: string, windows: string): void { Shell.sharePick(answer, windows) }
        // Answer the open question from a script: "screen:eDP-1", "window:<id>", "" = no.
        function shareChoose(what: string): void { Shell.shareAnswer(what.length > 0 ? "[SELECTION]/" + what : "") }
        // Snooze the alarm that just rang (its notification's button).
        function snooze(): void { Clocks.snooze() }
        // Ask which app should open a file.
        function openWith(path: string): void { Shell.openWith(path) }
        // Tray icons, for scripts and testing:
        //   tray list            names of the icons
        //   tray menu <n>        open the menu of icon n (0 = first)
        //   tray click <n>       what a left click does
        //   tray entries         the entries of the open menu
        function tray(what: string, index: string): string {
            const items = SystemTray.items.values
            if (what === "list") return items.map((t, i) => i + ": " + (t.title || t.id) + (t.hasMenu ? " [menu]" : "")).join("\n") || "no tray icons"
            const item = items[Number(index) || 0]
            if (!item) return "no such icon"
            if (what === "menu") { Shell.trayItem = null; Shell.openTray(item, null); return "ok" }
            if (what === "click") { item.activate(); return "ok" }
            return "unknown command"
        }
        // bluetooth on | off
        function bluetooth(state: string): void { Bt.setOn(state !== "off") }
        // Shows a pairing question without a device, to look at the dialog:
        //   pairing confirm | show | pin | passkey | accept | service | none
        function pairing(kind: string): void { Bt.ask = kind === "none" ? null : { kind: kind, code: "482913" } }
        function switcher(): void { Shell.switcher() }
        // screenshot screen | region
        function screenshot(mode: string): void { Capture.shoot(mode) }
        function record(): void { Capture.toggleRecording() }
        function colour(): void { Capture.pickColour() }
        // Magnifier: in | out | off
        function zoom(how: string): void {
            if (how === "in") Access.zoomIn()
            else if (how === "out") Access.zoomOut()
            else Access.setZoom(1)
        }
        // Colour filter: grayscale | invert | protan | deutan | tritan | off
        function colourFilter(name: string): void { Config.colourFilter = Access.filters.includes(name) ? name : "" }
        // Show or hide the on-screen keyboard.
        function keyboard(): void { Access.toggleKeyboard() }
        // quiet 1 | 3 | -1 (until tomorrow 7:00) | 0 (until switched off)
        function quiet(hours: string): void { Notifs.quiet(Number(hours) || 0) }
        // screen on | off
        function screen(state: string): void { Compositor.screenPower(state !== "off") }
        // media toggle | next | previous
        function media(action: string): void {
            if (action === "next") Media.next()
            else if (action === "previous") Media.previous()
            else Media.toggle()
        }
        // volume up | down | mute (for keys on a Stream Deck and the like)
        function volume(how: string): void {
            if (how === "mute") Audio.toggleMute()
            else { Audio.setVolume(Audio.volume + (how === "down" ? -0.05 : 0.05)); Audio.chime("audio-volume-change") }
        }
        function mic(): void { Audio.toggleMic() }
        function showDesktop(): void { Compositor.showDesktop() }
        function toggleMinimize(): void { Compositor.toggleMinimize() }
        function minimize(): void { Compositor.minimizeFocused() }
        function restore(): void { Compositor.restoreLast() }
        function restoreFullscreen(): void { Compositor.ensureFullscreen() }
        function compositor(): string { return Compositor.name }
    }
}
