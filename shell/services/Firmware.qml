pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Firmware updates through fwupd and the LVFS: BIOS/UEFI, SSDs, docks,
// keyboards, webcams and more, where the maker publishes them there.
Singleton {
    id: root

    property bool read: false
    property bool installed: false
    property bool checking: false
    property int devices: 0            // devices fwupd can update at all
    // [{ name, from, to, summary }]
    property var updates: []
    property bool needsRestart: false
    property string checkedAt: ""

    function refresh() { if (!look.running) look.running = true }
    // Downloads the newest list from the LVFS first.
    function check() {
        if (checking || !installed) return
        checking = true
        fetch.running = true
    }
    function updateAll() {
        if (updates.length === 0) return
        Packages.start("update", Lang.t("Firmware update"), ["fwupdmgr", "update", "--assume-yes", "--no-reboot-check"])
    }
    Component.onCompleted: refresh()

    Process {
        id: fetch
        command: ["sh", "-c", "fwupdmgr refresh --force >/dev/null 2>&1; true"]
        onExited: { root.checking = false; root.checkedAt = Qt.formatTime(new Date(), "HH:mm"); root.refresh() }
    }

    Process {
        id: look
        environment: ({ LC_ALL: "C" })
        command: ["sh", "-c", `
command -v fwupdmgr >/dev/null || exit 0
echo "@@installed"
echo "@@devices"; fwupdmgr get-devices --json 2>/dev/null
echo "@@updates"; fwupdmgr get-updates --json 2>/dev/null
exit 0`]
        stdout: StdioCollector {
            onStreamFinished: {
                root.installed = text.includes("@@installed")
                const part = (from, to) => {
                    const i = text.indexOf(from)
                    if (i < 0) return null
                    const j = to ? text.indexOf(to, i) : -1
                    try { return JSON.parse(text.slice(i + from.length, j < 0 ? undefined : j).trim()) } catch (e) { return null }
                }
                const devs = part("@@devices", "@@updates")
                root.devices = devs && devs.Devices ? devs.Devices.filter(d => (d.Flags || []).includes("updatable")).length : 0
                const ups = part("@@updates", null)
                const list = []
                for (const d of (ups && ups.Devices) || []) {
                    const r = (d.Releases || [])[0]
                    if (r) list.push({ name: d.Name || "", from: d.Version || "", to: r.Version || "", summary: r.Summary || "" })
                }
                root.updates = list
                root.read = true
            }
        }
    }

    Connections {
        target: Packages
        function onBusyChanged() {
            if (Packages.busy === "" && Packages.lastDone === Lang.t("Firmware update") && /reboot|restart/i.test(Packages.seen))
                root.needsRestart = Packages.lastOk
            if (Packages.busy === "") root.refresh()
        }
    }
}
