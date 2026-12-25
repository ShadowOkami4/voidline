pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Voidline's keyboard shortcuts. A shortcut is stored as "SUPER+SHIFT+N":
// modifiers in the order SUPER, CTRL, ALT, SHIFT, then one key by its XKB
// name. WmConfig turns them into binds for the running compositor.
Singleton {
    id: root

    // `ipc` is passed to the shell by explicit config path; `hypr` and `niri`
    // are used instead where the compositor does the work itself.
    readonly property var actions: [
        { id: "launcher", icon: "apps", label: Lang.t("Open the launcher"), combo: "SUPER+space", ipc: ["toggle", "launcher"] },
        // Tapping Super on its own, as on Windows and GNOME. Fires when Super
        // is let go with nothing pressed in between (Hyprland only).
        { id: "launcherTap", icon: "apps", label: Lang.t("Open the launcher by tapping Super"), combo: "SUPER+Super_L", ipc: ["toggle", "launcher"], release: true, hyprOnly: true },
        { id: "terminal", icon: "terminal", label: Lang.t("Open the terminal"), combo: "SUPER+T", ipc: ["terminal"] },
        // The file manager chosen in Default apps (xdg-open on a folder). It
        // takes the key over from hyprland.lua, whose example config binds
        // Super+E to one fixed program.
        { id: "files", icon: "folder", label: Lang.t("Open the file manager"), combo: "SUPER+E", ipc: [], takeOver: true,
          hypr: 'hl.dsp.exec_cmd(' + JSON.stringify('xdg-open "$HOME"') + ')', niri: 'spawn-sh ' + JSON.stringify('xdg-open "$HOME"') },
        { id: "quick", icon: "tune", label: Lang.t("Open quick settings"), combo: "SUPER+A", ipc: ["toggle", "quick"] },
        { id: "walls", icon: "wallpaper", label: Lang.t("Choose a wallpaper"), combo: "SUPER+W", ipc: ["toggle", "walls"] },
        { id: "games", icon: "sports_esports", label: Lang.t("Open the games"), combo: "SUPER+G", ipc: ["toggle", "games"] },
        { id: "settings", icon: "settings", label: Lang.t("Open Settings"), combo: "SUPER+I", ipc: ["settings"] },
        { id: "restoreFullscreen", icon: "fullscreen", label: Lang.t("Restore fullscreen on the focused window"), combo: "SUPER+SHIFT+F11", ipc: ["restoreFullscreen"] },
        { id: "switcher", icon: "tab", label: Lang.t("Switch between windows"), combo: "SUPER+Tab", ipc: ["switcher"] },
        { id: "clipboard", icon: "content_paste", label: Lang.t("Open the clipboard history"), combo: "SUPER+SHIFT+V", ipc: ["toggle", "clipboard"] },
        { id: "shot", icon: "screenshot_monitor", label: Lang.t("Take a screenshot"), combo: "Print", ipc: ["screenshot", "screen"] },
        { id: "shotRegion", icon: "screenshot_region", label: Lang.t("Screenshot part of the screen"), combo: "SHIFT+Print", ipc: ["screenshot", "region"] },
        // The same for keyboards without a Print key.
        { id: "shotRegionKeys", icon: "screenshot_region", label: Lang.t("Screenshot part of the screen (without Print key)"), combo: "SUPER+SHIFT+A", ipc: ["screenshot", "region"] },
        { id: "record", icon: "radio_button_checked", label: Lang.t("Start or stop a screen recording"), combo: "SUPER+ALT+R", ipc: ["record"] },
        { id: "emoji", icon: "mood", label: Lang.t("Open the emoji picker"), combo: "SUPER+period", ipc: ["toggle", "emoji"] },
        { id: "colour", icon: "colorize", label: Lang.t("Pick a colour from the screen"), combo: "SUPER+SHIFT+C", ipc: ["colour"] },
        { id: "layout", icon: "language", label: Lang.t("Switch keyboard layout"), combo: "SUPER+ALT+space", ipc: [],
          hypr: 'hl.dsp.exec_cmd("hyprctl switchxkblayout all next")', niri: 'switch-layout "next"' },
        { id: "zoomIn", icon: "zoom_in", label: Lang.t("Magnify (zoom in)"), combo: "SUPER+ALT+plus", ipc: ["zoom", "in"] },
        { id: "zoomOut", icon: "zoom_out", label: Lang.t("Zoom out"), combo: "SUPER+ALT+minus", ipc: ["zoom", "out"] },
        { id: "osk", icon: "keyboard", label: Lang.t("Show or hide the on-screen keyboard"), combo: "SUPER+ALT+K", ipc: ["keyboard"] },
        { id: "reader", icon: "record_voice_over", label: Lang.t("Turn the screen reader on or off"), combo: "SUPER+ALT+O", ipc: [],
          hypr: 'hl.dsp.exec_cmd(' + JSON.stringify(qsCommand + " ipc call access reader") + ')',
          niri: 'spawn "qs" "-p" ' + JSON.stringify(Quickshell.shellDir) + ' "ipc" "call" "access" "reader"' },
        { id: "snap", icon: "view_quilt", label: Lang.t("Arrange the window (snap layouts)"), combo: "SUPER+Z", ipc: ["toggle", "snap"] },
        { id: "keys", icon: "keyboard_command_key", label: Lang.t("Show all shortcuts"), combo: "SUPER+H", ipc: ["toggle", "keys"] },
        { id: "lock", icon: "lock", label: Lang.t("Lock the screen"), combo: "SUPER+L", ipc: ["lock"] },
        { id: "showDesktop", icon: "desktop_windows", label: Lang.t("Show desktop and return"), combo: "", ipc: ["showDesktop"] },
        { id: "toggleMinimize", icon: "minimize", label: Lang.t("Minimise or restore the same window"), combo: "", ipc: ["toggleMinimize"] },
        { id: "minimize", icon: "minimize", label: Lang.t("Minimise the window"), combo: "SUPER+N", ipc: ["minimize"] },
        { id: "restore", icon: "open_in_full", label: Lang.t("Bring back the last minimised window"), combo: "SUPER+SHIFT+N", ipc: ["restore"] },
        { id: "peek", icon: "stacks", label: Lang.t("Show minimised windows"), combo: "SUPER+CTRL+N", ipc: [],
          hypr: 'hl.dsp.workspace.toggle_special("minimized")', niri: 'focus-workspace "minimized"' },
        { id: "style", icon: "dashboard_customize", label: Lang.t("Switch to the next style"), combo: "SUPER+ALT+S", ipc: ["style", "next"] }
    ]

    readonly property var mods: ["SUPER", "CTRL", "ALT", "SHIFT"]
    function valid(combo) { return /^((SUPER|CTRL|ALT|SHIFT)\+)*[A-Za-z0-9_]+$/.test(combo) }

    readonly property var saved: {
        const out = {}
        for (const e of Config.keybinds) {
            const i = e.indexOf("=")
            if (i > 0) out[e.slice(0, i)] = e.slice(i + 1)
        }
        return out
    }
    // "" when the action has no shortcut.
    function combo(id) {
        const action = actions.find(a => a.id === id)
        if (!action) return ""
        const v = saved[id]
        if (v === undefined) return action.combo
        return valid(v) ? v : ""
    }
    function isDefault(id) { return saved[id] === undefined }
    readonly property bool allDefault: Config.keybinds.length === 0

    function chord(value) {
        const parts = value.toUpperCase().split("+")
        const key = parts.pop()
        return parts.sort().concat([key]).join("+")
    }
    function assign(id, value) {
        let list = Config.keybinds.filter(e => !e.startsWith(id + "="))
        // One shortcut, one action: take it away from whoever had it.
        if (value.length > 0)
            for (const a of actions)
                if (a.id !== id && chord(combo(a.id)) === chord(value))
                    list = list.filter(e => !e.startsWith(a.id + "=")).concat([a.id + "="])
        const action = actions.find(a => a.id === id)
        if (action && value !== action.combo) list = list.concat([id + "=" + value])
        Config.keybinds = list
    }
    function reset(id) { const action = actions.find(a => a.id === id); if (action) assign(id, action.combo) }
    function resetAll() { Config.keybinds = [] }

    // ---- display ---------------------------------------------------------------------
    readonly property var keyNames: ({ space: Lang.t("Space"), Return: Lang.t("Enter"), Super_L: Lang.t("tap alone"), Prior: Lang.t("Page Up"), Next: Lang.t("Page Down"), comma: ",", period: ".",
        minus: "-", plus: "+", equal: "=", slash: "/", backslash: "\\", semicolon: ";", apostrophe: "'", bracketleft: "[", bracketright: "]", grave: "`" })
    readonly property var modNames: ({ SUPER: "Super", CTRL: Lang.t("Ctrl"), ALT: "Alt", SHIFT: Lang.t("Shift") })
    // ["Super", "Shift", "N"]
    function parts(value) {
        if (!value) return []
        return value.split("+").map(p => modNames[p] ?? keyNames[p] ?? p)
    }

    // ---- compositor output -----------------------------------------------------------
    // ---- touchpad gestures (Hyprland) -----------------------------------------------
    // What a swipe up or down can do. `action` is one of Hyprland's own
    // gesture actions, `ipc` a call into the shell.
    readonly property var gestureActions: [
        { value: "", label: Lang.t("Nothing") },
        { value: "switcher", label: Lang.t("Window switcher"), ipc: "switcher" },
        { value: "launcher", label: Lang.t("Launcher"), ipc: "toggle launcher" },
        { value: "quick", label: Lang.t("Quick settings"), ipc: "toggle quick" },
        { value: "minimize", label: Lang.t("Minimise"), ipc: "minimize" },
        { value: "fullscreen", label: Lang.t("Full screen"), action: "fullscreen" },
        { value: "close", label: Lang.t("Close window"), action: "close" }
    ]
    // Gestures the user's own hyprland.lua already defines. Hyprland reports
    // an error when the same swipe is defined twice, so those are left alone
    // and Settings says so.
    FileView {
        id: ownConfig
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/hypr/hyprland.lua"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    readonly property var ownGestures: {
        const text = (ownConfig.text() || "").replace(/--[^\n]*/g, "")
        const found = []
        const each = /hl\.gesture\s*\(\s*\{([^}]*)\}/g
        let m
        while ((m = each.exec(text)) !== null) {
            const f = m[1].match(/fingers\s*=\s*(\d+)/), d = m[1].match(/direction\s*=\s*"(\w+)"/)
            if (f && d) found.push({ fingers: Number(f[1]), direction: d[1] })
        }
        return found
    }
    // dir: "horizontal", "up" or "down", for the finger count in use.
    function gestureTaken(dir) {
        const n = Config.hyprland.gestureFingers === 4 ? 4 : 3
        const same = dir === "horizontal" ? ["horizontal", "left", "right", "swipe"] : [dir, "vertical", "swipe"]
        return ownGestures.some(g => g.fingers === n && same.includes(g.direction))
    }

    // Quote the IPC path once for the shell, then for Lua or KDL.
    readonly property string qsCommand: "qs -p '" + Quickshell.shellDir.replace(/'/g, "'\\''") + "'"
    function luaCall(args) { return JSON.stringify(qsCommand + " ipc call shell " + args) }
    function gestures() {
        const h = Config.hyprland
        const n = h.gestureFingers === 4 ? 4 : 3
        let out = ""
        if (h.gestureWorkspaces && !gestureTaken("horizontal"))
            out += `hl.gesture({ fingers = ${n}, direction = "horizontal", action = "workspace" })\n`
        for (const [dir, pick] of [["up", h.gestureUp], ["down", h.gestureDown]]) {
            const a = gestureActions.find(x => x.value === pick)
            if (!a || a.value === "" || gestureTaken(dir)) continue
            const what = a.action ? `"${a.action}"` : `function() hl.exec_cmd(${luaCall(a.ipc)}) end`
            out += `hl.gesture({ fingers = ${n}, direction = "${dir}", action = ${what} })\n`
        }
        // Swipe through the workspaces by number, empty ones included, the way
        // the dots in the bar show them. Hyprland's default skips empty ones,
        // which makes a swipe do nothing as soon as the neighbour is empty.
        out += `hl.config({ gestures = { workspace_swipe_use_r = true, workspace_swipe_touch = ${Config.tabletMode} } })\n`
        return out
    }

    // Brightness keys: Voidline also moves monitors on a cable. When your
    // own hyprland.lua already binds the keys, they keep doing that for the
    // built-in screen and Voidline only adds the monitors.
    readonly property bool ownBrightnessKeys: /XF86MonBrightness(Up|Down)/.test((ownConfig.text() || "").replace(/--[^\n]*/g, ""))
    function brightnessKeys() {
        const which = ownBrightnessKeys ? "external" : "all"
        let out = ""
        for (const [key, dir] of [["XF86MonBrightnessUp", "up"], ["XF86MonBrightnessDown", "down"]])
            out += `hl.bind("${key}", hl.dsp.exec_cmd(${luaCall("brightness " + dir + " " + which)}), { locked = true, repeating = true })\n`
        return out
    }

    // Media keys: the shell plays, pauses and skips the same player its media
    // widget shows (MPRIS, no playerctl needed). Binds of these keys made
    // earlier (Hyprland's example config sends them to playerctl, which is
    // often missing) are dropped first, so a key never acts twice.
    function mediaKeys() {
        let out = ""
        for (const [key, what] of [["XF86AudioPlay", "toggle"], ["XF86AudioPause", "toggle"], ["XF86AudioNext", "next"], ["XF86AudioPrev", "previous"]])
            out += `hl.unbind("${key}")\nhl.bind("${key}", hl.dsp.exec_cmd(${luaCall("media " + what)}), { locked = true })\n`
        return out
    }

    function hyprland() {
        const used = new Set()
        let out = gestures() + brightnessKeys() + mediaKeys()
        for (const a of actions) {
            const c = combo(a.id)
            if (c.length === 0) continue
            if (used.has(chord(c))) continue
            used.add(chord(c))
            const what = a.hypr ?? `hl.dsp.exec_cmd(${luaCall(a.ipc.join(" "))})`
            if (a.takeOver) out += `hl.unbind("${c.split("+").join(" + ")}")\n`
            out += `hl.bind("${c.split("+").join(" + ")}", ${what}${a.release ? ", { release = true }" : ""})\n`
        }
        return out
    }
    function niri() {
        const used = new Set()
        let out = ""
        for (const a of actions) {
            const c = combo(a.id)
            if (c.length === 0 || a.hyprOnly) continue
            if (used.has(chord(c))) continue
            used.add(chord(c))
            const p = c.split("+")
            const key = p.pop()
            const keys = p.map(m => ({ SUPER: "Mod", CTRL: "Ctrl", ALT: "Alt", SHIFT: "Shift" })[m]).concat([key]).join("+")
            const what = a.niri ?? "spawn " + ["qs", "-p", Quickshell.shellDir, "ipc", "call", "shell"].concat(a.ipc).map(w => JSON.stringify(w)).join(" ")
            out += `    ${keys} hotkey-overlay-title=${JSON.stringify("Voidline: " + a.label)} { ${what}; }\n`
        }
        return out.length > 0 ? "binds {\n" + out + "}\n" : ""
    }
}
