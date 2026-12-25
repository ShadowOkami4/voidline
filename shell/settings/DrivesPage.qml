import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Disk space, and USB sticks, SD cards and external disks: open, mount, eject.
// Each drive is a row with its free space on the right and a split bar for
// what is used (red past 90 %), as in the settings prototype.
// Mounting goes through udisks, the same service file managers use, so no
// password is needed for removable drives.
ColumnLayout {
    id: page
    spacing: 24

    // [{ dev, label, size, fs, mount, used, total, percent, removable, drive }]
    property var volumes: []
    readonly property var fixed: volumes.filter(v => !v.removable && v.mount.length > 0)
    readonly property var unmountedFixed: volumes.filter(v => !v.removable && v.mount.length === 0)
    readonly property var removable: volumes.filter(v => v.removable)
    property var permanentUuids: []
    property string problem: ""
    property string notice: ""
    property string actionDevice: ""

    function suggestedMount(v) {
        const source = (v.label || v.dev.split("/").pop()).toLowerCase()
        const slug = source.replace(/[^a-z0-9._-]+/g, "-").replace(/^[.-]+|[.-]+$/g, "") || "drive"
        const name = slug.slice(0, 40)
        const duplicate = volumes.some(other => other.dev !== v.dev
            && (other.label || other.dev.split("/").pop()).toLowerCase()
                .replace(/[^a-z0-9._-]+/g, "-").replace(/^[.-]+|[.-]+$/g, "").slice(0, 40) === name)
        return "/mnt/voidline/" + name + (duplicate ? "-" + v.dev.split("/").pop() : "")
    }
    function validMountPath(path) {
        const match = String(path).match(/^\/mnt\/voidline\/([A-Za-z0-9._-]{1,60})$/)
        return match && match[1] !== "." && match[1] !== ".." ? match[1] : ""
    }
    function persist(v, path) {
        const slug = validMountPath(path)
        if (!slug || !v.uuid || startupProcess.running) return
        problem = ""
        notice = ""
        startupProcess.command = ["pkexec", "sh", Quickshell.shellDir + "/mount-permanent-drive.sh", v.uuid, slug]
        startupProcess.running = true
    }
    function removeStartup(v) {
        if (!v.uuid || startupProcess.running) return
        problem = ""
        notice = ""
        startupProcess.command = ["pkexec", "sh", Quickshell.shellDir + "/mount-permanent-drive.sh", "remove", v.uuid]
        startupProcess.running = true
    }

    function refresh() { permanentScan.running = true }
    function run(args) {
        problem = ""
        actionDevice = args.includes("-b") ? args[args.indexOf("-b") + 1] : ""
        action.command = ["udisksctl"].concat(args)
        action.running = true
    }

    Process {
        id: permanentScan
        running: true
        command: ["findmnt", "-rn", "--fstab", "-o", "UUID"]
        stdout: StdioCollector {
            onStreamFinished: {
                page.permanentUuids = text.split("\n").map(x => x.trim().toLowerCase()).filter(x => x.length > 0)
                scan.running = true
            }
        }
    }
    Process {
        id: scan
        command: ["lsblk", "-J", "-b", "-o", "NAME,PATH,LABEL,SIZE,TYPE,MOUNTPOINTS,RM,HOTPLUG,FSTYPE,TRAN,FSUSED,FSSIZE,PKNAME,UUID,PARTTYPE"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                const efi = "c12a7328-f81f-11d2-ba4b-00a0c93ec93b"
                const recovery = "de94bba4-06d1-4d40-a16a-bfd50179d6ac"
                const basic = "ebd0a0a2-b9e5-4433-87c0-68b6b72699c7"
                const partitionType = n => String(n.parttype || "").toLowerCase()
                const walk = (node, parent, windowsSystem) => {
                    const children = node.children || []
                    if (node.type === "disk") {
                        const candidates = children.filter(n => partitionType(n) === basic
                            && ["ntfs", "BitLocker"].includes(n.fstype))
                        // Basic data alone also describes ordinary NTFS data disks.
                        // Only infer a Windows system volume when the layout is unambiguous.
                        windowsSystem = candidates.length === 1
                            && children.some(n => partitionType(n) === efi)
                            && children.some(n => partitionType(n) === recovery) ? candidates[0].path : ""
                    }
                    const removable = !!(node.rm || node.hotplug || node.tran === "usb" || (parent && parent.removable))
                    const mounts = Array.isArray(node.mountpoints) ? node.mountpoints.filter(Boolean) : []
                    const mount = mounts[0] || node.mountpoint || ""
                    const real = node.path !== windowsSystem && partitionType(node) !== recovery && partitionType(node) !== efi
                        && node.fstype && node.fstype !== "swap" && node.fstype !== "crypto_LUKS"
                        && !mount.startsWith("[") && mount !== "/boot" && mount !== "/efi"
                    if (real && (node.type === "part" || node.type === "disk" || node.type === "crypt" || node.type === "lvm")) {
                        const total = parseInt(node.fssize) || 0, used = parseInt(node.fsused) || 0
                        const uuid = String(node.uuid || "")
                        out.push({
                            dev: node.path, uuid: uuid, label: node.label || "", size: parseInt(node.size) || 0, fs: node.fstype, mount: mount,
                            used: used, total: total, percent: total > 0 ? used / total : 0, removable: removable,
                            drive: parent && parent.path ? parent.path : node.path
                        })
                    }
                    for (const c of children) walk(c, { removable: removable, path: node.type === "disk" ? node.path : (parent ? parent.path : node.path) }, windowsSystem)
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
            page.actionDevice = ""
            page.refresh()
        }
    }
    Process {
        id: startupProcess
        stderr: StdioCollector { id: permanentErrors }
        stdout: StdioCollector { id: permanentOutput }
        onExited: code => {
            if (code === 126 || code === 127) page.problem = Lang.t("Cancelled: the password was not given.")
            else if (code !== 0) page.problem = permanentErrors.text.trim().split("\n").pop() || Lang.t("Could not save this startup mount.")
            else page.notice = permanentOutput.text.trim() || Lang.t("Drive will mount at startup.")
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

    readonly property var system: fixed.find(v => v.mount === "/") ?? null

    // A row in a group that is not a plain list item: corners from its place.
    component Row2: Rectangle {
        property bool first: false
        property bool last: false
        width: parent?.width ?? 0
        topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS; topRightRadius: topLeftRadius
        bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS; bottomRightRadius: bottomLeftRadius
        color: M3.Md.surfaceContainer
    }
    // The used share as a split bar: used, a gap, then the rest.
    component Usage: Item {
        property real share: 0
        readonly property bool full: share > 0.9
        height: 10
        Rectangle { width: Math.max(height, parent.width * parent.share); height: 10; radius: 5; color: parent.full ? M3.Md.error : M3.Md.primary }
        Rectangle { x: Math.min(parent.width - 10, parent.width * parent.share + 3); width: parent.width - x; height: 10; radius: 5; color: M3.Md.surfaceContainerHighest }
    }
    // Where a drive should mount at startup, and the button that saves it.
    component Target: RowLayout {
        id: tg
        property string value: ""
        property bool canSave: true
        property string label: Lang.t("Mount at startup")
        signal edited(string text)
        signal save()
        spacing: 8
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 40
            radius: field.activeFocus ? M3.Md.cornerS : M3.Md.cornerM
            color: M3.Md.surfaceContainerHigh
            border.width: field.activeFocus ? 2 : 0
            border.color: M3.Md.primary
            TextInput {
                id: field
                anchors.fill: parent
                anchors.leftMargin: 14; anchors.rightMargin: 14
                verticalAlignment: TextInput.AlignVCenter
                text: tg.value
                color: M3.Md.surfaceInk
                selectionColor: M3.Md.primaryContainer
                font.family: Theme.font
                font.pixelSize: Theme.textLabel + 1
                selectByMouse: true
                clip: true
                onTextEdited: tg.edited(text)
            }
        }
        M3.Button {
            variant: "tonal"
            icon: "schedule"
            text: startupProcess.running ? Lang.t("Working…") : tg.label
            interactive: tg.canSave && !startupProcess.running
            opacity: interactive ? 1 : 0.5
            onClicked: tg.save()
        }
    }

    M3.Hero {
        Layout.fillWidth: true
        icon: "hard_drive"
        label: Lang.t("Storage & drives")
        big: page.system ? Lang.t("%1 free", Format.bytes(page.system.total - page.system.used)) : Lang.t("Your drives")
        text: (page.system ? Lang.t("On the system drive, of %1.", Format.bytes(page.system.total)) + " " : "")
            + (page.unmountedFixed.length > 0 ? Lang.t("Mount an internal drive to open its files.") : Lang.t("Manage internal drives and removable storage."))
        sideWidth: 0.45
        slotHeight: 128
        Grid {
            anchors.fill: parent
            columns: 2; spacing: 8
            Repeater {
                model: [
                    { i: "folder_open", l: Lang.t("Mounted"), v: String(page.fixed.length) },
                    { i: "add_circle", l: Lang.t("Ready to mount"), v: String(page.unmountedFixed.length) },
                    { i: "usb", l: Lang.t("Removable"), v: String(page.removable.length) }
                ]
                Rectangle {
                    required property var modelData
                    width: (parent.width - 8) / 2; height: 60
                    radius: M3.Md.cornerL
                    color: M3.Md.alpha(M3.Md.primaryContainerInk, 0.12)
                    M3.Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: modelData.i; size: 20; color: M3.Md.primaryContainerInk }
                    Column {
                        x: 42; width: parent.width - 54; anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { width: parent.width; role: "labelSmall"; text: modelData.l; color: M3.Md.primaryContainerInk; opacity: 0.8 }
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleMedium"; emphasized: true; text: modelData.v; color: M3.Md.primaryContainerInk }
                    }
                }
            }
            M3.Button {
                width: (parent.width - 8) / 2; height: 60
                variant: "tonal"
                icon: "refresh"; text: Lang.t("Refresh")
                onClicked: { page.refresh(); page.measure() }
            }
        }
    }

    Rectangle {
        visible: page.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: issue.implicitHeight + 32
        radius: M3.Md.cornerL
        color: M3.Md.errorContainer
        M3.Txt { id: issue; x: 20; y: 16; width: parent.width - 40; role: "bodyMedium"; wrapMode: Text.WordWrap; text: page.problem; color: M3.Md.errorContainerInk }
    }
    Rectangle {
        visible: page.notice.length > 0
        Layout.fillWidth: true
        implicitHeight: noticeText.implicitHeight + 28
        radius: M3.Md.cornerL
        color: M3.Md.primaryContainer
        M3.Txt { id: noticeText; x: 16; y: 14; width: parent.width - 32; role: "bodyMedium"; wrapMode: Text.WordWrap; text: page.notice; color: M3.Md.primaryContainerInk }
    }

    // ---- mounted internal drives ----
    M3.ListGroup {
        Layout.fillWidth: true
        title: Lang.t("Mounted internal drives")
        Repeater {
            model: page.fixed
            Row2 {
                id: disk
                required property var modelData
                required property int index
                property string mountTarget: page.suggestedMount(modelData)
                readonly property bool permanent: page.permanentUuids.includes(String(modelData.uuid || "").toLowerCase())
                readonly property bool full: modelData.percent > 0.9
                readonly property bool canTarget: modelData.mount !== "/" && !permanent
                readonly property bool canUnstart: permanent && modelData.mount.startsWith("/mnt/voidline/")
                implicitHeight: 92 + (canTarget || canUnstart ? 52 : 0)
                M3.Interactive {
                    anchors.fill: parent
                    color: "transparent"
                    restRadius: 0
                    tip: Lang.t("Open")
                    onClicked: Apps.openUrl("file://" + disk.modelData.mount)
                }
                Blob {
                    x: 16; y: 18; size: 40
                    lobes: [4, 8, 5, 0][disk.index % 4]
                    fill: disk.full ? M3.Md.errorContainer : M3.Md.accent(disk.index + 2)
                    M3.Icon { anchors.centerIn: parent; name: disk.modelData.mount === "/" ? "hard_drive" : "folder_open"; size: 20; filled: true; color: disk.full ? M3.Md.errorContainerInk : M3.Md.accentInk(disk.index + 2) }
                }
                M3.Txt { x: 72; y: 16; width: parent.width - 72 - freeText.implicitWidth - 64; role: "bodyLarge"; text: disk.modelData.mount === "/" ? "System" : (disk.modelData.label || disk.modelData.mount.split("/").pop()) }
                M3.Txt {
                    id: freeText
                    anchors.right: eject.visible ? eject.left : parent.right
                    anchors.rightMargin: eject.visible ? 8 : 16
                    y: 16
                    role: "labelLarge"
                    color: disk.full ? M3.Md.error : M3.Md.surfaceVariantInk
                    text: Lang.t("%1 free", Format.bytes(disk.modelData.total - disk.modelData.used)) + (disk.full ? " · " + Lang.t("almost full") : "")
                }
                M3.IconButton {
                    id: eject
                    visible: disk.canTarget
                    anchors.right: parent.right; anchors.rightMargin: 12
                    y: 8
                    icon: "eject"
                    tip: Lang.t("Unmount")
                    interactive: !action.running && !startupProcess.running
                    onClicked: page.run(["unmount", "-b", disk.modelData.dev])
                }
                Usage { x: 72; y: 50; width: parent.width - 88; share: disk.modelData.percent }
                M3.Txt {
                    x: 72; y: 64; width: parent.width - 88
                    role: "labelSmall"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("%1 of %2", Format.bytes(disk.modelData.used), Format.bytes(disk.modelData.total)) + " · " + disk.modelData.mount
                        + (disk.permanent ? " · " + Lang.t("Mounts at startup") : "")
                }
                Target {
                    visible: disk.canTarget
                    x: 72; y: 92; width: parent.width - 88
                    value: disk.mountTarget
                    canSave: page.validMountPath(disk.mountTarget).length > 0
                    onEdited: t => disk.mountTarget = t
                    onSave: page.persist(disk.modelData, disk.mountTarget)
                }
                M3.Button {
                    visible: disk.canUnstart
                    x: 72; y: 92
                    variant: "text"
                    icon: "event_busy"
                    text: startupProcess.running ? Lang.t("Working…") : Lang.t("Remove startup mount")
                    interactive: !startupProcess.running
                    onClicked: page.removeStartup(disk.modelData)
                }
            }
        }
    }

    // ---- available to mount ----
    M3.ListGroup {
        Layout.fillWidth: true
        title: Lang.t("Available to mount")
        Repeater {
            model: page.unmountedFixed
            Row2 {
                id: internalDrive
                required property var modelData
                required property int index
                property string mountTarget: page.suggestedMount(modelData)
                readonly property bool permanent: page.permanentUuids.includes(String(modelData.uuid || "").toLowerCase())
                implicitHeight: 76 + (permanent ? 0 : 52)
                Blob {
                    x: 16; y: 18; size: 40
                    lobes: [8, 4, 0, 5][internalDrive.index % 4]
                    fill: M3.Md.accent(internalDrive.index + 1)
                    M3.Icon { anchors.centerIn: parent; name: "hard_drive"; size: 20; filled: true; color: M3.Md.accentInk(internalDrive.index + 1) }
                }
                Column {
                    x: 72; y: 16; width: parent.width - 72 - mountNow.width - 32
                    M3.Txt { width: parent.width; role: "bodyLarge"; text: internalDrive.modelData.label || Format.bytes(internalDrive.modelData.size) + Lang.t(" internal drive") }
                    M3.Txt { width: parent.width; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                        text: internalDrive.modelData.fs.toUpperCase() + " · " + Format.bytes(internalDrive.modelData.size)
                            + (internalDrive.permanent ? Lang.t(" · Mounts at startup") : Lang.t(" · Not mounted")) }
                }
                M3.Button {
                    id: mountNow
                    anchors.right: parent.right; anchors.rightMargin: 16
                    y: 18
                    icon: "folder_open"
                    text: page.actionDevice === internalDrive.modelData.dev ? Lang.t("Mounting…") : Lang.t("Mount now")
                    interactive: !action.running && internalDrive.modelData.dev.length > 0
                    onClicked: page.run(["mount", "-b", internalDrive.modelData.dev])
                }
                Target {
                    visible: !internalDrive.permanent
                    x: 72; y: 76; width: parent.width - 88
                    value: internalDrive.mountTarget
                    canSave: page.validMountPath(internalDrive.mountTarget).length > 0 && internalDrive.modelData.uuid.length > 0
                    onEdited: t => internalDrive.mountTarget = t
                    onSave: page.persist(internalDrive.modelData, internalDrive.mountTarget)
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            visible: page.unmountedFixed.length === 0
            icon: "check_circle"; accent: 2; lobes: 8
            headline: Lang.t("All internal drives are mounted")
            supporting: Lang.t("New internal volumes with supported filesystems will appear here.")
        }
    }

    // ---- removable ----
    M3.ListGroup {
        Layout.fillWidth: true
        title: Lang.t("Removable drives")
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "usb"; accent: 1; lobes: 8
            headline: Lang.t("Make drives ready by themselves")
            supporting: Lang.t("A USB stick or SD card is ready as soon as you plug it in, and a notification offers to open it.")
            toggle: true; checked: Config.automount
            onClicked: Config.automount = !Config.automount
        }
        Repeater {
            model: page.removable
            M3.ListItem {
                id: stick
                required property var modelData
                required property int index
                readonly property bool mounted: modelData.mount.length > 0
                width: parent?.width ?? 0
                icon: "usb"; accent: index + 2; lobes: [0, 5, 8, 4][index % 4]
                headline: modelData.label || (Format.bytes(modelData.size) + Lang.t(" drive"))
                supporting: mounted ? Format.bytes(modelData.total - modelData.used) + Lang.t(" free of ") + Format.bytes(modelData.total)
                    : Format.bytes(modelData.size) + Lang.t("  ·  not opened yet")
                interactive: mounted
                onClicked: Apps.openUrl("file://" + modelData.mount)
                trailing: Component {
                    Row {
                        spacing: 4
                        M3.IconButton {
                            visible: !stick.mounted
                            icon: "folder_open"; variant: "tonal"
                            tip: Lang.t("Open")
                            onClicked: page.run(["mount", "-b", stick.modelData.dev])
                        }
                        M3.IconButton {
                            icon: "eject"; variant: "tonal"
                            tip: Lang.t("Eject")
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
        }
        M3.ListItem {
            width: parent?.width ?? 0
            visible: page.removable.length === 0
            icon: "usb_off"; accent: 2; lobes: 0
            headline: Lang.t("Nothing plugged in")
            supporting: Lang.t("USB sticks, SD cards and external disks show up here.")
        }
    }

    // ---- free up space ----
    M3.ListGroup {
        Layout.fillWidth: true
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
            M3.ListItem {
                id: chore
                required property var modelData
                required property int index
                // Flatpak cannot say how much it would free without asking it all.
                readonly property real bytes: modelData.key === "flatpak" ? 0 : (page.junk[modelData.key] || 0)
                readonly property bool sure: page.asking === modelData.key
                width: parent?.width ?? 0
                visible: page.measured && (!modelData.needs || page.junk[modelData.needs] === 1)
                    && (modelData.key === "flatpak" || bytes > (modelData.key === "journal" ? 220 * 1048576 : 1048576))
                icon: modelData.icon; accent: index + 1; lobes: [8, 4, 0, 5, 8][index]
                headline: modelData.title
                value: bytes > 0 ? Format.bytes(bytes) : ""
                supporting: modelData.text
                trailing: Component {
                    M3.Button {
                        variant: chore.sure ? "filled" : "tonal"
                        color: chore.sure ? M3.Md.error : M3.Md.secondaryContainer
                        content: chore.sure ? M3.Md.errorInk : M3.Md.secondaryContainerInk
                        interactive: page.cleaning.length === 0
                        opacity: page.cleaning.length > 0 && page.cleaning !== chore.modelData.key ? 0.5 : 1
                        text: page.cleaning === chore.modelData.key ? Lang.t("Working…") : (chore.sure ? Lang.t("Sure?") : chore.modelData.action)
                        onClicked: page.clean(chore.modelData.key)
                    }
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            visible: page.measured && (page.junk.cache || 0) > 0
            icon: "folder_special"; accent: 0; lobes: 4
            headline: Lang.t("App caches")
            value: Format.bytes(page.junk.cache || 0)
            supporting: Lang.t("Files apps keep to start faster. Look inside to see which app uses the most.")
            onClicked: Apps.openUrl("file://" + Quickshell.env("HOME") + "/.cache")
            trailing: Component { M3.Icon { name: "arrow_outward"; size: 22; color: M3.Md.surfaceVariantInk } }
        }
    }
}
