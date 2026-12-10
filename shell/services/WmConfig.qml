pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.compositor

// Turns the window-manager settings into a config fragment for the compositor
// that is running, and applies it:
//   Hyprland: ~/.config/hypr/voidline-settings.lua  (also evaluated live)
//   Niri:     ~/.config/niri/voidline-settings.kdl  (Niri reloads on change)
// Both files are loaded from the Voidline hook file, after the user's own
// config, so these values win while "managed" is on. Voidline's keyboard
// shortcuts are always written, managed or not.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") || home + "/.config"
    readonly property string wm: Compositor.name
    readonly property string path: wm === "hyprland" ? configDir + "/hypr/voidline-settings.lua"
        : (wm === "niri" ? configDir + "/niri/voidline-settings.kdl" : "")
    readonly property bool managed: Config.desktop.managed

    readonly property var d: Config.desktop
    readonly property string active: String(Theme.primary).substring(0, 7)
    readonly property string inactive: String(Theme.outlineVariant).substring(0, 7)

    // Settings and shortcuts are kept apart: settings can be applied live on
    // Hyprland, changed shortcuts need a config reload.
    // Waits for the pointer from Appearance, so the file is not written once
    // without it and then again with it.
    readonly property string settings: !Config.loaded || !Appearance.read ? "" : (wm === "hyprland" ? hyprland() : (wm === "niri" ? niri() : ""))

    // The mouse pointer picked in Settings: the window manager takes it from
    // here when it starts and on every reload. Written managed or not.
    readonly property string cursorName: Appearance.cursorSet ? String(Appearance.cursorTheme).replace(/[^A-Za-z0-9_.+ -]/g, "") : ""
    readonly property int cursorSize: clamp(Appearance.cursorSize || 24, 8, 256)
    readonly property string hyprCursor: cursorName.length === 0 ? ""
        : `hl.env("XCURSOR_THEME", "${cursorName}")\nhl.env("XCURSOR_SIZE", "${cursorSize}")\n`
          + `hl.env("HYPRCURSOR_THEME", "${cursorName}")\nhl.env("HYPRCURSOR_SIZE", "${cursorSize}")\n`
    readonly property string niriCursor: cursorName.length === 0 ? ""
        : `cursor {\n    xcursor-theme "${cursorName}"\n    xcursor-size ${cursorSize}\n}\n`
    readonly property string binds: !Config.loaded ? "" : (wm === "hyprland" ? Keybinds.hyprland() : (wm === "niri" ? Keybinds.niri() : ""))
    readonly property string text: settings.length > 0 ? settings + binds : ""

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function word(s) { return String(s).replace(/[^A-Za-z0-9_,:+ -]/g, "") }

    // [{ name, mode, scale, transform, hdr }] from the saved entries
    // "name|mode|scale" or "name|mode|scale|transform|colour": transform is
    // 0-3 quarter turns, colour "hdr", "sdr" or "" (left to the window manager).
    readonly property var displays: Config.displays.map(e => e.split("|"))
        .filter(p => (p.length === 3 || p.length === 5) && /^[\w.-]+$/.test(p[0]) && /^\d+x\d+@[\d.]+$/.test(p[1]) && !isNaN(parseFloat(p[2])))
        .map(p => ({ name: p[0], mode: p[1], scale: parseFloat(p[2]),
            transform: Math.max(0, Math.min(3, parseInt(p[3] ?? "0") || 0)), hdr: ["hdr", "sdr"].includes(p[4]) ? p[4] : "" }))

    // Where each screen sits: { name: { x, y } } in desktop pixels,
    // { name: "mirror" } to show the same picture as the main screen, or
    // { name: "off" } for a screen that is switched off.
    readonly property var places: parsePlaces(Config.displayPlaces).places
    // Where a screen that is off or mirrored sat before: { name: { x, y } }.
    readonly property var spots: parsePlaces(Config.displayPlaces).spots
    function parsePlaces(list) {
        const out = {}, before = {}
        for (const e of list) {
            const p = e.split("=")
            if (p.length !== 2 || !/^[\w.-]+$/.test(p[0])) continue
            const xy = p[1].match(/^(-?\d+),(-?\d+)$/)
            const away = p[1].match(/^(off|mirror)(?:@(-?\d+),(-?\d+))?$/)
            if (xy) out[p[0]] = { x: parseInt(xy[1]), y: parseInt(xy[2]) }
            else if (away) {
                out[p[0]] = away[1]
                if (away[2] !== undefined) before[p[0]] = { x: parseInt(away[2]), y: parseInt(away[3]) }
            }
        }
        return { places: out, spots: before }
    }
    // The screen that mirrored ones copy.
    readonly property string primary: {
        const names = Compositor.outputs.map(o => o.name)
        return names.find(n => places[n] !== "mirror" && places[n] !== "off") ?? (names[0] ?? "")
    }

    // Monitor lines on their own: they are applied live even when the rest
    // of the window manager is left to the user's own config.
    readonly property string hyprMonitors: {
        let monitors = ""
        const where = name => places[name] && typeof places[name] === "object" ? `${places[name].x}x${places[name].y}` : "auto"
        const mirror = name => places[name] === "mirror" && primary.length > 0 && primary !== name ? `, mirror = "${primary}"` : ""
        const colour = o => o.hdr === "hdr" ? `, cm = "hdr", bitdepth = 10` : (o.hdr === "sdr" ? `, cm = "srgb"` : "")
        // Never switch every screen off.
        const anyOn = displays.some(o => places[o.name] !== "off")
        for (const o of displays)
            monitors += `hl.monitor({ output = "${o.name}", mode = "${o.mode}", position = "${where(o.name)}", scale = ${o.scale}, transform = ${o.transform}${colour(o)}${mirror(o.name)}, disabled = ${anyOn && places[o.name] === "off"} })\n`
        // A screen with a place but no saved mode keeps the mode it has.
        for (const o of Compositor.outputs)
            if (!displays.some(d => d.name === o.name) && typeof places[o.name] === "object" && /^\d+x\d+@[\d.]+$/.test(o.mode) && !o.disabled)
                monitors += `hl.monitor({ output = "${o.name}", mode = "${o.mode}", position = "${where(o.name)}", scale = ${o.scale} })\n`
        // The colour behind everything while the shell starts, and the
        // screen a drawing tablet's pen works on ("" = all of them).
        monitors += `hl.config({ misc = { background_color = 0xff${String(Theme.surface).substring(1, 7)} }, input = { tablet = { output = "${word(Config.tabletScreen)}" } } })\n`
        // X11 apps are drawn at real pixels (voidline.lua); Steam is told the
        // largest scale so its text has the right size there.
        monitors += `hl.env("STEAM_FORCE_DESKTOPUI_SCALING", "${appScale}")\n`
        return monitors
    }

    // The largest scale of the screens in use, for X11 apps that scale
    // themselves.
    readonly property real appScale: {
        const on = Compositor.outputs.filter(o => places[o.name] !== "off" && places[o.name] !== "mirror")
        const scales = (on.length > 0 ? on : Compositor.outputs).map(o => Number(o.scale) || 1)
        return scales.length > 0 ? Math.max(1, Math.round(Math.max(...scales) * 100) / 100) : 1
    }

    function hyprland() {
        const header = "-- Generated by Voidline Settings. Do not edit: changes are overwritten.\n"
        const monitors = hyprMonitors + hyprCursor
        if (!managed) return header + monitors
        const h = Config.hyprland
        const gaps = clamp(d.gaps, 0, 60), border = clamp(d.border, 0, 10)
        const general = [
            `gaps_in = ${Math.round(gaps / 2)}`, `gaps_out = ${gaps}`, `border_size = ${border}`,
            `layout = "${["dwindle", "master", "scrolling"].includes(h.layout) ? h.layout : "dwindle"}"`
        ]
        if (d.themedBorders)
            general.push(`col = { active_border = "rgba(${active.substring(1)}ff)", inactive_border = "rgba(${inactive.substring(1)}aa)" }`)
        const input = [
            `follow_mouse = ${d.focusFollowsMouse ? 1 : 2}`,
            `sensitivity = ${clamp(d.pointerSpeed, -1, 1).toFixed(2)}`,
            `touchpad = { natural_scroll = ${d.naturalScroll}, tap_to_click = ${d.tapToClick} }`
        ]
        if (word(d.kbLayout).length > 0) input.unshift(`kb_layout = "${word(d.kbLayout)}"`)
        return header + monitors + "hl.config({\n"
            + `    general = { ${general.join(", ")} },\n`
            + `    decoration = { rounding = ${clamp(d.rounding, 0, 40)}, inactive_opacity = ${h.dimInactive ? "0.88" : "1.0"}, `
            + `blur = { enabled = ${h.blur && !Config.gameMode} }, shadow = { enabled = ${h.shadows && !Config.gameMode} }, `
            + `screen_shader = "${Access.filterPath}" },\n`
            + `    animations = { enabled = ${d.animations && !Config.gameMode} },\n`
            + `    input = { ${input.join(", ")} },\n`
            // A screen that was switched off wakes on any key or pointer move.
            + `    misc = { vrr = ${h.vrr ? 1 : 0}, key_press_enables_dpms = true, mouse_move_enables_dpms = true, allow_session_lock_restore = true },\n`
            + "})\n"
            // Bar, frame and dock slide by themselves when the style changes;
            // Hyprland's own animation would also fly the bar across the
            // screen when it moves from the top edge to the bottom.
            + 'hl.layer_rule({ name = "voidline-bars", match = { namespace = "^voidline-(bar|frame|dock)$" }, no_anim = true })\n'
    }

    // Niri cannot switch a flag off from an included file, so flags are only
    // written when they are on.
    function niri() {
        const header = "// Generated by Voidline Settings. Do not edit: changes are overwritten.\n"
        let outputs = niriCursor
        const at =name => places[name] && typeof places[name] === "object" ? `    position x=${places[name].x} y=${places[name].y}\n` : ""
        for (const o of displays)
            outputs += `output "${o.name}" {\n    mode "${o.mode}"\n    scale ${o.scale}\n    transform "${["normal", "90", "180", "270"][o.transform]}"\n${at(o.name)}}\n`
        for (const name of Object.keys(places))
            if (!displays.some(o => o.name === name) && at(name))
                outputs += `output "${name}" {\n${at(name)}}\n`
        const tablet = word(Config.tabletScreen).length > 0 ? `    tablet {\n        map-to-output "${word(Config.tabletScreen)}"\n    }\n` : ""
        if (!managed) return header + outputs + (tablet.length > 0 ? "input {\n" + tablet + "}\n" : "")
        const n = Config.niri
        const border = clamp(d.border, 0, 10)
        const center = ["never", "always", "on-overflow"].includes(n.centerColumn) ? n.centerColumn : "never"
        let ring = "        off\n"
        if (border > 0) {
            ring = `        width ${border}\n`
            if (d.themedBorders) ring += `        active-color "${active}"\n        inactive-color "${inactive}"\n`
        }
        let out = header + outputs
            + "layout {\n"
            + `    gaps ${clamp(d.gaps, 0, 60)}\n`
            + `    center-focused-column "${center}"\n`
            + `    default-column-width { proportion ${clamp(n.columnWidth, 0.2, 1).toFixed(2)}; }\n`
            + "    focus-ring {\n" + ring + "    }\n"
            + "}\n"
            + `prefer-no-csd ${n.hideTitleBars}\n`
            + "window-rule {\n"
            + `    geometry-corner-radius ${clamp(d.rounding, 0, 40)}\n`
            + "    clip-to-geometry true\n"
            + "}\n"
        if (!d.animations || Config.gameMode) out += "animations {\n    off\n}\n"
        let input = ""
        if (word(d.kbLayout).length > 0)
            input += `    keyboard {\n        xkb {\n            layout "${word(d.kbLayout)}"\n        }\n    }\n`
        const speed = clamp(d.pointerSpeed, -1, 1).toFixed(2)
        input += `    mouse {\n        accel-speed ${speed}\n    }\n`
        input += `    touchpad {\n        accel-speed ${speed}\n${d.tapToClick ? "        tap\n" : ""}${d.naturalScroll ? "        natural-scroll\n" : ""}    }\n`
        if (d.focusFollowsMouse) input += "    focus-follows-mouse\n"
        input += tablet
        return out + "input {\n" + input + "}\n"
    }

    // ---- one setup per set of screens ----------------------------------------------
    // Desk with two monitors, laptop alone, projector: each set of screens
    // keeps its own arrangement, modes and scales. The set is told by what
    // the screens are (maker, model, serial number), not by the sockets.
    readonly property string screenSet: Compositor.outputs
        .map(o => (o.identity && o.identity.length > 0 ? o.identity : (o.description || o.name))).sort().join(" + ")
    // The set the settings in Config belong to right now.
    property string profileSet: ""
    // Which socket each screen of the set was on: { identity: name }, so a
    // screen plugged into another socket still gets its place back.
    function idOf(o) { return o.identity && o.identity.length > 0 ? o.identity : (o.description || o.name) }
    readonly property var socketsNow: {
        const out = {}
        for (const o of Compositor.outputs) out[idOf(o)] = o.name
        return out
    }
    readonly property string profileNow: JSON.stringify({ key: profileSet, places: Config.displayPlaces, displays: Config.displays, sockets: socketsNow })

    Timer { id: lookAgain; interval: 2500; running: true; onTriggered: Compositor.refreshOutputs() }
    // A screen plugged in or pulled out is also seen here, in case the window
    // manager's own message about it was missed.
    readonly property int screenCount: Quickshell.screens.length
    onScreenCountChanged: lookAgain.restart()
    onScreenSetChanged: if (screenSet.length > 0 && Config.loaded) settle.restart()
    // The screens may be known before the saved settings are read.
    readonly property bool configLoaded: Config.loaded
    onConfigLoadedChanged: if (configLoaded && screenSet.length > 0) settle.restart()
    Timer {
        id: settle
        interval: 700
        onTriggered: {
            const key = root.screenSet
            if (key.length === 0 || key === root.profileSet) return
            capture.restart()
            let found = null
            for (const e of Config.displayProfiles) {
                try { const p = JSON.parse(e); if (p.key === key) { found = p; break } } catch (err) {}
            }
            root.profileSet = key
            if (found) {
                // Back at a known set of screens: bring its setup back, with
                // each screen's entries moved to the socket it is on now.
                const rename = {}
                for (const id of Object.keys(found.sockets || {}))
                    if (root.socketsNow[id] && root.socketsNow[id] !== found.sockets[id]) rename[found.sockets[id]] = root.socketsNow[id]
                const move = (e, sep) => { const i = e.indexOf(sep); const n = e.slice(0, i); return (rename[n] ?? n) + e.slice(i) }
                const places = (found.places || []).map(e => move(e, "="))
                const displays = (found.displays || []).map(e => move(e, "|"))
                if (JSON.stringify(places) !== JSON.stringify(Config.displayPlaces)) Config.displayPlaces = places
                if (JSON.stringify(displays) !== JSON.stringify(Config.displays)) Config.displays = displays
            } else {
                // A new set: start from what is there, minus screens that are gone.
                const here = Compositor.outputs.map(o => o.name)
                Config.displayPlaces = Config.displayPlaces.filter(e => here.includes(e.split("=")[0]))
                root.remember()
            }
        }
    }
    // Once a set of screens has settled, what the window manager shows is
    // checked against what is saved:
    //   - screens it placed by itself ("auto") get the place they have now
    //     written down, so the arrangement no longer depends on the order
    //     screens are found in;
    //   - saved places it does not show (they were set while the shell was
    //     still starting, or a screen came back with the old rules) are
    //     applied again.
    Timer {
        id: capture
        interval: 2500
        property int tries: 0
        property bool looked: false
        onTriggered: {
            if (!root.placesReady || root.screenSet !== root.profileSet) { if (++tries < 6) restart(); return }
            // A fresh look first: the places just applied must be the ones read.
            if (!looked) { looked = true; Compositor.refreshOutputs(); restart(); return }
            looked = false
            tries = 0
            const on = Compositor.outputs.filter(o => !o.disabled && !o.mirror && o.w > 1)
            if (on.length < 2) return
            if (on.every(o => typeof root.places[o.name] === "object")) {
                const off = on.some(o => root.places[o.name].x !== o.x || root.places[o.name].y !== o.y)
                if (off && root.wm === "hyprland") placeNow.restart()
                return
            }
            const away = Config.displayPlaces.filter(e => /=(off|mirror)/.test(e) && !on.some(o => e.startsWith(o.name + "=")))
            Config.displayPlaces = on.map(o => o.name + "=" + o.x + "," + o.y).concat(away)
        }
    }
    function remember() {
        if (profileSet.length === 0 || profileSet !== screenSet) return
        const rest = Config.displayProfiles.filter(e => { try { return JSON.parse(e).key !== profileSet } catch (err) { return false } })
        if (rest.length === Config.displayProfiles.length - 1 && Config.displayProfiles.includes(profileNow)) return
        // The newest twenty are plenty.
        Config.displayProfiles = rest.slice(-19).concat([profileNow])
    }
    onProfileNowChanged: keep.restart()
    Timer { id: keep; interval: 1200; onTriggered: root.remember() }

    // Screen arrangement takes effect at once on Hyprland (Niri reloads the file).
    property bool placesReady: false
    Timer { interval: 3000; running: true; onTriggered: { root.placesReady = true; capture.restart() } }
    onHyprMonitorsChanged: if (placesReady && wm === "hyprland" && hyprMonitors.length > 0) placeNow.restart()
    Timer {
        id: placeNow
        interval: 200
        onTriggered: Quickshell.execDetached(["hyprctl", "eval", root.hyprMonitors.split("\n").join(" ")])
    }

    // What is in the file: read once at start, so an unchanged config costs
    // nothing and does not reload the compositor.
    property string written: ""
    property bool primed: false
    onTextChanged: if (text.length > 0) debounce.restart()
    onManagedChanged: if (!managed && wm === "hyprland" && Config.loaded) handBack.restart()

    Timer {
        id: debounce
        interval: 250
        onTriggered: {
            if (root.path.length === 0) return
            if (!root.primed) { root.primed = true; root.written = file.text() }
            if (root.text === root.written) return
            const bindsChanged = !root.written.endsWith(root.binds) || (root.binds.length === 0 && root.written.includes("hl.bind("))
            root.written = root.text
            file.setText(root.text)
            if (root.wm !== "hyprland") return
            // Shortcuts cannot be replaced one by one, so reload the config;
            // plain settings are applied right away without a reload.
            if (bindsChanged) reload.restart()
            else if (root.managed) {
                const lua = root.settings.split("
").filter(l => !l.startsWith("--")).join(" ")
                Quickshell.execDetached(["hyprctl", "eval", lua])
            }
        }
    }
    Timer { id: reload; interval: 150; onTriggered: { Quickshell.execDetached(["hyprctl", "reload"]); cursorAgain.restart() } }

    // Managing switched off on Hyprland: reload so the user's own values return.
    Timer { id: handBack; interval: 600; onTriggered: { Quickshell.execDetached(["hyprctl", "reload"]); cursorAgain.restart() } }
    // A reload puts Hyprland's own pointer back for a moment; the picked one returns.
    Timer { id: cursorAgain; interval: 900; onTriggered: Appearance.keepCursor() }

    FileView {
        id: file
        path: root.path
        blockLoading: true
        printErrors: false
    }
}
