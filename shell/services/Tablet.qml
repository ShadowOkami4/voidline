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
    function isArtist(t) { return /artist/i.test(t.mode || "") }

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
    function setArtist(t, on) {
        const mode = on ? artistMode : absoluteMode
        if (mode.length > 0) run('timeout 10 otd setoutputmode "$1" "$2"', [t.name, mode])
    }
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
