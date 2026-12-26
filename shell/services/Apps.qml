pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.compositor

Singleton {
    id: root

    readonly property var all: DesktopEntries.applications.values
        .filter(e => !e.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))

    // ---- what the launcher leaves out ------------------------------------------------
    // hidden-apps.txt next to the shell, then ~/.config/voidline/hidden-apps.txt:
    // a desktop id a line, "-id" shows one again. `all` keeps every app, so
    // the taskbar still finds the icon of a hidden app's window.
    FileView { id: hiddenShipped; path: Quickshell.shellDir + "/hidden-apps.txt"; watchChanges: true; printErrors: false; onFileChanged: reload() }
    FileView { id: hiddenOwn; path: Config.dir + "/hidden-apps.txt"; watchChanges: true; printErrors: false; onFileChanged: reload() }
    function idOf(line) { return line.replace(/#.*/, "").trim().toLowerCase().replace(/\.desktop$/, "") }
    readonly property var hidden: {
        const out = new Set()
        for (const l of (hiddenShipped.text() || "").split("\n")) { const id = idOf(l); if (id) out.add(id) }
        for (const l of (hiddenOwn.text() || "").split("\n")) {
            const id = idOf(l)
            if (id.startsWith("-")) out.delete(id.slice(1).trim())
            else if (id) out.add(id)
        }
        return out
    }
    function isHidden(entry) { return !!entry && hidden.has(String(entry.id).toLowerCase().replace(/\.desktop$/, "")) }
    readonly property var listed: all.filter(e => !isHidden(e))

    // ---- what you use most comes first ---------------------------------------------
    // How often each app was started from the launcher, and the ones pinned
    // to the front (right click in the launcher). Kept in a small state file.
    readonly property string statePath: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/voidline/apps.json"
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", statePath.replace(/\/[^\/]*$/, "")])
    FileView {
        path: root.statePath
        watchChanges: false
        printErrors: false
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) writeAdapter() }
        JsonAdapter {
            id: store
            property list<string> counts: []      // "firefox=12"
            property list<string> pinned: []
            property list<string> hiddenGames: []  // "steam:123", "app:id"
            property list<string> favGames: []     // the same keys, marked on the game screen
        }
    }
    readonly property var pinned: store.pinned
    readonly property var hiddenGames: store.hiddenGames
    readonly property var favGames: store.favGames
    function toggleFavGame(key) {
        store.favGames = favGames.includes(key) ? store.favGames.filter(k => k !== key) : store.favGames.concat([key])
    }
    function toggleGame(key) {
        store.hiddenGames = hiddenGames.includes(key) ? store.hiddenGames.filter(k => k !== key) : store.hiddenGames.concat([key])
    }
    readonly property var counts: {
        const out = {}
        for (const e of store.counts) { const i = e.lastIndexOf("="); if (i > 0) out[e.slice(0, i)] = Number(e.slice(i + 1)) || 0 }
        return out
    }
    function isPinned(entry) { return !!entry && pinned.includes(entry.id) }
    function togglePin(entry) {
        if (!entry) return
        store.pinned = isPinned(entry) ? store.pinned.filter(p => p !== entry.id) : store.pinned.concat([entry.id])
    }
    function used(entry) {
        if (!entry) return
        const n = (counts[entry.id] || 0) + 1
        // The 200 most used are plenty.
        store.counts = store.counts.filter(e => !e.startsWith(entry.id + "=")).concat([entry.id + "=" + n])
            .sort((a, b) => Number(b.slice(b.lastIndexOf("=") + 1)) - Number(a.slice(a.lastIndexOf("=") + 1))).slice(0, 200)
    }
    // Pinned apps, then by how often they were started, then by name.
    readonly property var ranked: {
        const c = counts, pins = pinned
        const place = e => { const i = pins.indexOf(e.id); return i < 0 ? 9999 : i }
        return listed.slice().sort((a, b) => place(a) - place(b) || (c[b.id] || 0) - (c[a.id] || 0) || a.name.localeCompare(b.name))
    }

    function search(query) {
        const q = query.trim().toLowerCase()
        if (q.length === 0) return ranked
        const c = counts
        const scored = []
        for (const e of listed) {
            const name = e.name.toLowerCase()
            let score = -1
            if (name.startsWith(q)) score = 0
            else if (name.includes(q)) score = 1
            else if ((e.genericName || "").toLowerCase().includes(q)) score = 2
            else if ((e.keywords || []).some(k => k.toLowerCase().includes(q))) score = 3
            if (score >= 0) scored.push({ e: e, s: score })
        }
        return scored.sort((a, b) => a.s - b.s || (c[b.e.id] || 0) - (c[a.e.id] || 0) || a.e.name.localeCompare(b.e.name)).map(x => x.e)
    }

    // Desktop entry for a window's app id (used for taskbar/dock icons).
    function forAppId(appId) {
        if (!appId) return null
        const id = appId.toLowerCase()
        return all.find(e => e.id.toLowerCase() === id)
            ?? all.find(e => (e.startupClass || "").toLowerCase() === id)
            ?? all.find(e => e.id.toLowerCase().endsWith("." + id))
            ?? all.find(e => e.name.toLowerCase() === id)
            ?? null
    }

    function iconNameFor(appId) {
        const entry = forAppId(appId)
        return entry && entry.icon ? entry.icon : (appId || "")
    }

    // Set for every app started from the shell, next to removing the
    // shell's own UI scale. Electron apps run on Wayland directly; on
    // Hyprland, X11 apps are drawn at real pixels on scaled screens
    // (voidline.lua) and Steam is told the scale so it is sharp and the
    // right size.
    readonly property var appEnv: [
        "ELECTRON_OZONE_PLATFORM_HINT=" + (Quickshell.env("ELECTRON_OZONE_PLATFORM_HINT") || "auto")
    ].concat(Compositor.name === "hyprland" ? ["STEAM_FORCE_DESKTOPUI_SCALING=" + WmConfig.appScale] : [])
        // The pointer picked in Settings, also for apps that only read it at start.
        .concat(Appearance.cursorTheme.length > 0 && Appearance.cursorTheme !== "default"
            ? ["XCURSOR_THEME=" + Appearance.cursorTheme, "XCURSOR_SIZE=" + Appearance.cursorSize] : [])

    // Every app Voidline starts gets this in front of its command: without
    // the shell's own scaling and allocator settings, with the app environment.
    readonly property var cleanEnv: ["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", "-u", "PYTHONDONTWRITEBYTECODE", ...appEnv]

    // The terminal to start: the one from Settings > Default apps when it is
    // installed, otherwise the first one found, so apps that need a terminal
    // never open nothing (an older config may still name kitty).
    property string terminal: Config.terminal
    Process {
        id: findTerminal
        running: true
        command: ["sh", "-c", "for t in \"$1\" ghostty kitty foot alacritty wezterm konsole gnome-terminal xterm; do [ -n \"$t\" ] && command -v \"$t\" >/dev/null && { echo \"$t\"; exit 0; }; done", "sh", Config.terminal]
        stdout: StdioCollector { onStreamFinished: if (text.trim().length > 0) root.terminal = text.trim() }
    }
    Connections {
        target: Config
        function onTerminalChanged() { root.terminal = Config.terminal; findTerminal.running = false; Qt.callLater(() => findTerminal.running = true) }
    }

    // The terminal, in the home folder.
    function openTerminal() {
        const t = String(root.terminal || "").trim()
        if (t.length === 0) return
        Quickshell.execDetached({ command: [...root.cleanEnv, t], workingDirectory: Quickshell.env("HOME") })
    }

    function openUrl(url) {
        Quickshell.execDetached([...root.cleanEnv, "xdg-open", url])
    }

    // Started apps must not inherit the shell's own UI scale, and entries
    // marked Terminal=true need a terminal around them.
    function launch(entry) {
        let cmd = entry.command.slice()
        if (cmd.length === 0) { entry.execute(); return }
        if (entry.runInTerminal) cmd = [root.terminal, "-e"].concat(cmd)
        const context = { command: [...root.cleanEnv].concat(cmd) }
        if (entry.workingDirectory) context.workingDirectory = entry.workingDirectory
        Quickshell.execDetached(context)
    }
}
