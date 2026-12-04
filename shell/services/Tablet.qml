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
    // Output modes OTD offers, as it names them.
    property var modes: []
    // Kernel tablet drivers that keep the tablet from OTD: "hid_uclogic wacom".
    property string kernelDrivers: ""
    property bool hasGui: false
    property string problem: ""
    property bool busy: false

    readonly property string artistMode: modes.find(m => /artist/i.test(m)) ?? ""
    readonly property string absoluteMode: modes.find(m => /absolute/i.test(m)) ?? ""
    function isArtist(t) { return /artist/i.test(t.mode || "") }

    function refresh() { if (!scan.running) scan.running = true }

    Process {
        id: scan
        command: ["sh", "-c", `
command -v otd >/dev/null || { echo "@@none"; exit 0; }
command -v otd-gui >/dev/null && echo "@@gui"
mods=$(lsmod 2>/dev/null | awk '$1 == "hid_uclogic" || $1 == "wacom" || $1 == "hid_digimend_uclogic" { printf "%s ", $1 }')
echo "@@kernel $mods"
systemctl --user is-active --quiet opentabletdriver.service || pgrep -x otd-daemon >/dev/null || pgrep -f OpenTabletDriver.Daemon >/dev/null || { echo "@@stopped"; exit 0; }
echo "@@modes"; timeout 10 otd listoutputmodes 2>/dev/null
echo "@@tablets"
timeout 10 otd gettablets 2>/dev/null | sed -n 's/^\\(.*\\) (Vendor.*/\\1/p' | while IFS= read -r t; do
    [ -n "$t" ] || continue
    m=$(timeout 10 otd getoutputmode "$t" 2>/dev/null | tr '\\n' ' ')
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
                let part = "", modes = [], tablets = []
                for (const line of t.split("\n")) {
                    if (line === "@@modes" || line === "@@tablets") { part = line; continue }
                    if (line.startsWith("@@") || line.trim().length === 0) continue
                    if (part === "@@modes") modes.push(line.trim())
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

    function startDaemon() {
        run("systemctl --user enable --now opentabletdriver.service || { (setsid otd-daemon >/dev/null 2>&1 &); sleep 2; }")
    }
    function openApp() { Quickshell.execDetached(["otd-gui"]) }
    // Pressure works with OTD's "Artist" mode on Linux.
    function setArtist(t, on) {
        const mode = on ? artistMode : absoluteMode
        if (mode.length > 0) run('timeout 10 otd setoutputmode "$1" "$2"', [t.name, mode])
    }
    // OTD's whole display area: the compositor decides where the pen goes.
    // Index 0 of OTD's display list is its virtual screen (all screens).
    function useWholeArea() {
        if (!running || tablets.length === 0) return
        run('for t in "$@"; do timeout 10 otd maptodisplayindex "$t" 0 || exit 1; done', tablets.map(t => t.name))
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
