import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import QtQuick
import qs.core
import "Tasks.js" as Tasks

// Hyprland (Lua config era, 0.55+): dispatchers are Lua expressions.
// Minimised windows live on the special workspace "special:minimized".
QtObject {
    id: root

    readonly property string stashName: "special:" + Compositor.stash

    readonly property var windows: Hyprland.toplevels.values.map(t => ({
        id: t.address,
        mapped: mapping === null ? t.lastIpcObject?.mapped : mapping[Tasks.address(t.address)],
        appId: (t.wayland && t.wayland.appId) || (t.lastIpcObject && t.lastIpcObject.class) || "",
        title: t.title || "",
        // Hyprland keeps the last window "activated" on an empty workspace.
        focused: (t.wayland ? t.wayland.activated : t.activated) && (!Hyprland.focusedWorkspace || !t.workspace || t.workspace.id < 0 || t.workspace.id === Hyprland.focusedWorkspace.id),
        minimized: !!t.workspace && t.workspace.name === root.stashName,
        workspace: t.workspace ? t.workspace.id : 0,
        fullscreen: t.wayland ? t.wayland.fullscreen : t.lastIpcObject?.fullscreen === 2,
        floating: t.lastIpcObject?.floating === true,
        handle: t.wayland ?? null
    }))

    // The workspace on screen `output` holds a window that is not floating
    // (tiled, maximised or fullscreen): the desktop there is hidden.
    function covered(output) {
        const m = Hyprland.monitors.values.find(m => m.name === output)
        const ws = m && m.activeWorkspace ? m.activeWorkspace.id : null
        return ws !== null && windows.some(w => w.workspace === ws && !w.minimized && !w.floating)
    }

    readonly property var workspaces: {
        const existing = Hyprland.workspaces.values.filter(w => w.id > 0)
        const count = Math.max(Config.workspaceCount, existing.reduce((m, w) => Math.max(m, w.id), 0))
        const focused = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
        const used = {}
        for (const w of windows) used[w.workspace] = true
        const list = []
        for (let i = 1; i <= count; ++i)
            list.push({ id: i, name: String(i), index: i, active: i === focused, occupied: !!used[i] })
        return list
    }

    readonly property string focusedOutput: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""

    function sel(id) { return "address:0x" + String(id).replace(/^0x/, "") }
    function dsp(lua) { Hyprland.dispatch(lua) }

    function unusedWorkspace() {
        // An existing workspace may be empty but visible on another output.
        const existing = new Set(Hyprland.workspaces.values.map(w => w.id))
        return workspaces.find(w => !w.active && !w.occupied && !existing.has(w.id))
            ?? { id: workspaces.length + 1 }
    }
    function focusWorkspace(ws) { dsp(`hl.dsp.focus({ workspace = ${ws.id} })`) }
    function focusWindow(id) { dsp(`hl.dsp.focus({ window = "${sel(id)}" })`) }
    function closeWindow(id) { dsp(`hl.dsp.window.close({ window = "${sel(id)}" })`) }
    function minimize(id) {
        dsp(`hl.dsp.window.move({ window = "${sel(id)}", workspace = "${stashName}", follow = false })`)
    }
    function restore(id) {
        const ws = Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : 1
        dsp(`hl.dsp.window.move({ window = "${sel(id)}", workspace = "${ws}", follow = false })`)
        focusWindow(id)
    }
    function moveToWorkspace(id, ws) { dsp(`hl.dsp.window.move({ window = "${sel(id)}", workspace = ${Number(ws.id)}, follow = false })`) }
    function quit() { dsp("hl.dsp.exit()") }
    // To the workspace in view on that screen.
    function moveToScreen(id, output) {
        const m = Hyprland.monitors.values.find(m => m.name === output)
        if (m && m.activeWorkspace) dsp(`hl.dsp.window.move({ window = "${sel(id)}", workspace = ${Number(m.activeWorkspace.id)}, follow = false })`)
    }

    // ---- placing windows -------------------------------------------------------------
    function ensureFullscreen(id) { dsp(`hl.dsp.window.fullscreen({ window = "${sel(id)}", mode = "fullscreen", action = "set" })`) }
    function toggleMaximize(id) { dsp(`hl.dsp.window.fullscreen({ window = "${sel(id)}", mode = "maximized", action = "toggle" })`) }
    function tile(id) {
        dsp(`hl.dsp.window.fullscreen({ window = "${sel(id)}", mode = "maximized", action = "unset" })`)
        dsp(`hl.dsp.window.float({ window = "${sel(id)}", action = "disable" })`)
    }
    // zone: { x, y, w, h } as shares of the screen's free area (without bar
    // and dock). The window floats there, with the usual gaps around it.
    property var snapJob: null
    function snap(id, zone) { snapJob = { id: id, zone: zone }; snapArea.running = true }
    property Process snapArea: Process {
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                const job = root.snapJob
                root.snapJob = null
                let list = []
                try { list = JSON.parse(text) } catch (e) { return }
                const m = list.find(x => x.focused) ?? list[0]
                if (!job || !m) return
                const turned = m.transform % 2 === 1
                const r = m.reserved, gap = Math.max(0, Config.desktop.gaps), z = job.zone
                const ax = m.x + r[0] + gap, ay = m.y + r[1] + gap
                const aw = (turned ? m.height : m.width) / m.scale - r[0] - r[2] - 2 * gap
                const ah = (turned ? m.width : m.height) / m.scale - r[1] - r[3] - 2 * gap
                // Half a gap on every edge that meets another zone.
                const x0 = ax + z.x * aw + (z.x > 0.001 ? gap / 2 : 0), x1 = ax + (z.x + z.w) * aw - (z.x + z.w < 0.999 ? gap / 2 : 0)
                const y0 = ay + z.y * ah + (z.y > 0.001 ? gap / 2 : 0), y1 = ay + (z.y + z.h) * ah - (z.y + z.h < 0.999 ? gap / 2 : 0)
                const w = `window = "${root.sel(job.id)}"`
                root.dsp(`hl.dsp.window.fullscreen({ ${w}, mode = "maximized", action = "unset" })`)
                root.dsp(`hl.dsp.window.float({ ${w}, action = "enable" })`)
                root.dsp(`hl.dsp.window.resize({ ${w}, x = ${Math.round(x1 - x0)}, y = ${Math.round(y1 - y0)} })`)
                root.dsp(`hl.dsp.window.move({ ${w}, x = ${Math.round(x0)}, y = ${Math.round(y0)} })`)
            }
        }
    }
    function screenPower(on) { dsp(`hl.dsp.dpms({ action = "${on ? "on" : "off"}" })`) }

    property var outputs: []
    function refreshOutputs() { monitors.running = true }
    // transform: 0 normal, 1 / 2 / 3 turned by 90 / 180 / 270 degrees.
    // hdr: true / false, or undefined to leave the colours alone.
    // The screen keeps its place on the desktop.
    function applyOutput(name, mode, scale, transform, hdr) {
        const o = outputs.find(x => x.name === name)
        const at = o ? `${o.x}x${o.y}` : "auto"
        const turn = transform >= 0 && transform <= 3 ? `, transform = ${transform}` : ""
        const colour = hdr === true ? `, cm = "hdr", bitdepth = 10` : (hdr === false ? `, cm = "srgb"` : "")
        Quickshell.execDetached(["hyprctl", "eval",
            `hl.monitor({ output = "${name}", mode = "${mode}", position = "${at}", scale = ${scale}${turn}${colour} })`])
        refreshLater.restart()
    }

    property bool sharing: false
    // The toplevel can outlive an XWayland unmap. Use explicit mapped flags
    // from the full snapshot, never infer visibility from title or size.
    property var mapping: null
    readonly property string addresses: Array.from(Hyprland.toplevels?.values ?? []).map(t => String(t?.address ?? "")).sort().join(",")
    onAddressesChanged: if (syncTasks) syncTasks.start()
    property int generation: 0
    property int requested: 0
    property Timer retryTasks: Timer { interval: 1500; onTriggered: root.syncTasks.start() }
    property Process taskSnapshot: Process {
        command: ["hyprctl", "-j", "clients"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const clients = JSON.parse(text)
                    const flags = Tasks.snapshot(clients)
                    // `clients -a` also walks unmapped XWayland helper surfaces.
                    // Hyprland 0.57.2 can abort while formatting those records.
                    // The regular client list is authoritative for mapped task surfaces.
                    for (const t of (Hyprland.toplevels?.values ?? [])) {
                        const id = Tasks.address(t.address)
                        if (flags[id] === undefined) flags[id] = false
                    }
                    if (root.requested !== root.generation) return
                    root.mapping = flags
                    root.retryTasks.stop()
                } catch (e) {
                    // Preserve the last verified snapshot across IPC failures.
                    root.retryTasks.restart()
                }
            }
        }
    }
    // Reconcile XWayland helpers after a burst of map/unmap events.
    property Timer syncTasks: Timer {
        interval: 150
        running: true
        onTriggered: {
            if (root.taskSnapshot.running) { restart(); return }
            root.requested = root.generation
            Hyprland.refreshToplevels()
            root.taskSnapshot.running = true
        }
    }
    property Timer refreshLater: Timer { interval: 900; onTriggered: root.refreshOutputs() }
    // A screen was plugged in or pulled out.
    property Connections plug: Connections {
        target: Hyprland
        function onRawEvent(event) {
            // Floating or not is only in the toplevels' IPC data.
            if (event.name === "fullscreen" || event.name === "changefloatingmode" || event.name === "openwindow")
                Hyprland.refreshToplevels()
            if (event.name === "openwindow" || event.name === "closewindow") {
                root.generation++
                const id = Tasks.address(String(event.data).split(",")[0])
                if (root.mapping !== null && /^[a-f0-9]+$/.test(id)) {
                    const flags = Object.assign({}, root.mapping)
                    if (event.name === "closewindow") delete flags[id]
                    else flags[id] = true
                    root.mapping = flags
                }
                root.syncTasks.start()
            }
            if (event.name.startsWith("monitoradded") || event.name.startsWith("monitorremoved")) { root.refreshLater.restart(); root.lookLater.restart() }
            else if (/^(moveworkspace|createworkspace|destroyworkspace|configreloaded)/.test(event.name)) root.lookLater.restart()
            // "screencast>>1,0": an app started (1) or stopped (0) capturing.
            // Some capture one frame at a time (luminous, for remote control), which
            // is a start and a stop for every frame: it only counts as stopped
            // once no frame came for a moment, so the sign in the bar stays still.
            else if (event.name === "screencast") {
                if (String(event.data).split(",")[0] === "1") { root.sharing = true; root.shareEnded.stop() }
                else root.shareEnded.restart()
            }
        }
    }
    property Timer shareEnded: Timer { interval: 2000; onTriggered: root.sharing = false }
    property Process monitors: Process {
        // "all" also lists screens that mirror another one.
        command: ["hyprctl", "-j", "monitors", "all"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    root.outputs = JSON.parse(text).map(m => ({
                        name: m.name,
                        description: (m.make + " " + m.model).trim(),
                        // Tells two screens apart that use the same socket in turn.
                        identity: (m.make + " " + m.model + " " + (m.serial || "")).trim(),
                        mode: `${m.width}x${m.height}@${m.refreshRate.toFixed(2)}`,
                        scale: m.scale,
                        modes: m.availableModes.map(s => s.replace("Hz", "")),
                        x: m.x, y: m.y,
                        w: Math.round((m.transform % 2 === 1 ? m.height : m.width) / m.scale),
                        h: Math.round((m.transform % 2 === 1 ? m.width : m.height) / m.scale),
                        transform: m.transform % 4,
                        // The screen can show HDR, and does now.
                        hdrCapable: !!(m.hardwareDetails && m.hardwareDetails.hdr),
                        hdr: /^hdr/.test(m.colorManagementPreset || ""),
                        mirror: !!m.mirrorOf && m.mirrorOf !== "none",
                        disabled: !!m.disabled
                    }))
                } catch (e) { console.warn("hyprctl monitors:", e) }
                root.lookLater.restart()
            }
        }
    }

    // ---- screens that go away and come back ------------------------------------------
    // When a screen is switched off, mirrored or unplugged, Hyprland moves its
    // workspaces to another screen and leaves them there when it returns.
    // Each workspace's home screen is written down (Config.screenHomes) and
    // kept while that screen is away, so its workspaces and their windows
    // go back. A floating window left outside its screen (Settings, say) is
    // brought back into view, and Settings itself is fetched to the screen
    // in front, so its "Keep" button can be reached.
    property var screensOn: null        // names in the last look; null before the first
    property Timer lookLater: Timer {
        interval: 700
        onTriggered: { if (root.look.running) restart(); else root.look.running = true }
    }
    property Process look: Process {
        command: ["sh", "-c", "hyprctl -j monitors; echo @@; hyprctl -j workspaces; echo @@; hyprctl -j clients"]
        stdout: StdioCollector { onStreamFinished: root.settleScreens(text) }
    }
    function settleScreens(text) {
        const parts = text.split("\n@@\n")
        let mons, spaces, wins
        try { mons = JSON.parse(parts[0]); spaces = JSON.parse(parts[1]); wins = JSON.parse(parts[2]) } catch (e) { return }
        const on = mons.filter(m => !m.disabled && !(m.mirrorOf && m.mirrorOf !== "none"))
        const names = on.map(m => m.name)
        if (names.length === 0 || !Config.loaded) return
        const before = screensOn
        screensOn = names
        // After a restart every screen counts as just come back.
        const back = before ? names.filter(n => !before.includes(n)) : names
        const gone = before ? before.filter(n => !names.includes(n)) : []

        const oldHomes = Config.screenHomes || {}
        const homes = {}, moves = []
        for (const w of spaces) {
            if (w.id <= 0) continue
            const home = oldHomes[w.id]
            if (home && home !== w.monitor && back.includes(home)) { moves.push({ id: w.id, to: home }); homes[w.id] = home }
            else if (home && !names.includes(home)) homes[w.id] = home      // its screen is away: wait for it
            else homes[w.id] = w.monitor
        }
        if (JSON.stringify(homes) !== JSON.stringify(oldHomes)) Config.screenHomes = homes

        for (const m of moves) dsp(`hl.dsp.workspace.move({ workspace = ${m.id}, monitor = "${m.to}" })`)
        // Windows are looked at again once the moves are done.
        if (moves.length > 0) { lookLater.restart(); return }

        const shown = on.map(m => m.activeWorkspace ? m.activeWorkspace.id : 0)
        const front = on.find(m => m.focused) ?? on[0]
        const area = m => {
            const turned = m.transform % 2 === 1
            return { x: m.x, y: m.y, w: (turned ? m.height : m.width) / m.scale, h: (turned ? m.width : m.height) / m.scale }
        }
        let again = false
        for (const c of wins) {
            if (!c.mapped || c.hidden || !c.workspace || c.workspace.id <= 0) continue
            const settings = c.class === "org.quickshell" && String(c.title).includes("Voidline Settings")
            // Settings was on a screen that went away and is now out of sight.
            if (settings && gone.length > 0 && gone.includes(oldHomes[c.workspace.id]) && !shown.includes(c.workspace.id) && front.activeWorkspace) {
                dsp(`hl.dsp.window.move({ window = "${sel(c.address)}", workspace = ${front.activeWorkspace.id}, follow = false })`)
                focusWindow(c.address)
                again = true
                continue
            }
            if (!c.floating) continue
            const space = spaces.find(w => w.id === c.workspace.id)
            const m = on.find(x => space && x.name === space.monitor)
            if (!m) continue
            const a = area(m)
            const cx = c.at[0] + c.size[0] / 2, cy = c.at[1] + c.size[1] / 2
            if (cx >= a.x && cx < a.x + a.w && cy >= a.y && cy < a.y + a.h) continue
            const x = a.x + Math.max(0, (a.w - c.size[0]) / 2), y = a.y + Math.max(0, (a.h - c.size[1]) / 2)
            dsp(`hl.dsp.window.move({ window = "${sel(c.address)}", x = ${Math.round(x)}, y = ${Math.round(y)} })`)
        }
        if (again) lookLater.restart()
    }
}
