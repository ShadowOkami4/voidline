import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.m3 as M3
import qs.widgets

// Devices (Starlight): everything you plug in or pair, at a glance. On top
// what is connected now as large tiles, with its battery; below one section
// per kind: Bluetooth, phone, drives, and printing, drawing and the Stream
// Deck as rows. Each leads to its own tab with all the details.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860

    Component.onCompleted: { Bt.pageOpen = visible; Phone.watching = true; Phone.refresh(); Tablet.refresh(); StreamDeck.refresh() }
    onVisibleChanged: Bt.pageOpen = visible
    Component.onDestruction: { Bt.pageOpen = false; Phone.watching = false }

    // ---- what is connected now ----------------------------------------------------------
    // Bluetooth devices, wireless devices UPower knows (mice, keyboards,
    // controllers), and the phone. A device in both lists shows once.
    function btIcon(d) {
        const i = d?.icon || ""
        return /headset|headphone|audio/.test(i) ? "headphones" : /mouse/.test(i) ? "mouse" : /keyboard/.test(i) ? "keyboard"
            : /phone/.test(i) ? "smartphone" : /joystick|gaming/.test(i) ? "sports_esports" : "bluetooth"
    }
    function upIcon(t) {
        return t === UPowerDeviceType.Mouse ? "mouse" : t === UPowerDeviceType.Keyboard ? "keyboard"
            : t === UPowerDeviceType.GamingInput ? "sports_esports" : t === UPowerDeviceType.Headset || t === UPowerDeviceType.Headphones ? "headphones"
            : t === UPowerDeviceType.Tablet ? "stylus" : "battery_full"
    }
    function upKind(t) {
        return t === UPowerDeviceType.Mouse ? Lang.t("Mouse") : t === UPowerDeviceType.Keyboard ? Lang.t("Keyboard")
            : t === UPowerDeviceType.GamingInput ? Lang.t("Controller") : t === UPowerDeviceType.Headset || t === UPowerDeviceType.Headphones ? Lang.t("Headphones")
            : Lang.t("Wireless device")
    }
    readonly property var now: {
        const out = [], names = []
        for (const d of Bt.mine.filter(d => d.connected)) {
            names.push((d.name || "").toLowerCase())
            out.push({ name: d.name, kind: Lang.t("Bluetooth"), icon: btIcon(d), pct: d.batteryAvailable ? Math.round(d.battery * 100) : -1, page: "bluetooth" })
        }
        for (const d of UPower.devices.values) {
            if (!d.isPresent || d.isLaptopBattery || d.powerSupply || d.type === UPowerDeviceType.LinePower || d.type === UPowerDeviceType.Ups || d.type === UPowerDeviceType.Battery) continue
            const n = d.model || upKind(d.type)
            if (names.includes(n.toLowerCase())) continue
            names.push(n.toLowerCase())
            out.push({ name: n, kind: upKind(d.type) + " · " + Lang.t("wireless"), icon: upIcon(d.type), pct: Math.round(d.percentage * 100), page: "" })
        }
        for (const p of Phone.connected)
            out.push({ name: p.name, kind: Lang.t("Phone · KDE Connect"), icon: "smartphone", pct: p.charge >= 0 ? p.charge : -1, page: "phone" })
        for (const t of Tablet.tablets)
            out.push({ name: t.name, kind: Lang.t("Drawing tablet"), icon: "stylus", pct: -1, page: "tablet" })
        for (const s of StreamDeck.decks)
            out.push({ name: s.name, kind: "Stream Deck", icon: "grid_view", pct: -1, page: "streamdeck" })
        return out
    }

    // ---- drives -------------------------------------------------------------------------
    property var drives: []
    Process {
        running: true
        command: ["findmnt", "-D", "-b", "-r", "-n", "-o", "TARGET,SIZE,USED,LABEL", "-t", "ext4,btrfs,xfs,ntfs3,ntfs,fuseblk,f2fs,exfat"]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = [], out = []
                const un = s => s.replace(/\\x([0-9a-f]{2})/gi, (m, h) => String.fromCharCode(parseInt(h, 16)))
                for (const line of text.split("\n")) {
                    const f = line.split(" ")
                    if (f.length < 3 || !(Number(f[1]) > 0)) continue
                    const path = un(f[0])
                    if (/^\/(boot|efi)/.test(path) || seen.includes(path)) continue
                    seen.push(path)
                    out.push({ path: path, size: Number(f[1]), used: Number(f[2]),
                               name: path === "/" ? Lang.t("System") : un(f[3] || "") || path.split("/").pop() })
                }
                page.drives = out.slice(0, 5)
            }
        }
    }
    Component { id: addPrinter; M3.Button { variant: "tonal"; text: Lang.t("Add"); onClicked: Shell.openSettings("printers") } }
    function gb(b) { return b >= 1e12 ? (b / 1e12).toFixed(1) + " TB" : Math.round(b / 1e9) + " GB" }

    // ---- printers: just the count, the Printers tab does the rest ----------------------
    property int printerCount: -1
    Process {
        running: true
        environment: ({ LC_ALL: "C" })
        command: ["sh", "-c", "command -v lpstat >/dev/null || { echo -1; exit; }; lpstat -e 2>/dev/null | wc -l"]
        stdout: StdioCollector { onStreamFinished: page.printerCount = parseInt(text) }
    }

    // ---- connected now ----
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            M3.Txt { Layout.fillWidth: true; role: "headlineSmall"; text: Lang.t("Connected now") }
            M3.Button { icon: "add"; text: Lang.t("Add a device"); onClicked: Shell.openSettings("bluetooth") }
        }
        Rectangle {
            visible: page.now.length === 0
            Layout.fillWidth: true
            implicitHeight: 72
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerLow
            border.width: 1; border.color: M3.Md.outlineVariant
            M3.Txt { anchors.centerIn: parent; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; text: Lang.t("Nothing is connected right now.") }
        }
        GridLayout {
            id: tiles
            visible: page.now.length > 0
            Layout.fillWidth: true
            columns: page.wide ? 4 : 2
            columnSpacing: 12; rowSpacing: 12
            Repeater {
                model: page.now
                M3.Interactive {
                    id: t
                    required property var modelData
                    required property int index
                    readonly property bool low: modelData.pct >= 0 && modelData.pct <= 15
                    readonly property bool lead: index === 0
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 176
                    restRadius: lead ? M3.Md.cornerXXL : M3.Md.cornerXL
                    pressedRadius: M3.Md.cornerL
                    interactive: modelData.page !== ""
                    color: low ? M3.Md.errorContainer : lead ? M3.Md.primaryContainer : M3.Md.surfaceContainer
                    ink: low ? M3.Md.errorContainerInk : lead ? M3.Md.primaryContainerInk : M3.Md.surfaceInk
                    onClicked: if (modelData.page) Shell.openSettings(modelData.page)
                    Blob {
                        x: 20; y: 20; size: 52; lobes: [9, 8, 5, 4][t.index % 4]
                        fill: t.low ? M3.Md.error : t.lead ? M3.Md.primary : M3.Md.accent(t.index % 6)
                        M3.Icon { anchors.centerIn: parent; size: 26; name: t.modelData.icon; filled: true
                            color: t.low ? M3.Md.errorInk : t.lead ? M3.Md.primaryInk : M3.Md.accentInk(t.index % 6) }
                    }
                    M3.Txt {
                        visible: t.modelData.pct >= 0
                        anchors { right: parent.right; top: parent.top; margins: 20 }
                        role: "titleLarge"; emphasized: true; text: t.modelData.pct + " %"; color: t.ink
                    }
                    Column {
                        x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 18
                        width: parent.width - 40
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleMedium"; emphasized: true; text: t.modelData.name; color: t.ink }
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodySmall"; color: t.ink; opacity: 0.8
                            text: t.low ? Lang.t("Almost empty – charge soon") : t.modelData.kind }
                    }
                }
            }
        }
    }

    GridLayout {
        id: g
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 32

        // ---- Bluetooth ----
        ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section {
                Layout.fillWidth: true
                title: "Bluetooth"
                M3.Switch { visible: Bt.available; checked: Bt.on; onToggled: Bt.setOn(!Bt.on) }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                visible: Bt.on && Bt.mine.length > 0
                Repeater {
                    model: Bt.mine
                    M3.ListItem {
                        required property var modelData
                        width: parent?.width ?? 0
                        icon: page.btIcon(modelData); accent: 0; lobes: 9
                        headline: modelData.name
                        supporting: (modelData.state === BluetoothDeviceState.Connecting ? Lang.t("Connecting…")
                            : modelData.state === BluetoothDeviceState.Disconnecting ? Lang.t("Disconnecting…")
                            : modelData.connected ? Lang.t("Connected") : Lang.t("Not connected"))
                            + (modelData.connected && modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + " %" : "")
                        trailing: Component {
                            M3.Button {
                                variant: modelData.connected ? "text" : "tonal"
                                text: modelData.connected ? Lang.t("Disconnect") : Lang.t("Connect")
                                onClicked: Bt.perform(modelData, modelData.connected ? "disconnect" : "connect")
                            }
                        }
                    }
                }
            }
            M3.Interactive {
                visible: Bt.available
                Layout.fillWidth: true
                implicitHeight: 64
                restRadius: M3.Md.cornerL
                color: M3.Md.surfaceContainerLow
                ink: M3.Md.surfaceInk
                onClicked: Shell.openSettings("bluetooth")
                Rectangle { anchors.fill: parent; radius: parent.restRadius; color: "transparent"; border.width: 1; border.color: M3.Md.outlineVariant }
                Row {
                    x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                    width: parent.width - 32
                    // Searching: three dots that breathe.
                    Row {
                        visible: Bt.on
                        spacing: 4; anchors.verticalCenter: parent.verticalCenter
                        Repeater {
                            model: 3
                            Rectangle {
                                required property int index
                                width: 8; height: 8; radius: 4; color: M3.Md.primary
                                SequentialAnimation on opacity {
                                    running: Bt.on && page.visible && !Config.reduceMotion; loops: Animation.Infinite
                                    PauseAnimation { duration: index * 160 }
                                    NumberAnimation { to: 0.2; duration: 420 }
                                    NumberAnimation { to: 1; duration: 420 }
                                }
                            }
                        }
                    }
                    M3.Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 60
                        elide: Text.ElideRight
                        role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                        text: !Bt.on ? Lang.t("Bluetooth is off.")
                            : Bt.nearby.length > 0 ? Lang.t("%1 nearby – open to pair", Bt.nearby.length)
                            : Lang.t("Looking nearby – put headphones into pairing mode")
                    }
                }
            }
            M3.Txt {
                visible: !Bt.available
                Layout.fillWidth: true; wrapMode: Text.Wrap
                role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                text: Bt.message || Lang.t("No Bluetooth adapter found.")
            }
        }

        // ---- phone ----
        ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Phone") }
            M3.Interactive {
                Layout.fillWidth: true
                implicitHeight: ph.implicitHeight + 40
                restRadius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                ink: M3.Md.surfaceInk
                onClicked: Shell.openSettings("phone")
                readonly property var p: Phone.main
                ColumnLayout {
                    id: ph
                    x: 20; y: 20; width: parent.width - 40
                    spacing: 12
                    RowLayout {
                        spacing: 12
                        Blob {
                            size: 48; lobes: 5; fill: M3.Md.tertiaryContainer
                            M3.Icon { anchors.centerIn: parent; name: "smartphone"; filled: true; color: M3.Md.tertiaryContainerInk }
                        }
                        ColumnLayout {
                            spacing: 0
                            Layout.fillWidth: true
                            M3.Txt {
                                Layout.fillWidth: true; elide: Text.ElideRight; role: "titleMedium"
                                text: !Phone.installed && Phone.read ? Lang.t("KDE Connect is not installed")
                                    : Phone.main ? Phone.main.name
                                    : Phone.nearby.length > 0 ? Lang.t("A phone is nearby")
                                    : Lang.t("No phone yet")
                            }
                            M3.Txt {
                                Layout.fillWidth: true; elide: Text.ElideRight; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                                text: Phone.main ? (Phone.main.reachable ? Lang.t("Connected") + (Phone.main.charge >= 0 ? " · " + Lang.t("%1 % battery", Phone.main.charge) : "") : Lang.t("Paired · not in reach"))
                                    : Lang.t("Through KDE Connect, on the same Wi-Fi")
                            }
                        }
                    }
                    M3.Txt {
                        visible: !Phone.main || !Phone.main.reachable
                        role: "labelLarge"; color: M3.Md.surfaceVariantInk
                        text: Lang.t("Once paired, your phone can:")
                    }
                    Flow {
                        visible: !Phone.main || !Phone.main.reachable
                        Layout.fillWidth: true; spacing: 8
                        Repeater {
                            model: [{ i: "notifications", t: Lang.t("Show notifications") }, { i: "content_paste", t: Lang.t("Share the clipboard") },
                                    { i: "upload_file", t: Lang.t("Send files") }, { i: "ring_volume", t: Lang.t("Ring") }, { i: "battery_5_bar", t: Lang.t("Show its battery") }]
                            M3.Chip { required property var modelData; icon: modelData.i; text: modelData.t; selected: true }
                        }
                    }
                    // Once connected, the actions themselves.
                    Flow {
                        visible: !!Phone.main && Phone.main.reachable
                        Layout.fillWidth: true; spacing: 8
                        M3.Button { variant: "tonal"; icon: "ring_volume"; text: Lang.t("Ring it"); onClicked: Phone.ring(Phone.main.id) }
                        M3.Button { variant: "tonal"; icon: "content_paste"; text: Lang.t("Send clipboard"); onClicked: Phone.sendClipboard(Phone.main.id) }
                        M3.Button { variant: "text"; icon: "open_in_new"; text: Lang.t("Files and more"); onClicked: Phone.openApp() }
                    }
                }
            }
        }

        // ---- drives ----
        ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Drives") }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: page.drives
                    M3.Interactive {
                        id: dr
                        required property var modelData
                        required property int index
                        readonly property real share: modelData.used / modelData.size
                        readonly property bool full: share > 0.9
                        readonly property real outer: M3.Md.cornerL
                        Layout.fillWidth: true
                        implicitHeight: 84
                        restRadius: M3.Md.cornerXS
                        topLeftRadius: index === 0 ? outer : M3.Md.cornerXS; topRightRadius: topLeftRadius
                        bottomLeftRadius: index === page.drives.length - 1 ? outer : M3.Md.cornerXS; bottomRightRadius: bottomLeftRadius
                        color: M3.Md.surfaceContainer
                        ink: M3.Md.surfaceInk
                        onClicked: Apps.openUrl("file://" + modelData.path)
                        Blob {
                            x: 16; y: 16; size: 40; lobes: [4, 8, 5, 9, 0][dr.index % 5]
                            fill: dr.full ? M3.Md.errorContainer : M3.Md.accent(dr.index + 2)
                            M3.Icon { anchors.centerIn: parent; size: 20; filled: true
                                name: dr.modelData.path === "/" ? "hard_drive" : /game|spiel/i.test(dr.modelData.name) ? "sports_esports" : "folder"
                                color: dr.full ? M3.Md.errorContainerInk : M3.Md.accentInk(dr.index + 2) }
                        }
                        M3.Txt { x: 72; y: 14; width: parent.width - 240; elide: Text.ElideRight; role: "bodyLarge"; text: dr.modelData.name }
                        M3.Txt {
                            anchors { right: parent.right; rightMargin: 16 } y: 14
                            role: "labelLarge"; color: dr.full ? M3.Md.error : M3.Md.surfaceVariantInk
                            text: Lang.t("%1 free", page.gb(dr.modelData.size - dr.modelData.used)) + (dr.full ? " · " + Lang.t("almost full") : "")
                        }
                        Item {
                            x: 72; y: 46; width: parent.width - 88; height: 10
                            Rectangle { width: parent.width * dr.share; height: 10; radius: 5; color: dr.full ? M3.Md.error : M3.Md.primary }
                            Rectangle { x: parent.width * dr.share + 3; width: Math.max(0, parent.width - x); height: 10; radius: 5; color: M3.Md.surfaceContainerHighest }
                        }
                        M3.Txt { x: 72; y: 60; width: parent.width - 88; elide: Text.ElideMiddle; role: "labelSmall"; color: M3.Md.surfaceVariantInk
                            text: Lang.t("%1 of %2", page.gb(dr.modelData.used), page.gb(dr.modelData.size)) + " · " + dr.modelData.path }
                    }
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "usb"; accent: 1; lobes: 9
                    headline: Lang.t("Make drives ready by themselves")
                    supporting: Lang.t("A USB stick or SD card is ready as soon as you plug it in")
                    toggle: true; checked: Config.automount
                    onClicked: Config.automount = !Config.automount
                }
                M3.ListItem {
                    icon: "hard_drive"; accent: 2; lobes: 5
                    headline: Lang.t("All drives")
                    supporting: Lang.t("Mount, eject, mount at startup")
                    chevron: true
                    onClicked: Shell.openSettings("drives")
                }
            }
        }

        // ---- the rest, small until it is needed ----
        ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Printing, drawing, controlling") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "print"; accent: 4; lobes: 8
                    headline: Lang.t("Printers and scanners")
                    supporting: page.printerCount < 0 ? Lang.t("Printing is not installed")
                        : page.printerCount === 0 ? Lang.t("None set up")
                        : page.printerCount === 1 ? Lang.t("1 printer") : Lang.t("%1 printers", page.printerCount)
                    chevron: page.printerCount > 0
                    onClicked: Shell.openSettings("printers")
                    trailing: page.printerCount > 0 ? null : addPrinter
                }
                M3.ListItem {
                    icon: "stylus"; accent: 2; lobes: 5
                    headline: Lang.t("Drawing tablet")
                    supporting: Tablet.tablets.length > 0 ? Tablet.tablets.map(t => t.name).join(", ") + " · OpenTabletDriver"
                        : Tablet.installed ? Lang.t("None connected") : Lang.t("Pen, screen, OpenTabletDriver")
                    chevron: true
                    onClicked: Shell.openSettings("tablet")
                }
                M3.ListItem {
                    icon: "grid_view"; accent: 0; lobes: 4
                    headline: "Stream Deck"
                    supporting: StreamDeck.decks.length > 0 ? StreamDeck.decks.map(d => d.name).join(", ") + " · StreamController"
                        : Lang.t("None connected")
                    chevron: true
                    onClicked: Shell.openSettings("streamdeck")
                }
                M3.ListItem {
                    icon: "keyboard"; accent: 3; lobes: 9
                    headline: Lang.t("Keyboard and mouse")
                    supporting: Lang.t("Layout, pointer, shortcuts")
                    chevron: true
                    onClicked: Shell.openSettings("shortcuts")
                }
            }
            M3.Txt {
                Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16
                wrapMode: Text.Wrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                text: Lang.t("Tablet and Stream Deck each have their own page with all settings.")
            }
        }
    }
}
