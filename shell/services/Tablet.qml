pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Drawing tablets through OpenTabletDriver (OTD), when it is installed.
//
// Which screen the pen works on is the compositor's job (WmConfig writes it
// for Hyprland and Niri, for every tablet). OTD itself is then told to use
// its whole area, so the two never map twice. OTD's own window stays the
// place for areas and pen buttons.
Singleton {
    id: root

    readonly property bool ready: true

    property bool scanned: false
    property bool installed: false
    property bool running: false
    // [{ name, mode }]: mode is the output mode OTD reports ("" when unknown).
    property var tablets: []
    // Output modes OTD offers: [{ path, name }]; setoutputmode takes the path.
    property var modes: []
    // Running, but not set to start after login.
    property bool notEnabled: false
    // Kernel tablet drivers that keep the tablet from OTD: "hid_uclogic wacom".
    property string kernelDrivers: ""
    property bool hasGui: false
    property string problem: ""
    property bool busy: false

    readonly property string artistMode: (modes.find(m => /artist/i.test(m.name)) ?? { path: "" }).path
    readonly property string absoluteMode: (modes.find(m => /^absolute/i.test(m.name)) ?? { path: "" }).path
    readonly property string relativeMode: (modes.find(m => /^relative/i.test(m.name)) ?? { path: "" }).path
    function isArtist(t) { return /artist/i.test(t.mode || "") }

    // ---- OTD's own settings file -----------------------------------------------------
    // Everything a normal user changes lives in one profile per tablet in
    // settings.json. Voidline edits a copy and hands it to the daemon
    // ("otd loadsettings"), which applies it at once and saves it; with the
    // daemon stopped the file is written directly.
    readonly property string settingsPath: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/OpenTabletDriver/settings.json"
    property var settings: null
    FileView {
        id: settingsFile
        path: root.installed ? root.settingsPath : ""
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try { root.settings = JSON.parse(text()) } catch (e) { return }
            root.rememberSizes()
        }
    }
    function profile(name) { return settings && settings.Profiles ? (settings.Profiles.find(p => p.Tablet === name) ?? null) : null }

    property string pending: ""
    function change(name, edit) {
        if (!settings) return
        const s = JSON.parse(JSON.stringify(settings))
        const p = (s.Profiles || []).find(p => p.Tablet === name)
        if (!p) return
        edit(p)
        settings = s
        pending = JSON.stringify(s, null, 2)
        applyLater.restart()
    }
    Timer { id: applyLater; interval: 400; onTriggered: root.applyNow() }
    function applyNow() {
        if (pending.length === 0) return
        if (busy) { applyLater.restart(); return }
        const text = pending
        pending = ""
        run(`f="\${XDG_RUNTIME_DIR:-/tmp}/voidline-otd.json"
printf '%s\\n' "$1" > "$f"
timeout 10 otd loadsettings "$f" >/dev/null 2>&1 || { mkdir -p "\${2%/*}"; cp "$f" "$2"; }
rm -f "$f"`, [text, settingsPath])
    }

    // Output: "artist" (pen with pressure), "absolute" (pen without pressure,
    // apps see a mouse), "relative" (moves the pointer like a touchpad).
    function modeOf(name) {
        const p = profile(name)
        const path = p && p.OutputMode ? p.OutputMode.Path : ""
        return /Artist/.test(path) ? "artist" : (/Relative/.test(path) ? "relative" : (/Absolute/.test(path) ? "absolute" : ""))
    }
    function setMode(name, kind) {
        const path = kind === "artist" ? artistMode : (kind === "relative" ? relativeMode : absoluteMode)
        if (path.length === 0) return
        // Clicks are made differently in each mode: the buttons are written
        // again for the new one.
        const pens = [], keys = []
        for (let i = 0; i < buttonCount(name); i++) pens.push(buttonKind(name, i))
        for (let i = 0; i < keyCount(name); i++) keys.push(keyKind(name, i))
        const artist = kind === "artist"
        change(name, p => {
            p.OutputMode = { Path: path, Settings: [], Enable: true }
            pens.forEach((k, i) => { if (k !== "other") p.Bindings.PenButtons[i] = makeBinding(k, artist) })
            keys.forEach((k, i) => { if (k !== "other") p.Bindings.AuxButtons[i] = artist && k.startsWith("mouse:") ? null : makeBinding(k, artist) })
        })
    }

    // How hard the tip has to press before it draws, in percent.
    function tipThreshold(name) { const p = profile(name); return p && p.Bindings ? Number(p.Bindings.TipActivationThreshold || 0) : 0 }
    function setTipThreshold(name, v) { change(name, p => p.Bindings.TipActivationThreshold = v) }

    // Pointer speed in relative mode (pixels per millimetre).
    function speed(name) { const p = profile(name); return p && p.RelativeModeSettings ? Number(p.RelativeModeSettings.XSensitivity || 10) : 10 }
    function setSpeed(name, v) { change(name, p => { p.RelativeModeSettings.XSensitivity = v; p.RelativeModeSettings.YSensitivity = v }) }

    // Left-handed: the tablet turned around, buttons on the other side.
    function leftHanded(name) { const p = profile(name); return !!p && Math.round(Number(p.AbsoluteModeSettings.Tablet.Rotation || 0)) === 180 }
    function setLeftHanded(name, on) {
        change(name, p => { p.AbsoluteModeSettings.Tablet.Rotation = on ? 180 : 0; p.RelativeModeSettings.RelativeRotation = on ? 180 : 0 })
    }

    // The whole surface, or a part shaped like the screen so circles stay
    // round. OTD starts with the whole surface; its size is kept here the
    // first time a tablet is seen, as OTD does not tell it otherwise.
    function rememberSizes() {
        if (!settings || !settings.Profiles) return
        const known = Object.assign({}, Config.tabletSizes)
        let changed = false
        for (const p of settings.Profiles) {
            const t = p.AbsoluteModeSettings ? p.AbsoluteModeSettings.Tablet : null
            if (!t || !(t.Width > 0) || !(t.Height > 0)) continue
            const centred = Math.abs(t.X - t.Width / 2) < 0.2 && Math.abs(t.Y - t.Height / 2) < 0.2
            const had = known[p.Tablet]
            if (centred && (!had || t.Width * t.Height > had[0] * had[1] + 0.01)) { known[p.Tablet] = [t.Width, t.Height]; changed = true }
        }
        if (changed) Config.tabletSizes = known
    }
    function fullSize(name) { return Config.tabletSizes[name] ?? null }
    function areaKind(name) {
        const p = profile(name), full = fullSize(name)
        if (!p || !full) return "whole"
        const t = p.AbsoluteModeSettings.Tablet
        return Math.abs(t.Width - full[0]) < 0.5 && Math.abs(t.Height - full[1]) < 0.5 ? "whole" : "screen"
    }
    // The pen's screen (or all of them) decides the shape.
    function screenShape() {
        const ss = Quickshell.screens.filter(s => Config.tabletScreen.length === 0 || s.name === Config.tabletScreen)
        if (ss.length === 0) return 16 / 9
        const x0 = Math.min(...ss.map(s => s.x)), y0 = Math.min(...ss.map(s => s.y))
        const x1 = Math.max(...ss.map(s => s.x + s.width)), y1 = Math.max(...ss.map(s => s.y + s.height))
        return (x1 - x0) / Math.max(1, y1 - y0)
    }
    function setArea(name, kind) {
        const full = fullSize(name)
        if (!full) return
        let w = full[0], h = full[1]
        if (kind === "screen") {
            const shape = screenShape()
            if (w / h > shape) w = h * shape
            else h = w / shape
        }
        change(name, p => {
            const t = p.AbsoluteModeSettings.Tablet
            t.Width = Number(w.toFixed(2)); t.Height = Number(h.toFixed(2))
            t.X = Number((full[0] / 2).toFixed(2)); t.Y = Number((full[1] / 2).toFixed(2))
        })
    }

    // What a button or key does, as one word:
    //   "mouse:Right" / "mouse:Middle"  a click
    //   "eraser"                        the pen's eraser
    //   "keys:Control+Z"                keys pressed together (OTD's names)
    //   "none", or "other" for anything set in OTD's own window.
    // In the drawing mode OTD cannot click like a mouse; there a pen button
    // sends the pen's own buttons, which the system reads as middle (lower)
    // and right (upper) click, and the tablet's keys offer no clicks.
    readonly property string adaptivePath: "OpenTabletDriver.Desktop.Binding.AdaptiveBinding"
    function kindOf(b) {
        if (!b) return "none"
        const v = String(((b.Settings || [])[0] ?? { Value: "" }).Value)
        if (/AdaptiveBinding$/.test(b.Path)) return v === "Eraser" ? "eraser" : (v === "Button 1" ? "mouse:Middle" : (v === "Button 2" ? "mouse:Right" : "other"))
        if (/\.MouseBinding$/.test(b.Path)) return v === "Right" || v === "Middle" ? "mouse:" + v : "other"
        if (/\.(Multi)?KeyBinding$/.test(b.Path)) return "keys:" + v.split("+").map(k => k.trim()).join("+")
        return "other"
    }
    function makeBinding(kind, artist) {
        if (kind.startsWith("keys:"))
            return { Path: "OpenTabletDriver.Desktop.Binding.MultiKeyBinding", Settings: [{ Property: "Keys", Value: kind.slice(5) }], Enable: true }
        if (kind === "eraser") return { Path: adaptivePath, Settings: [{ Property: "Binding", Value: "Eraser" }], Enable: true }
        if (kind.startsWith("mouse:")) {
            const button = kind.slice(6)
            return artist ? { Path: adaptivePath, Settings: [{ Property: "Binding", Value: button === "Right" ? "Button 2" : "Button 1" }], Enable: true }
                : { Path: "OpenTabletDriver.Desktop.Binding.MouseBinding", Settings: [{ Property: "Button", Value: button }], Enable: true }
        }
        return null
    }
    readonly property var keyChoices: [
        { value: "keys:Control+Z", label: Lang.t("Undo") },
        { value: "keys:Control+Shift+Z", label: Lang.t("Redo") },
        { value: "keys:LeftBracket", label: Lang.t("Smaller brush") },
        { value: "keys:RightBracket", label: Lang.t("Bigger brush") },
        { value: "keys:E", label: Lang.t("Eraser (E)") },
        { value: "keys:Space", label: Lang.t("Hold: move the canvas (Space)") },
        { value: "keys:Control", label: Lang.t("Hold: Ctrl") },
        { value: "keys:Shift", label: Lang.t("Hold: Shift") },
        { value: "keys:LeftAlt", label: Lang.t("Hold: Alt") },
        { value: "keys:Control+Plus", label: Lang.t("Zoom in") },
        { value: "keys:Control+Minus", label: Lang.t("Zoom out") },
        { value: "keys:Control+S", label: Lang.t("Save") },
        { value: "keys:Tab", label: Lang.t("Hide panels (Tab)") }
    ]
    readonly property var clickChoices: [
        { value: "mouse:Right", label: Lang.t("Right click") },
        { value: "mouse:Middle", label: Lang.t("Middle click") }
    ]
    readonly property var noChoice: [{ value: "none", label: Lang.t("Nothing") }]

    // Pen buttons.
    function buttonCount(name) { const p = profile(name); return p && p.Bindings && p.Bindings.PenButtons ? p.Bindings.PenButtons.length : 0 }
    function buttonKind(name, i) { const p = profile(name); return kindOf(p && p.Bindings && p.Bindings.PenButtons ? p.Bindings.PenButtons[i] : null) }
    function buttonChoices() { return clickChoices.concat([{ value: "eraser", label: Lang.t("Eraser") }], keyChoices, noChoice) }
    function setButton(name, i, kind) { const artist = modeOf(name) === "artist"; change(name, p => { p.Bindings.PenButtons[i] = makeBinding(kind, artist) }) }

    // The tablet's own keys (express keys).
    function keyCount(name) { const p = profile(name); return p && p.Bindings && p.Bindings.AuxButtons ? p.Bindings.AuxButtons.length : 0 }
    function keyKind(name, i) { const p = profile(name); return kindOf(p && p.Bindings && p.Bindings.AuxButtons ? p.Bindings.AuxButtons[i] : null) }
    function keyChoicesFor(name) { return keyChoices.concat(modeOf(name) === "artist" ? [] : clickChoices, noChoice) }
    function setKey(name, i, kind) { const artist = modeOf(name) === "artist"; change(name, p => { p.Bindings.AuxButtons[i] = makeBinding(kind, artist) }) }

    function refresh() { if (!scan.running) scan.running = true }

    Process {
        id: scan
        command: ["sh", "-c", `
command -v otd >/dev/null || { echo "@@none"; exit 0; }
command -v otd-gui >/dev/null && echo "@@gui"
mods=$(lsmod 2>/dev/null | awk '$1 == "hid_uclogic" || $1 == "wacom" || $1 == "hid_digimend_uclogic" { printf "%s ", $1 }')
echo "@@kernel $mods"
systemctl --user is-active --quiet opentabletdriver.service || pgrep -x otd-daemon >/dev/null || pgrep -f "[O]penTabletDriver[.]Daemon" >/dev/null || { echo "@@stopped"; exit 0; }
systemctl --user is-enabled --quiet opentabletdriver.service || echo "@@notenabled"
# "OpenTabletDriver.Desktop.Output.LinuxArtistMode [Artist Mode]"
echo "@@modes"; timeout 10 otd listoutputmodes 2>/dev/null
# The tablets connected now: those the daemon found in its latest search
# (it searches again by itself when one is plugged in or out).
echo "@@tablets"
timeout 10 otd log 2>/dev/null | awk '/Searching for tablets\\.\\.\\./ { n = 0; delete t } /Found tablet / { s = $0; sub(/.*Found tablet .?/, "", s); sub(/.$/, "", s); t[n++] = s } END { for (i = 0; i < n; i++) print t[i] }' | sort -u | while IFS= read -r t; do
    [ -n "$t" ] || continue
    m=$(timeout 10 otd getoutputmode "$t" 2>/dev/null | sed -n "s/^Output Mode: '\\(.*\\)'$/\\1/p")
    printf '%s\\t%s\\n' "$t" "$m"
done
true`]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text
                root.scanned = true
                root.installed = !t.includes("@@none")
                root.hasGui = t.includes("@@gui")
                root.kernelDrivers = ((t.match(/@@kernel ([^\n]*)/) || ["", ""])[1]).trim()
                root.running = root.installed && !t.includes("@@stopped")
                root.notEnabled = t.includes("@@notenabled")
                // Voidline started it before: it keeps it running, also where
                // the session does not start graphical-session.target.
                if (root.installed && !root.running && Config.tabletDaemon && !root.busy && !root.triedStart) { root.triedStart = true; root.startDaemon() }
                else if (root.running && root.notEnabled && Config.tabletDaemon) Quickshell.execDetached(["systemctl", "--user", "enable", "opentabletdriver.service"])
                let part = "", modes = [], tablets = []
                for (const line of t.split("\n")) {
                    if (line === "@@modes" || line === "@@tablets") { part = line; continue }
                    if (line.startsWith("@@") || line.trim().length === 0) continue
                    if (part === "@@modes") {
                        const m = line.trim().match(/^(\S+)\s+\[(.*)\]$/)
                        if (m) modes.push({ path: m[1], name: m[2] })
                    }
                    else if (part === "@@tablets") {
                        const [name, mode] = line.split("\t")
                        tablets.push({ name: name.trim(), mode: (mode || "").trim() })
                    }
                }
                root.modes = modes
                root.tablets = tablets
            }
        }
    }

    // ---- changes -------------------------------------------------------------------
    // Each runs in the background, then the list is read again. OTD keeps
    // changes in memory, so they are saved to its settings file as well.
    function run(script, args) {
        problem = ""
        busy = true
        job.command = ["sh", "-c", script + "\ntimeout 10 otd save-defaults >/dev/null 2>&1; true", "sh"].concat(args || [])
        job.running = true
    }
    Process {
        id: job
        stderr: StdioCollector { id: jobErrors }
        onExited: code => {
            root.busy = false
            if (code !== 0) root.problem = jobErrors.text.trim().split("\n").pop() || Lang.t("That did not work.")
            root.refresh()
        }
    }

    property bool triedStart: false
    // Started through systemd and switched on for every login. Its unit only
    // runs where the session reaches graphical-session.target and passes on
    // WAYLAND_DISPLAY; elsewhere Voidline starts it itself after login.
    function startDaemon() {
        Config.tabletDaemon = true
        run(`systemctl --user enable opentabletdriver.service >/dev/null 2>&1
systemctl --user import-environment WAYLAND_DISPLAY DISPLAY XDG_CURRENT_DESKTOP 2>/dev/null
systemctl --user reset-failed opentabletdriver.service 2>/dev/null
systemctl --user restart opentabletdriver.service && sleep 3 && systemctl --user is-active --quiet opentabletdriver.service ||
    { pgrep -f "[O]penTabletDriver[.]Daemon" >/dev/null || (setsid otd-daemon >/dev/null 2>&1 &); sleep 3; }`)
    }
    function openApp() { Quickshell.execDetached(["otd-gui"]) }
    // Pressure works with OTD's "Artist" mode on Linux.
    function setArtist(t, on) { setMode(t.name, on ? "artist" : "absolute") }
    function restartDaemon() { run("systemctl --user restart opentabletdriver.service && sleep 3") }
    // OTD's whole display area: the compositor decides where the pen goes.
    // OTD counts in the same logical pixels as the screens; the area is
    // given as its size and its centre.
    function useWholeArea() {
        if (!running || tablets.length === 0) return
        const ss = Quickshell.screens
        if (ss.length === 0) return
        const x0 = Math.min(...ss.map(s => s.x)), y0 = Math.min(...ss.map(s => s.y))
        const x1 = Math.max(...ss.map(s => s.x + s.width)), y1 = Math.max(...ss.map(s => s.y + s.height))
        const w = x1 - x0, h = y1 - y0
        run('w=$1; h=$2; x=$3; y=$4; shift 4; for t in "$@"; do timeout 10 otd setdisplayarea "$t" "$w" "$h" "$x" "$y" || exit 1; done',
            [String(w), String(h), String(x0 + w / 2), String(y0 + h / 2)].concat(tablets.map(t => t.name)))
    }
    // The system's own tablet drivers grab the tablet before OTD does. Its
    // package keeps them from loading at boot; this frees the tablet now.
    function freeKernelDrivers() {
        const mods = kernelDrivers.split(/\s+/).filter(m => /^[a-z_]+$/.test(m))
        if (mods.length > 0) run('pkexec rmmod "$@" && sleep 1 && systemctl --user restart opentabletdriver.service', mods)
    }

    // A different pen screen: OTD goes back to its whole area so the
    // compositor's choice holds.
    readonly property string screenChoice: Config.tabletScreen
    onScreenChoiceChanged: if (Config.loaded && running) areaLater.restart()
    Timer { id: areaLater; interval: 800; onTriggered: root.useWholeArea() }

    // Tablets come and go: look again when one is plugged in.
    Timer { interval: 1500; running: true; onTriggered: root.refresh() }
    Process {
        running: root.installed
        command: ["sh", "-c", "exec udevadm monitor --udev --subsystem-match=hid 2>/dev/null"]
        stdout: SplitParser { onRead: line => { if (/ (add|remove) /.test(line)) settle.restart() } }
    }
    Timer { id: settle; interval: 2500; onTriggered: root.refresh() }
}
