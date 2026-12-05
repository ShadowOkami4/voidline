import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Disk space, and USB sticks, SD cards and external disks: open, mount, eject.
// Mounting goes through udisks, the same service file managers use, so no
// password is needed for removable drives.
ColumnLayout {
    id: page
    spacing: 24

    // [{ dev, label, size, fs, mount, used, total, percent, removable, drive }]
    property var volumes: []
    readonly property var fixed: volumes.filter(v => !v.removable && v.mount.length > 0)
    readonly property var removable: volumes.filter(v => v.removable)
    property string problem: ""

    function refresh() { scan.running = true }
    function run(args) {
        problem = ""
        action.command = ["udisksctl"].concat(args)
        action.running = true
    }
    function gb(bytes) {
        const g = bytes / 1073741824
        return g >= 100 ? Math.round(g) + " GB" : (g >= 1 ? g.toFixed(1) + " GB" : Math.round(bytes / 1048576) + " MB")
    }

    Process {
        id: scan
        running: true
        command: ["lsblk", "-J", "-b", "-o", "NAME,PATH,LABEL,SIZE,TYPE,MOUNTPOINT,RM,HOTPLUG,FSTYPE,TRAN,FSUSED,FSSIZE,PKNAME"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                const walk = (node, parent) => {
                    const removable = !!(node.rm || node.hotplug || node.tran === "usb" || (parent && parent.removable))
                    const here = { removable: removable }
                    const mount = node.mountpoint || ""
                    const real = node.fstype && node.fstype !== "swap" && !mount.startsWith("[") && mount !== "/boot" && mount !== "/efi"
                    if (real && (node.type === "part" || node.type === "disk" || node.type === "crypt" || node.type === "lvm")) {
                        const total = parseInt(node.fssize) || 0, used = parseInt(node.fsused) || 0
                        out.push({
                            dev: node.path, label: node.label || "", size: parseInt(node.size) || 0, fs: node.fstype, mount: mount,
                            used: used, total: total, percent: total > 0 ? used / total : 0, removable: removable,
                            drive: parent && parent.path ? parent.path : node.path
                        })
                    }
                    for (const c of node.children || []) walk(c, { removable: removable, path: node.type === "disk" ? node.path : (parent ? parent.path : node.path) })
                }
                try { for (const d of JSON.parse(text).blockdevices) walk(d, null) } catch (e) { console.warn("lsblk:", e) }
                page.volumes = out
            }
        }
    }
    Process {
        id: action
        stderr: StdioCollector { id: errors }
        onExited: code => {
            if (code !== 0) page.problem = errors.text.trim().split("\n").pop().replace(/^Error [^:]*: /, "") || Lang.t("That did not work.")
            page.refresh()
        }
    }
    // Plugging something in or out updates the list.
    Process {
        running: true
        command: ["udisksctl", "monitor"]
        stdout: SplitParser { onRead: line => { if (/Added|Removed|Properties Changed/.test(line)) settle.restart() } }
    }
    Timer { id: settle; interval: 700; onTriggered: page.refresh() }

    // ---- What can be cleaned up, and how much it frees ---------------------------
    // { trash, thumbs, cache, pkg, journal } in bytes; { paccache, flatpak } tools.
    property var junk: ({})
    property bool measured: false
    // The clean-up running now, by key.
    property string cleaning: ""
    // The key waiting for a second click to confirm.
    property string asking: ""
    Timer { id: forget; interval: 4000; onTriggered: page.asking = "" }
    function measure() { if (!sizes.running) sizes.running = true }
    Process {
        id: sizes
        running: true
        command: ["sh", "-c", `
b() { du -sb "$1" 2>/dev/null | cut -f1; }
echo "trash=$(b "$HOME/.local/share/Trash")"
echo "thumbs=$(b "$HOME/.cache/thumbnails")"
echo "cache=$(b "$HOME/.cache")"
echo "pkg=$(b /var/cache/pacman/pkg)"
echo "journal=$(journalctl --disk-usage 2>/dev/null | grep -o '[0-9.]*[KMGT]' | head -n 1)"
command -v paccache >/dev/null && echo "paccache=1"
command -v flatpak >/dev/null && echo "flatpak=1"
true`]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}
                const unit = { K: 1024, M: 1048576, G: 1073741824, T: 1099511627776 }
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i <= 0) continue
                    const k = line.slice(0, i), v = line.slice(i + 1).trim()
                    const m = v.match(/^([0-9.]+)([KMGT])$/)
                    out[k] = m ? Number(m[1]) * unit[m[2]] : (Number(v) || 0)
                }
                page.junk = out
                page.measured = true
            }
        }
    }
    function clean(key) {
        if (page.asking !== key) { page.asking = key; forget.restart(); return }
        page.asking = ""
        page.problem = ""
        page.cleaning = key
        const home = Quickshell.env("HOME")
        cleaner.command = ({
            trash: ["sh", "-c", "gio trash --empty 2>/dev/null || rm -rf \"$HOME/.local/share/Trash/files\" \"$HOME/.local/share/Trash/info\" \"$HOME/.local/share/Trash/expunged\""],
            thumbs: ["rm", "-rf", home + "/.cache/thumbnails"],
            pkg: ["pkexec", "sh", "-c", "paccache -rk1 && paccache -ruk0"],
            journal: ["pkexec", "journalctl", "--vacuum-size=200M"],
            flatpak: ["flatpak", "uninstall", "--unused", "-y", "--noninteractive"]
        })[key]
        cleaner.running = true
    }
    Process {
        id: cleaner
        stderr: StdioCollector { id: cleanErrors }
        onExited: code => {
            if (code === 126 || code === 127) page.problem = Lang.t("Cancelled: the password was not given.")
            else if (code !== 0) page.problem = cleanErrors.text.trim().split("\n").pop() || Lang.t("That did not work.")
            page.cleaning = ""
            page.measure()
            page.refresh()
        }
    }

    // All disks of this computer together.
    readonly property real totalBytes: fixed.reduce((s, v) => s + v.total, 0)
    readonly property real freeBytes: fixed.reduce((s, v) => s + v.total - v.used, 0)
    readonly property var shades: [Theme.primary, Theme.tertiary, Theme.secondary, Theme.error]

    Rectangle {
        visible: page.fixed.length > 0
        Layout.fillWidth: true
        implicitHeight: overview.implicitHeight + 56
        radius: Theme.cornerXXL
        color: Theme.surfaceContainer

        ColumnLayout {
            id: overview
            x: 28
            y: 28
            width: parent.width - 56
            spacing: 16

            RowLayout {
                spacing: 20
                Item {
                    implicitWidth: 72
                    implicitHeight: 72
                    Blob { anchors.fill: parent; lobes: 9; fill: Theme.primaryContainer }
                    MIcon { anchors.centerIn: parent; icon: "hard_drive"; filled: true; size: 34; color: Theme.inkOnPrimaryContainer }
                }
                ColumnLayout {
                    spacing: 0
                    Label {
                        text: page.gb(page.freeBytes) + Lang.t(" free")
                        font.pixelSize: 34
                        font.weight: Font.Black
                    }
                    Label {
                        text: Lang.t("of %1 on this computer").arg(page.gb(page.totalBytes))
                        font.weight: Font.DemiBold
                        color: Theme.inkMuted
                    }
                }
            }

            // All the space there is: what each disk uses in its colour, the rest free.
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 28
                radius: 14
                color: Theme.surfaceContainerHighest
                clip: true
                Row {
                    id: strip
                    height: parent.height
                    spacing: 3
                    Repeater {
                        model: page.fixed
                        Rectangle {
                            required property var modelData
                            required property int index
                            width: Math.max(index === 0 ? 28 : 14, (strip.parent.width - 3 * page.fixed.length) * modelData.used / Math.max(1, page.totalBytes))
                            height: strip.height
                            radius: index === 0 ? height / 2 : 4
                            color: page.shades[index % page.shades.length]
                        }
                    }
                }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 22
                Repeater {
                    model: page.fixed
                    Row {
                        required property var modelData
                        required property int index
                        spacing: 8
                        Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; radius: 6; color: page.shades[index % page.shades.length] }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: (modelData.mount === "/" ? Lang.t("System") : (modelData.label || modelData.mount)) + "  ·  "
                                + Lang.t("%1 used").arg(page.gb(modelData.used))
                            font.pixelSize: Theme.textLabel + 1
                            color: Theme.inkMuted
                        }
                    }
                }
            }
        }
    }

    Rectangle {
        visible: page.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: issue.implicitHeight + 32
        radius: Theme.cornerL
        color: Theme.errorContainer
        Label { id: issue; x: 20; y: 16; width: parent.width - 40; wrapMode: Text.Wrap; text: page.problem; font.weight: Font.DemiBold; color: Theme.inkOnErrorContainer }
    }

    SegGroup {
        title: Lang.t("When plugged in")
        SegItem {
            icon: "usb"
            hue: 1
            lobes: 8
            title: Lang.t("Make drives ready by themselves")
            description: Lang.t("A USB stick or SD card is ready as soon as you plug it in, and a notification offers to open it.")
            Toggle { checked: Config.automount; onToggled: v => Config.automount = v }
        }
    }

    SegGroup {
        title: Lang.t("This computer")
        Repeater {
            model: page.fixed
            SegItem {
                id: disk
                required property var modelData
                required property int index
                icon: modelData.mount === "/" ? "hard_drive" : "folder_open"
                hue: index
                lobes: [8, 4, 0, 5][index % 4]
                title: modelData.mount === "/" ? "System" : (modelData.label || modelData.mount)
                description: page.gb(modelData.total - modelData.used) + Lang.t(" free of ") + page.gb(modelData.total)
                clickable: true
                onClicked: Apps.openUrl("file://" + modelData.mount)
                extra: Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 12
                    radius: 6
                    color: Theme.surfaceContainerHighest
                    Rectangle {
                        width: Math.max(height, parent.width * disk.modelData.percent)
                        height: parent.height
                        radius: parent.radius
                        color: disk.modelData.percent > 0.9 ? Theme.error : Theme.primary
                    }
                }
            }
        }
    }

    SegGroup {
        title: Lang.t("Removable drives")
        Repeater {
            model: page.removable
            SegItem {
                id: stick
                required property var modelData
                required property int index
                readonly property bool mounted: modelData.mount.length > 0
                icon: "usb"
                hue: index + 2
                lobes: [0, 5, 8, 4][index % 4]
                title: modelData.label || (page.gb(modelData.size) + Lang.t(" drive"))
                description: mounted ? page.gb(modelData.total - modelData.used) + Lang.t(" free of ") + page.gb(modelData.total)
                    : page.gb(modelData.size) + Lang.t("  ·  not opened yet")
                clickable: mounted
                onClicked: Apps.openUrl("file://" + modelData.mount)
                Row {
                    spacing: 6
                    IconBtn {
                        visible: !stick.mounted
                        icon: "folder_open"
                        size: 42
                        tonal: true
                        onClicked: page.run(["mount", "-b", stick.modelData.dev])
                    }
                    IconBtn {
                        icon: "eject"
                        size: 42
                        tonal: true
                        // Unmount, then switch the drive off so it is safe to pull out.
                        onClicked: {
                            page.problem = ""
                            action.command = ["sh", "-c", "udisksctl unmount -b \"$1\" 2>/dev/null; udisksctl power-off -b \"$2\"", "sh", stick.modelData.dev, stick.modelData.drive]
                            action.running = true
                        }
                    }
                }
            }
        }
        SegItem {
            visible: page.removable.length === 0
            icon: "usb_off"
            hue: 2
            lobes: 0
            title: Lang.t("Nothing plugged in")
            description: Lang.t("USB sticks, SD cards and external disks show up here.")
        }
    }

    SegGroup {
        title: Lang.t("Free up space")
        Repeater {
            model: [
                { key: "trash", icon: "delete", title: Lang.t("Trash"), action: Lang.t("Empty"),
                  text: Lang.t("Files you deleted. Emptying it removes them for good.") },
                { key: "thumbs", icon: "photo_library", title: Lang.t("Picture previews"), action: Lang.t("Clear"),
                  text: Lang.t("Small previews of your pictures and videos. They are made again when needed.") },
                { key: "pkg", icon: "inventory_2", title: Lang.t("Downloaded updates"), action: Lang.t("Clean"), needs: "paccache",
                  text: Lang.t("Old package files from updates. The newest version of each stays, so you can still go back one step. Asks for your password.") },
                { key: "journal", icon: "receipt_long", title: Lang.t("System logs"), action: Lang.t("Shrink"),
                  text: Lang.t("Records of what the system did. Keeps the newest 200 MB. Asks for your password.") },
                { key: "flatpak", icon: "deployed_code", title: Lang.t("Unused Flatpak runtimes"), action: Lang.t("Remove"), needs: "flatpak",
                  text: Lang.t("Parts that apps from Flathub needed once and no longer use.") }
            ]
            SegItem {
                id: chore
                required property var modelData
                required property int index
                // Flatpak cannot say how much it would free without asking it all.
                readonly property real bytes: modelData.key === "flatpak" ? 0 : (page.junk[modelData.key] || 0)
                visible: page.measured && (!modelData.needs || page.junk[modelData.needs] === 1)
                    && (modelData.key === "flatpak" || bytes > (modelData.key === "journal" ? 220 * 1048576 : 1048576))
                icon: modelData.icon
                hue: index + 1
                lobes: [8, 4, 0, 5, 8][index]
                title: modelData.title + (bytes > 0 ? "  ·  " + page.gb(bytes) : "")
                description: modelData.text
                Pressable {
                    readonly property bool sure: page.asking === chore.modelData.key
                    width: Math.max(120, choreLabel.implicitWidth + 36)
                    height: 42
                    color: sure ? Theme.error : Theme.secondaryContainer
                    tint: sure ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer
                    enabledInput: page.cleaning.length === 0
                    opacity: page.cleaning.length > 0 && page.cleaning !== chore.modelData.key ? 0.5 : 1
                    Behavior on color { Tint {} }
                    onClicked: page.clean(chore.modelData.key)
                    Label {
                        id: choreLabel
                        anchors.centerIn: parent
                        text: page.cleaning === chore.modelData.key ? Lang.t("Working…") : (parent.sure ? Lang.t("Sure?") : chore.modelData.action)
                        font.weight: Font.Bold
                        color: parent.sure ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer
                    }
                }
            }
        }
        SegItem {
            visible: page.measured && (page.junk.cache || 0) > 0
            icon: "folder_special"
            hue: 0
            lobes: 4
            title: Lang.t("App caches") + "  ·  " + page.gb(page.junk.cache || 0)
            description: Lang.t("Files apps keep to start faster. Look inside to see which app uses the most.")
            clickable: true
            onClicked: Apps.openUrl("file://" + Quickshell.env("HOME") + "/.cache")
            MIcon { icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
    }
}
