pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// USB sticks, SD cards and external disks: when one is plugged in it is
// made ready (mounted through udisks, as file managers do) and a
// notification offers to open it. Settings > Storage & drives lists them.
Singleton {
    id: root

    readonly property bool ready: true
    // Device paths of removable volumes seen so far; null until the first look.
    property var known: null

    Connections { target: Backend; function onDrives() { if (Config.automount) settle.restart() } }
    Process {
        running: Config.automount && !Backend.connected
        command: Shell.solo("udisks", ["udisksctl", "monitor"])
        stdout: SplitParser { onRead: line => { if (/Added|Removed/.test(line)) settle.restart() } }
    }
    Timer { id: settle; interval: 900; onTriggered: root.look() }
    Timer { interval: 3000; running: Config.automount; onTriggered: root.look() }
    // From voidlined (UDisks2) when it is there; otherwise lsblk.
    property bool asking: false
    function look() {
        if (asking || scan.running) return
        asking = Backend.ask("drives", list => {
            root.asking = false
            if (list) root.take(list.filter(v => v.rm).map(v => ({ dev: v.dev, label: v.label || "", size: v.size || 0, mount: v.mount || "" })))
            else scan.running = true
        })
        if (!asking) scan.running = true
    }
    function take(found) {
        const first = known === null
        const before = known || []
        known = found.map(v => v.dev)
        // What was there when the shell started is left alone.
        if (first) return
        // With mounting on its own off the drive is only offered:
        // the notification mounts it when asked.
        for (const v of found) if (!before.includes(v.dev)) welcome(v, !Config.automount)
    }

    Process {
        id: scan
        command: ["lsblk", "-J", "-b", "-o", "NAME,PATH,LABEL,SIZE,TYPE,MOUNTPOINT,RM,HOTPLUG,FSTYPE,TRAN"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                const walk = (node, removable) => {
                    const rm = removable || !!(node.rm || node.hotplug || node.tran === "usb")
                    if (rm && node.fstype && node.fstype !== "swap" && node.fstype !== "crypto_LUKS" && (node.type === "part" || node.type === "disk"))
                        found.push({ dev: node.path, label: node.label || "", size: parseInt(node.size) || 0, mount: node.mountpoint || "" })
                    for (const c of node.children || []) walk(c, rm)
                }
                try { for (const d of JSON.parse(text).blockdevices) walk(d, false) } catch (e) { return }
                root.take(found)
            }
        }
    }

    // Mounts the volume if needed, then shows a notification with "Open".
    // `ask`: it is offered first ("Mount and open") and mounted on a click.
    // A drive that will not mount says so, with a way to the storage page.
    // Device, texts and labels go in as data, never as part of the command.
    function welcome(v, ask) {
        if (!/^\/dev\/[\w\/.-]+$/.test(v.dev)) return
        const name = v.label.length > 0 ? v.label : Lang.t("Drive plugged in")
        Quickshell.execDetached(["sh", "-c", `
dev="$1"; title="$2"; size="$3"; open="$4"; mountopen="$5"; failed="$6"; details="$7"; ask="$8"; shell="$9"; ready="${10}"
where=$(lsblk -no MOUNTPOINT "$dev" | head -n 1)
if [ -z "$where" ]; then
    if [ "$ask" = 1 ]; then
        answer=$(timeout 1h notify-send -a Voidline -i voidline-usb --action=mount="$mountopen" "$title" "$size")
        [ "$answer" = mount ] || exit 0
    fi
    if ! udisksctl mount -b "$dev" --no-user-interaction >/dev/null 2>&1; then
        answer=$(timeout 10m notify-send -a Voidline -i voidline-usb -u critical --action=details="$details" "$title" "$failed")
        [ "$answer" = details ] && qs -p "$shell" ipc call shell settingsPage drives >/dev/null 2>&1
        exit 0
    fi
    where=$(lsblk -no MOUNTPOINT "$dev" | head -n 1)
fi
[ -n "$where" ] || exit 0
answer=$(timeout 1h notify-send -a Voidline -i voidline-usb --action=open="$open" "$title" "$size  ·  $ready")
[ "$answer" = open ] && env -u QT_SCALE_FACTOR -u VOIDLINE_UI_SCALE -u MALLOC_CONF -u PYTHONDONTWRITEBYTECODE xdg-open "$where"
true`, "sh", v.dev, name, Format.bytes(v.size), Lang.t("Open##verb"), Lang.t("Mount and open"), Lang.t("It could not be mounted. It may be in use or damaged."), Lang.t("Details"), ask ? "1" : "0", Quickshell.shellDir, Lang.t("Ready to use")])
    }
}
