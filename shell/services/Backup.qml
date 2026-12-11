pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Snapshots of the system with Timeshift, so a broken update can be undone.
// On ext4 Timeshift copies the system with rsync (later snapshots only
// store what changed); on Btrfs it takes a snapshot in a moment. Your home
// folder is left out: this is about the system, not your files.
//
// Voidline makes one before every "Update everything" (Packages.updateAll)
// and keeps its newest three; restoring is done in Timeshift's own app,
// which also knows how to restore from a live USB stick.
Singleton {
    id: root

    property bool read: false
    property bool installed: false
    property string fs: ""            // file system of /
    property bool setUp: false        // Timeshift knows where to put snapshots
    property int freeGb: 0            // free space on /
    property int systemGb: 0          // size of the system without /home, roughly

    // Ready to make snapshots on its own.
    readonly property bool ready: installed && (fs === "ext4" || fs === "btrfs" || fs === "xfs")
    readonly property string updateNote: "Before update (Voidline)"

    function refresh() { if (!look.running) look.running = true }
    Component.onCompleted: refresh()

    Process {
        id: look
        command: ["sh", "-c", `
command -v timeshift >/dev/null && echo installed
echo "fs=$(findmnt -no FSTYPE /)"
grep -qs '"backup_device_uuid" *: *"[^"]' /etc/timeshift/timeshift.json && echo setup
echo "free=$(df -BG --output=avail / | tail -n 1 | tr -dc 0-9)"
used=$(df -BG --output=used / | tail -n 1 | tr -dc 0-9)
home=0
[ "$(findmnt -no TARGET --target /home)" = / ] && home=$(du -sxBG /home 2>/dev/null | cut -f1 | tr -dc 0-9)
echo "system=$(( used - home ))"
exit 0`]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").map(l => l.trim())
                const val = k => { const l = lines.find(x => x.startsWith(k + "=")); return l ? l.slice(k.length + 1) : "" }
                root.installed = lines.includes("installed")
                root.setUp = lines.includes("setup")
                root.fs = val("fs")
                root.freeGb = parseInt(val("free")) || 0
                root.systemGb = Math.max(0, parseInt(val("system")) || 0)
                root.read = true
            }
        }
    }

    // Run as root (pkexec), with the description as $1. Makes the snapshot
    // on the disk the system is on, prints "@@snapshot <name>", and deletes
    // all but the newest three snapshots carrying the same description.
    readonly property string script: `
set -e
dev=$(findmnt -no UUID /)
mode=--rsync; [ "$(findmnt -no FSTYPE /)" = btrfs ] && mode=--btrfs
timeshift --create $mode --snapshot-device "$dev" --comments "$1" --tags O --scripted --yes
names() { timeshift --list --snapshot-device "$dev" --scripted 2>/dev/null | grep -F -- "$1" | grep -o '[0-9]\\{4\\}-[0-9]\\{2\\}-[0-9]\\{2\\}_[0-9]\\{2\\}-[0-9]\\{2\\}-[0-9]\\{2\\}' | sort; }
last=$(names "$1" | tail -n 1)
[ -n "$last" ] && echo "@@snapshot $last"
names "$1" | head -n -3 | while read -r n; do
    timeshift --delete --snapshot "$n" --snapshot-device "$dev" --scripted --yes >/dev/null 2>&1 || true
done
`

    // A snapshot right now, on its own (also the first one, which sets
    // Timeshift up). Runs through Packages so it shows the same progress.
    function snapshotNow() {
        Packages.start("update", Lang.t("Snapshot of the system"), ["sh", "-c", `
echo "@@stage snapshot"
pkexec sh -c "$1" sh "$2" || { echo "@@snapfail"; exit 5; }`, "sh", script, "Made in Settings (Voidline)"])
    }

    // Timeshift's own app: see, restore and delete snapshots.
    function openTimeshift() {
        Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv, "timeshift-launcher"])
    }

    Connections {
        target: Packages
        function onBusyChanged() { if (Packages.busy === "") root.refresh() }
    }
}
