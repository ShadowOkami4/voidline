import Quickshell
import Quickshell.Networking
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.m3 as M3
import qs.widgets

// Network (Starlight). The connection in use as the hero, Wi-Fi as a list
// sorted by state and signal, and the rarer things (hotspot, VPN, hidden
// networks, cables) in a second column. Everything goes through
// NetworkManager. A saved password is read only to draw a QR code when
// you ask to share a network; it stays in memory just for that.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860

    readonly property bool available: Networking.backend !== NetworkBackendType.None
    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi) ?? null
    onWifiChanged: {
        if (wifi) wifi.scannerEnabled = true
        asking = null
        failed = ""
        again.stop()
        again.password = ""
    }
    readonly property var wired: devices.filter(d => d.type !== DeviceType.Wifi)
    // While a password is typed the order stands still: the list keeps
    // scanning, but rows do not jump under the pointer.
    property var frozen: null
    onAskingChanged: frozen = asking ? networks.map(n => n.name) : null
    readonly property var networks: wifi ? wifi.networks.values.slice().sort((a, b) => {
        if (frozen) {
            const ia = frozen.indexOf(a.name), ib = frozen.indexOf(b.name)
            return (ia < 0 ? 1e6 : ia) - (ib < 0 ? 1e6 : ib)
        }
        return (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)
    }) : []
    // Rows follow networks by name, so a new scan updates them instead of
    // building them again (which took the password field and its text away).
    function keyOf(n, i) { return (n.name || "?hidden") + "#" + networks.slice(0, i).filter(o => o.name === n.name).length }
    readonly property var networkKeys: networks.map((n, i) => keyOf(n, i))

    // Network waiting for a password, and the name whose last attempt failed.
    property var asking: null
    property string failed: ""

    // Joins with a password. A saved network keeps its old (wrong) password,
    // so it is forgotten first and joined fresh a moment later.
    function join(network, password) {
        failed = ""
        if (network.known) {
            again.name = network.name
            again.password = password
            network.forget()
            again.restart()
        } else network.connectWithPsk(password)
    }
    Timer {
        id: again
        property string name: ""
        property string password: ""
        interval: 900
        onTriggered: {
            const n = page.networks.find(x => x.name === name)
            if (n) n.connectWithPsk(password)
            else page.failed = name
            password = ""
        }
    }

    // Company and campus networks (WPA-Enterprise, eduroam) sign in with a user
    // name and a password through nmcli (PEAP with MSCHAPv2). The password
    // reaches nmcli through the environment and its input, never on a command
    // line that other programs could read.
    function company(network) {
        const s = network.security
        return s === WifiSecurityType.Wpa2Eap || s === WifiSecurityType.WpaEap || s === WifiSecurityType.Wpa3SuiteB192
    }
    property string companyBusy: ""
    function joinCompany(name, user, password) {
        failed = ""
        companyBusy = name
        eap.environment = { VL_SECRET: password }
        eap.command = ["sh", "-c", "nmcli connection delete id \"$1\" >/dev/null 2>&1; "
            + "nmcli connection add type wifi con-name \"$1\" ssid \"$1\" wifi-sec.key-mgmt wpa-eap 802-1x.eap peap "
            + "802-1x.phase2-auth mschapv2 802-1x.identity \"$2\" >/dev/null || exit 1; "
            + "printf '802-1x.identity:%s\\n802-1x.password:%s\\n' \"$2\" \"$VL_SECRET\" | nmcli --wait 30 connection up id \"$1\" passwd-file /dev/stdin "
            + "|| { nmcli connection delete id \"$1\" >/dev/null 2>&1; exit 1; }", "sh", name, user]
        eap.running = true
    }
    Process {
        id: eap
        onExited: code => {
            if (code !== 0) page.failed = page.companyBusy
            page.companyBusy = ""
            eap.environment = ({})
        }
    }

    // Scan only while this page is open.
    Component.onCompleted: if (wifi) wifi.scannerEnabled = true
    Component.onDestruction: { if (wifi) wifi.scannerEnabled = false; qr = null }

    function bars(strength) {
        return strength > 0.75 ? "signal_wifi_4_bar" : (strength > 0.5 ? "network_wifi_3_bar"
            : (strength > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar"))
    }

    // The connection the internet goes through: device, address, router,
    // kind, speed and its name in NetworkManager. Read every few seconds.
    property var link: ({})
    Timer { interval: 5000; running: true; repeat: true; onTriggered: linkRead.running = true }
    Connections {
        target: Networking
        ignoreUnknownSignals: true
        function onWifiEnabledChanged() { linkRead.running = true }
    }
    Process {
        id: linkRead
        running: true
        command: ["sh", "-c", "r=$(ip -4 route get 1.1.1.1 2>/dev/null | head -1); dev=$(echo \"$r\" | sed -n 's/.* dev \\([^ ]*\\).*/\\1/p'); [ -n \"$dev\" ] || exit 0; echo \"dev=$dev\"; echo \"ip=$(echo \"$r\" | sed -n 's/.* src \\([^ ]*\\).*/\\1/p')\"; echo \"gw=$(echo \"$r\" | sed -n 's/.* via \\([^ ]*\\).*/\\1/p')\"; [ -d /sys/class/net/$dev/wireless ] && echo kind=wifi || echo kind=wired; echo \"speed=$(cat /sys/class/net/$dev/speed 2>/dev/null)\"; ip -6 route get 2606:4700:4700::1111 >/dev/null 2>&1 && echo ip6=1; command -v nmcli >/dev/null && echo \"dns=$(nmcli -e no -g IP4.DNS,IP6.DNS device show $dev 2>/dev/null | tr '|' '\\n' | sed 's/ //g' | grep . | paste -sd, - | sed 's/,/, /g')\"; command -v nmcli >/dev/null && echo \"name=$(nmcli -t -f NAME,DEVICE connection show --active 2>/dev/null | grep \":$dev$\" | head -1 | sed 's/:[^:]*$//')\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i > 0) out[line.slice(0, i)] = line.slice(i + 1).trim()
                }
                page.link = out
            }
        }
    }
    readonly property bool online: !!link.dev
    readonly property string ipText: link.ip6 ? Lang.t("IPv4 and IPv6") : "IPv4"

    // Airplane mode: every radio (Wi-Fi, Bluetooth) blocked through rfkill.
    property bool airplane: false
    Process {
        id: radios
        running: true
        command: ["rfkill", "-J"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const list = JSON.parse(text).rfkilldevices || []
                    page.airplane = list.length > 0 && list.every(d => d.soft === "blocked")
                } catch (e) {}
            }
        }
    }
    Process { id: radioSet; onExited: radios.running = true }
    function setAirplane(on) { radioSet.command = ["rfkill", on ? "block" : "unblock", "all"]; radioSet.running = true }
    readonly property bool onWifi: link.kind === "wifi"
    readonly property var wifiNow: networks.find(n => n.connected) ?? null
    function speedText(mbit) {
        const n = Number(mbit)
        return n > 0 ? (n >= 1000 ? n / 1000 + " Gbit/s" : n + " Mbit/s") : ""
    }
    function signalText(strength) {
        return strength > 0.75 ? Lang.t("Excellent") : strength > 0.5 ? Lang.t("Good") : strength > 0.25 ? Lang.t("Fair") : Lang.t("Weak")
    }
    function cableName(dev) { return /^en.*u\d/.test(dev) ? Lang.t("Ethernet (USB adapter)") : Lang.t("Ethernet") }

    // Hotspot and VPN, through nmcli. The hotspot is the saved connection
    // "Hotspot"; on means an active Wi-Fi connection in access point mode.
    property var vpns: []           // [{ name, active }]
    property bool hotspotOn: false
    property bool hotspotSaved: false
    property string hotspotName: Quickshell.env("USER") + "-hotspot"
    property string hotspotNote: ""
    property string hotspotPass: ""
    property bool hotspotBusy: false
    function refreshExtras() { if (page.available && !extras.running) extras.running = true }
    onAvailableChanged: refreshExtras()
    Timer { interval: 6000; running: page.available && page.visible; repeat: true; onTriggered: page.refreshExtras() }
    Process {
        id: extras
        running: page.available
        command: ["sh", "-c", "nmcli -t -f NAME,TYPE,ACTIVE connection show; echo @@; "
            + "for u in $(nmcli -t -f UUID,TYPE connection show --active | sed -n 's/:802-11-wireless$//p'); do "
            + "printf '%s\\n' \"$(nmcli -e no -g 802-11-wireless.mode,802-11-wireless.ssid connection show \"$u\" | tr '\\n' '\\t')\"; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("@@\n")
                const vpns = []
                let saved = false
                for (const line of (parts[0] || "").split("\n")) {
                    const p = line.split(":")
                    if (p.length < 3) continue
                    const type = p[p.length - 2], active = p[p.length - 1] === "yes", name = p.slice(0, -2).join(":").replace(/\\:/g, ":")
                    if (type === "vpn" || type === "wireguard") vpns.push({ name: name, active: active })
                    if (name === "Hotspot") saved = true
                }
                let on = false
                for (const line of (parts[1] || "").split("\n")) {
                    const f = line.split("\t")
                    if (f[0] === "ap") { on = true; if (f[1]) page.hotspotName = f[1] }
                }
                page.vpns = vpns
                page.hotspotSaved = saved
                page.hotspotOn = on
            }
        }
    }
    Process {
        id: nm
        stderr: StdioCollector { id: nmErrors }
        onExited: code => {
            page.hotspotNote = code === 0 ? "" : (nmErrors.text.trim().split("\n").pop() || Lang.t("That did not work."))
            page.hotspotBusy = false
            nm.environment = ({})
            page.refreshExtras()
        }
    }
    function nmcli(args) { hotspotNote = ""; nm.command = ["nmcli"].concat(args); nm.running = true }
    // Starts the hotspot: the saved one as it is, or a new one when a new
    // password is typed. The password reaches nmcli on its input (the
    // connection editor), never on a command line.
    function startHotspot() {
        if (!page.wifi) return
        if (hotspotPass.length > 0 && hotspotPass.length < 8) { hotspotNote = Lang.t("Choose a password of at least 8 characters first."); return }
        if (!hotspotSaved && hotspotPass.length === 0) { hotspotNote = Lang.t("Choose a password of at least 8 characters first."); return }
        hotspotNote = ""
        hotspotBusy = true
        if (hotspotPass.length === 0) { nm.command = ["nmcli", "--wait", "25", "connection", "up", "id", "Hotspot"]; nm.running = true; return }
        nm.environment = { VL_SECRET: hotspotPass }
        nm.command = ["sh", "-c", "nmcli connection delete id Hotspot >/dev/null 2>&1; "
            + "nmcli connection add type wifi ifname \"$2\" con-name Hotspot autoconnect no ssid \"$1\" 802-11-wireless.mode ap 802-11-wireless.band bg "
            + "ipv4.method shared ipv6.method ignore wifi-sec.key-mgmt wpa-psk wifi-sec.proto rsn wifi-sec.pairwise ccmp wifi-sec.group ccmp >/dev/null || exit 1; "
            + "printf 'set 802-11-wireless-security.psk %s\\nsave\\nquit\\n' \"$VL_SECRET\" | nmcli connection edit id Hotspot >/dev/null || exit 1; "
            + "nmcli --wait 25 connection up id Hotspot", "sh", hotspotName, page.wifi.name]
        nm.running = true
        hotspotPass = ""
        hotspotField.text = ""
    }
    function stopHotspot() { hotspotBusy = true; nmcli(["connection", "down", "id", "Hotspot"]) }

    // ---- this device: its name, and private hardware addresses ----
    property string hostName: ""
    property string hostNote: ""
    property bool hostEdit: false
    function hostOk(n) { return /^[A-Za-z0-9]([A-Za-z0-9-]{0,62})$/.test(n.trim()) && n.trim() !== hostName }
    Process { id: hostRead; running: true; command: ["hostnamectl", "hostname"]; stdout: StdioCollector { onStreamFinished: page.hostName = text.trim() } }
    // Asks for the password (polkit) through Voidline's own prompt.
    function setHostName(n) {
        if (!hostOk(n)) return
        hostNote = Lang.t("Working…")
        hostSet.command = ["hostnamectl", "hostname", n.trim()]
        hostSet.running = true
    }
    Process {
        id: hostSet
        stderr: StdioCollector { id: hostErr }
        onExited: code => {
            page.hostNote = code === 0 ? Lang.t("Other devices see the new name from the next connect.") : (hostErr.text.trim().split("\n").pop() || Lang.t("That did not work."))
            if (code === 0) page.hostEdit = false
            hostRead.running = true
        }
    }
    // NetworkManager's default for every Wi-Fi without its own choice, in
    // a file of Voidline's own in /etc/NetworkManager/conf.d (root, so it
    // asks for the password); off removes the file again.
    readonly property string macFile: "/etc/NetworkManager/conf.d/90-voidline-mac.conf"
    property bool macPrivate: false
    property bool macBusy: false
    property string macNote: ""
    Process { id: macRead; running: true; command: ["sh", "-c", "grep -qs '^wifi.cloned-mac-address=stable' " + page.macFile]; onExited: code => page.macPrivate = code === 0 }
    function setMacPrivate(on) {
        macBusy = true; macNote = ""
        macSet.command = ["pkexec", "sh", "-c", on
            ? "printf '%s\\n' '# Written by Voidline (Settings > Network > Private hardware address).' '[connection-voidline-mac]' 'wifi.cloned-mac-address=stable' > \"$1\" && nmcli general reload conf"
            : "rm -f \"$1\" && nmcli general reload conf", "sh", macFile]
        macSet.running = true
    }
    Process {
        id: macSet
        onExited: code => {
            page.macBusy = false
            if (code !== 0 && code !== 126 && code !== 127) page.macNote = Lang.t("That did not work.")
            macRead.running = true
        }
    }

    ConnectionSheet { id: connSheet; onUuidChanged: if (uuid === "") page.refreshExtras() }
    ProxySheet { id: proxySheet }
    // kind: "ssid", "dev" or "uuid" (also for opening a page from elsewhere).
    function openDetails(kind, arg) { if (kind === "ssid") connSheet.showSsid(arg); else if (kind === "dev") connSheet.showDevice(arg); else connSheet.showUuid(arg) }
    function openProxy() { proxySheet.show() }

    // ---- sharing a network as a QR code ----
    // mode "infrastructure": the Wi-Fi in use; "ap": the hotspot. The
    // password is read from NetworkManager only now, turned into the code
    // (by voidlined, or qrencode) and dropped; nothing is kept or logged.
    property var qr: null           // { name, size, dark } while shown
    property string qrNote: ""
    property bool qrBusy: false
    function share(mode) {
        qr = null; qrNote = ""; qrBusy = true
        shareRead.command = ["sh", "-c", "for u in $(nmcli -t -f UUID,TYPE connection show --active | sed -n 's/:802-11-wireless$//p'); do "
            + "m=$(nmcli -e no -g 802-11-wireless.mode connection show \"$u\"); [ \"$m\" = \"$1\" ] || { [ \"$1\" = infrastructure ] && [ -z \"$m\" ]; } || continue; "
            + "nmcli -e no -g 802-11-wireless.ssid connection show \"$u\"; nmcli -e no -g 802-11-wireless-security.key-mgmt connection show \"$u\"; "
            + "nmcli -e no -s -g 802-11-wireless-security.psk connection show \"$u\"; exit 0; done; exit 1", "sh", mode]
        shareRead.running = true
    }
    function wifiCode(ssid, mgmt, psk) {
        const esc = t => t.replace(/([\\;,:"])/g, "\\$1")
        const open = !mgmt || mgmt === "none" || mgmt === "owe"
        return "WIFI:T:" + (open ? "nopass" : "WPA") + ";S:" + esc(ssid) + ";" + (open ? "" : "P:" + esc(psk) + ";") + ";"
    }
    function showCode(name, data) {
        qrBusy = false
        if (data && data.size > 0) qr = { name: name, size: data.size, dark: data.dark }
        else qrNote = Lang.t("The QR code could not be made.")
    }
    Process {
        id: shareRead
        stdout: StdioCollector { id: shareOut }
        onExited: code => {
            const l = shareOut.text.split("\n")
            if (code !== 0 || !l[0]) { page.qrBusy = false; page.qrNote = Lang.t("This network's password could not be read."); return }
            let text = page.wifiCode(l[0], l[1] || "", l[2] || "")
            const name = l[0]
            if (!Backend.ask("qr", d => page.showCode(name, d), { text: text, ec: "H" })) {
                qrMaker.name = name
                qrMaker.environment = { VL_SECRET: text }
                qrMaker.running = true
            }
            text = ""
        }
    }
    // Without voidlined: qrencode, if it is installed.
    Process {
        id: qrMaker
        property string name: ""
        command: ["sh", "-c", "command -v qrencode >/dev/null || exit 3; printf '%s' \"$VL_SECRET\" | qrencode -l H -t ASCII -m 0"]
        stdout: StdioCollector { id: qrOut }
        onExited: code => {
            qrMaker.environment = ({})
            if (code === 3) { page.qrBusy = false; page.qrNote = Lang.t("Install the package qrencode, or start voidlined, to show QR codes."); return }
            const rows = qrOut.text.split("\n").filter(r => r.length > 0)
            const n = rows.length
            page.showCode(qrMaker.name, n > 0 ? { size: n, dark: rows.map(r => { let o = ""; for (let i = 0; i < n; i++) o += r[2 * i] === "#" ? "1" : "0"; return o }).join("") } : null)
        }
    }
    function closeQr() { qr = null; qrNote = ""; qrBusy = false }

    // A network that does not announce its name. The password goes to nmcli
    // on its input, not on the command line.
    property bool hiddenOpen: false
    property string hiddenName: ""
    property string hiddenPass: ""
    function joinHidden() {
        page.hotspotNote = ""
        nm.command = ["sh", "-c", "if [ -n \"$2\" ]; then printf '%s\\n' \"$2\" | nmcli --ask device wifi connect \"$1\" hidden yes; else nmcli device wifi connect \"$1\" hidden yes; fi", "sh", page.hiddenName, page.hiddenPass]
        nm.running = true
    }

    // ---- NetworkManager missing ----
    M3.Card {
        visible: !page.available
        Layout.fillWidth: true
        implicitHeight: missing.implicitHeight + 56
        variant: "tertiary"
        radius: M3.Md.cornerXXL
        Column {
            id: missing
            x: 28; y: 28; width: parent.width - 56
            spacing: 10
            M3.Txt { width: parent.width; role: "headlineSmall"; emphasized: true; color: M3.Md.tertiaryContainerInk; text: Lang.t("NetworkManager is not running") }
            M3.Txt { width: parent.width; role: "bodyMedium"; wrapMode: Text.WordWrap; color: M3.Md.tertiaryContainerInk
                text: Lang.t("Voidline manages networks through NetworkManager. Your connection is currently handled by something else, so it is left alone. To manage it here, enable NetworkManager in a terminal:") }
            Rectangle {
                width: parent.width; height: 44; radius: M3.Md.cornerM
                color: M3.Md.alpha(M3.Md.tertiaryContainerInk, 0.14)
                Text { x: 16; anchors.verticalCenter: parent.verticalCenter; text: "sudo systemctl enable --now NetworkManager"; font.family: "monospace"; color: M3.Md.tertiaryContainerInk }
            }
        }
    }

    // ---- 1. the connection in use ----
    M3.Hero {
        Layout.fillWidth: true
        variant: page.online ? "primary" : "filled"
        icon: !page.online ? "public_off" : (page.onWifi ? (page.wifiNow ? page.bars(page.wifiNow.signalStrength) : "wifi") : "lan")
        label: !page.online ? Lang.t("No connection")
            : (page.onWifi ? Lang.t("Connected over Wi-Fi") : Lang.t("Connected by cable")) + (page.link.dev ? " · " + page.link.dev : "")
        big: !page.online ? Lang.t("Offline")
            : page.onWifi ? (page.wifiNow ? page.wifiNow.name : (page.link.name || Lang.t("Wi-Fi"))) : Lang.t("Online")
        text: !page.online ? Lang.t("No connection to the internet. Pick a Wi-Fi network below or plug in a cable.")
            : [page.onWifi ? (page.wifiNow ? page.signalText(page.wifiNow.signalStrength) : "") : page.speedText(page.link.speed), page.ipText].filter(x => x).join(" · ")
        sideWidth: 0.45
        slotHeight: 128
        Grid {
            visible: page.online
            anchors.fill: parent
            columns: 2; spacing: 8
            Repeater {
                model: [
                    { l: Lang.t("Address"), v: page.link.ip || "–", i: "tag" },
                    { l: Lang.t("Router"), v: page.link.gw || "–", i: "router" },
                    { l: page.onWifi ? Lang.t("Signal") : Lang.t("Speed"), i: page.onWifi ? "network_check" : "speed",
                      v: page.onWifi ? (page.wifiNow ? page.signalText(page.wifiNow.signalStrength) : "–") : (page.speedText(page.link.speed) || "–") },
                    { l: Lang.t("Connection"), v: page.link.name || "–", i: "badge" }
                ]
                Rectangle {
                    required property var modelData
                    width: (parent.width - 8) / 2; height: 60
                    radius: M3.Md.cornerL
                    color: M3.Md.alpha(M3.Md.primaryContainerInk, 0.12)
                    M3.Icon { x: 12; anchors.verticalCenter: parent.verticalCenter; name: modelData.i; size: 20; color: M3.Md.primaryContainerInk }
                    Column {
                        x: 42; width: parent.width - 54; anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { role: "labelSmall"; text: modelData.l; color: M3.Md.primaryContainerInk; opacity: 0.8 }
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleMedium"; emphasized: true; text: modelData.v; color: M3.Md.primaryContainerInk }
                    }
                }
            }
        }
    }

    GridLayout {
        visible: page.available
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 32

        // ---- 2. Wi-Fi ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section {
                Layout.fillWidth: true
                title: Lang.t("Wi-Fi")
                M3.Switch { visible: !!page.wifi; checked: Networking.wifiEnabled; onToggled: Networking.wifiEnabled = !Networking.wifiEnabled }
            }
            Rectangle {
                visible: !page.wifi || !Networking.wifiEnabled
                Layout.fillWidth: true
                implicitHeight: 96
                radius: M3.Md.cornerL
                color: M3.Md.surfaceContainer
                M3.Txt { anchors.centerIn: parent; width: parent.width - 48; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                    text: !page.wifi ? Lang.t("No Wi-Fi adapter found") : page.online ? Lang.t("Wi-Fi is off. This PC is online by cable.") : Lang.t("Wi-Fi is off.") }
            }
            Column {
                visible: !!page.wifi && Networking.wifiEnabled
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: KeyedModel { keys: Networking.wifiEnabled ? page.networkKeys : [] }
                    Column {
                        id: net
                        required property string key
                        required property int index
                        // The last network seen under this key: it stays while the
                        // row is on its way out, so nothing reads a missing one.
                        property var kept: null
                        readonly property var modelData: page.networks[page.networkKeys.indexOf(key)] ?? kept
                        onModelDataChanged: if (modelData) kept = modelData
                        readonly property bool open: modelData.security === WifiSecurityType.Open
                        readonly property bool asking: page.asking === modelData
                        readonly property bool company: page.company(modelData)
                        readonly property bool failed: page.failed === modelData.name && !modelData.connected
                        readonly property bool lastRow: index === page.networks.length - 1
                        visible: !!modelData
                        width: parent.width
                        spacing: 2
                        // A failed attempt (wrong password) opens the password field again.
                        Connections {
                            target: net.modelData
                            ignoreUnknownSignals: true
                            function onConnectionFailed(reason) {
                                page.failed = net.modelData.name
                                if (!net.open) page.asking = net.modelData
                            }
                        }
                        M3.ListItem {
                            first: net.index === 0
                            last: net.lastRow && !net.asking
                            color: net.modelData.connected ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                            icon: page.bars(net.modelData.signalStrength)
                            accent: net.modelData.connected || net.modelData.known ? 0 : 5
                            lobes: net.modelData.connected ? 8 : 0
                            headline: net.modelData.name || Lang.t("Hidden network")
                            supporting: net.modelData.stateChanging || page.companyBusy === net.modelData.name ? Lang.t("Connecting...")
                                : net.modelData.connected ? Lang.t("Connected")
                                : net.failed ? (net.company ? Lang.t("Could not sign in. Check the user name and password.") : Lang.t("Could not connect. Check the password and try again."))
                                : net.modelData.known ? Lang.t("Saved") : net.open ? Lang.t("Open") : net.company ? Lang.t("Sign in with user name and password") : Lang.t("Secured")
                            interactive: !net.modelData.connected && !net.asking
                            onClicked: {
                                page.failed = ""
                                if (net.failed && !net.open) page.asking = net.modelData
                                else if (net.modelData.known || net.open) net.modelData.connect()
                                else page.asking = net.modelData
                            }
                            trailing: Component {
                                Row {
                                    spacing: 4
                                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; visible: !net.open && !net.modelData.connected && !net.modelData.known; name: "lock"; size: 18; color: M3.Md.surfaceVariantInk }
                                    M3.IconButton { visible: net.modelData.known && !net.modelData.connected && !net.open; icon: "key"; tip: Lang.t("Password"); onClicked: page.asking = net.modelData }
                                    M3.IconButton { visible: net.modelData.known && !net.modelData.connected; icon: "delete"; tip: Lang.t("Forget"); onClicked: net.modelData.forget() }
                                    M3.IconButton { visible: net.modelData.known || net.modelData.connected; icon: "tune"; tip: Lang.t("Details and settings"); onClicked: connSheet.showSsid(net.modelData.name) }
                                    M3.IconButton { visible: net.modelData.connected && !net.company; icon: "qr_code_2"; tip: Lang.t("Share with a QR code"); onClicked: page.share("infrastructure") }
                                    M3.Button { visible: net.modelData.connected; variant: "tonal"; text: Lang.t("Disconnect"); onClicked: net.modelData.disconnect() }
                                }
                            }
                        }
                        // Password (and user name for company networks).
                        Rectangle {
                            visible: net.asking
                            width: parent.width
                            height: askRow.implicitHeight + 24
                            topLeftRadius: M3.Md.cornerXS; topRightRadius: M3.Md.cornerXS
                            bottomLeftRadius: net.lastRow ? M3.Md.cornerL : M3.Md.cornerXS
                            bottomRightRadius: net.lastRow ? M3.Md.cornerL : M3.Md.cornerXS
                            color: M3.Md.surfaceContainer
                            RowLayout {
                                id: askRow
                                x: 12; y: 12; width: parent.width - 24
                                spacing: 8
                                SettingsField { id: who; visible: net.company; Layout.fillWidth: true; hint: Lang.t("User name")
                                    onOpened: if (net.company) forceFocus()
                                    onAccepted: psk.forceFocus(); onDismissed: page.asking = null }
                                SettingsField { id: psk; Layout.fillWidth: true; hint: Lang.t("Password"); secret: true
                                    onOpened: if (!net.company) forceFocus()
                                    onAccepted: joinBtn.clicked(); onDismissed: page.asking = null }
                                M3.Button { variant: "text"; text: Lang.t("Cancel"); onClicked: page.asking = null }
                                M3.Button {
                                    id: joinBtn
                                    text: Lang.t("Join")
                                    enabled: net.company ? who.text.trim().length > 0 && psk.text.length > 0 : psk.text.length >= 8
                                    onClicked: {
                                        if (!enabled) return
                                        if (net.company) page.joinCompany(net.modelData.name, who.text.trim(), psk.text)
                                        else page.join(net.modelData, psk.text)
                                        psk.text = ""
                                        page.asking = null
                                    }
                                }
                            }
                        }
                    }
                }
            }
            // A network that does not show up in the list.
            M3.Button {
                visible: !!page.wifi && Networking.wifiEnabled
                variant: "text"; icon: page.hiddenOpen ? "expand_less" : "add"
                text: Lang.t("Join a hidden network")
                onClicked: page.hiddenOpen = !page.hiddenOpen
            }
            Rectangle {
                visible: page.hiddenOpen && !!page.wifi && Networking.wifiEnabled
                Layout.fillWidth: true
                implicitHeight: hidCol.implicitHeight + 32
                radius: M3.Md.cornerL
                color: M3.Md.surfaceContainer
                ColumnLayout {
                    id: hidCol
                    x: 16; y: 16; width: parent.width - 32
                    spacing: 8
                    M3.Txt { Layout.fillWidth: true; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                        text: page.hotspotNote.length > 0 ? page.hotspotNote : Lang.t("For networks that do not show up in the list.") }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        SettingsField { Layout.fillWidth: true; hint: Lang.t("Network name"); onTextChanged: page.hiddenName = text }
                        SettingsField { Layout.fillWidth: true; hint: Lang.t("Password"); secret: true; onTextChanged: page.hiddenPass = text; onAccepted: hidJoin.clicked() }
                        M3.Button {
                            id: hidJoin
                            text: Lang.t("Join")
                            enabled: page.hiddenName.length > 0 && (page.hiddenPass.length === 0 || page.hiddenPass.length >= 8)
                            onClicked: if (enabled) page.joinHidden()
                        }
                    }
                }
            }
        }

        // ---- 3. more ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { visible: !!page.wifi; Layout.fillWidth: true; title: "Hotspot" }
            Rectangle {
                visible: !!page.wifi
                Layout.fillWidth: true
                implicitHeight: hotCol.implicitHeight + 8
                radius: M3.Md.cornerL
                color: M3.Md.surfaceContainer
                Column {
                    id: hotCol
                    width: parent.width
                    M3.ListItem {
                        color: "transparent"
                        icon: "wifi_tethering"; accent: 2; lobes: 4
                        headline: Lang.t("Share this connection")
                        supporting: page.hotspotBusy ? Lang.t("Working…")
                            : page.hotspotNote.length > 0 && !page.hiddenOpen ? page.hotspotNote
                            : page.hotspotOn ? Lang.t("Other devices can join “") + page.hotspotName + "”." : Lang.t("Wi-Fi disconnects while it is on.")
                        toggle: true; checked: page.hotspotOn
                        enabled: !page.hotspotBusy
                        onClicked: page.hotspotOn ? page.stopHotspot() : page.startHotspot()
                        trailing: Component {
                            M3.IconButton { visible: page.hotspotOn; icon: "qr_code_2"; tip: Lang.t("Show a QR code to join"); onClicked: page.share("ap") }
                        }
                    }
                    Item {
                        visible: !page.hotspotOn
                        width: parent.width; height: 56
                        SettingsField { id: hotspotField; x: 16; width: parent.width - 32; secret: true; icon: "key"
                            hint: page.hotspotSaved ? Lang.t("New password (empty: keep the saved one)") : Lang.t("Password for the hotspot")
                            onTextChanged: page.hotspotPass = text
                            onAccepted: page.startHotspot() }
                    }
                }
            }
            M3.Section { Layout.fillWidth: true; Layout.topMargin: 16; title: Lang.t("More") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "flight"; accent: 3; lobes: 9
                    headline: Lang.t("Airplane mode")
                    supporting: Lang.t("Wi-Fi and Bluetooth off")
                    toggle: true; checked: page.airplane
                    onClicked: page.setAirplane(!page.airplane)
                }
                M3.ListItem {
                    visible: page.vpns.length === 0
                    icon: "vpn_lock"; accent: 1; lobes: 9
                    headline: "VPN"
                    supporting: Lang.t("None set up. Import one with nmtui or your VPN app.")
                    interactive: false
                }
                Repeater {
                    model: page.vpns
                    M3.ListItem {
                        required property var modelData
                        required property int index
                        icon: "vpn_lock"; accent: index + 1; lobes: [9, 0, 4, 5][index % 4]
                        headline: modelData.name
                        supporting: "VPN · " + (modelData.active ? Lang.t("Connected") : Lang.t("Off"))
                        toggle: true; checked: modelData.active
                        onClicked: page.nmcli(["connection", modelData.active ? "down" : "up", "id", modelData.name])
                    }
                }
                M3.ListItem {
                    icon: "dns"; accent: 4; lobes: 8
                    headline: "DNS"
                    readonly property var list: (page.link.dns || "").split(", ").filter(x => x.length > 0)
                    value: list.length === 0 ? Lang.t("Automatic") : list[0] + (list.length > 1 ? "  +" + (list.length - 1) : "")
                    chevron: !!page.link.dev
                    interactive: !!page.link.dev
                    onClicked: connSheet.showDevice(page.link.dev)
                }
                M3.ListItem {
                    icon: "public"; accent: 0; lobes: 0
                    headline: Lang.t("Proxy")
                    value: proxySheet.summary
                    chevron: true
                    onClicked: proxySheet.show()
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("This device")
                M3.ListItem {
                    icon: "badge"; accent: 5; lobes: 5
                    headline: Lang.t("Name in the network")
                    supporting: page.hostNote
                    value: page.hostName
                    chevron: !page.hostEdit
                    onClicked: { page.hostEdit = !page.hostEdit; if (page.hostEdit) { hostField.text = page.hostName; hostField.forceFocus() } }
                }
                Item {
                    property bool first: false; property bool last: false
                    visible: page.hostEdit
                    width: parent.width; height: 64
                    Row {
                        x: 16; width: parent.width - 32; anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        SettingsField { id: hostField; width: parent.width - hostSave.width - hostCancel.width - 16; icon: "edit"; hint: "voidline-pc"
                            onAccepted: page.setHostName(text); onDismissed: page.hostEdit = false }
                        M3.Button { id: hostCancel; variant: "text"; text: Lang.t("Cancel"); onClicked: page.hostEdit = false }
                        M3.Button { id: hostSave; text: Lang.t("Save"); enabled: page.hostOk(hostField.text); onClicked: page.setHostName(hostField.text) }
                    }
                }
                M3.ListItem {
                    visible: !!page.wifi
                    icon: "visibility_off"; accent: 2; lobes: 8
                    headline: Lang.t("Private hardware address")
                    supporting: page.macNote !== "" ? page.macNote : Lang.t("Each Wi-Fi sees its own made-up address, so networks cannot follow this PC. From the next connect.")
                    toggle: true; checked: page.macPrivate
                    enabled: !page.macBusy
                    onClicked: page.setMacPrivate(!page.macPrivate)
                }
            }
            M3.ListGroup {
                visible: page.wired.length > 0
                Layout.fillWidth: true
                title: Lang.t("Wired")
                Repeater {
                    model: page.wired
                    M3.ListItem {
                        required property var modelData
                        readonly property bool main: page.link.dev === modelData.name
                        icon: "lan"; accent: 4; lobes: 8
                        headline: page.cableName(modelData.name)
                        supporting: (modelData.connected ? Lang.t("Connected") : Lang.t("Not connected"))
                            + (main && page.link.ip ? "  ·  " + page.link.ip : "")
                            + (main && page.speedText(page.link.speed) ? "  ·  " + page.speedText(page.link.speed) : "")
                        value: modelData.name
                        chevron: modelData.connected
                        interactive: modelData.connected
                        onClicked: connSheet.showDevice(modelData.name)
                    }
                }
            }
        }
    }

    // ---- the QR code sheet ----
    Item {
        id: qrSheet
        parent: page.Window.window ? page.Window.window.contentItem : page
        anchors.fill: parent
        z: 500
        readonly property bool open: !!page.qr || page.qrBusy || page.qrNote.length > 0
        visible: opacity > 0
        opacity: open ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: qrSheet.open ? M3.Md.medium2 : M3.Md.short4 } }
        Rectangle { anchors.fill: parent; color: M3.Md.scrim; opacity: 0.32 }
        MouseArea { anchors.fill: parent; onClicked: page.closeQr() }
        Rectangle {
            anchors.centerIn: parent
            width: 360
            height: qrCol.height + 48
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerHigh
            scale: qrSheet.open ? 1 : 0.9
            Behavior on scale { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasizedDecelerate } }
            MouseArea { anchors.fill: parent }
            Keys.onEscapePressed: page.closeQr()
            Column {
                id: qrCol
                x: 24; y: 24
                width: parent.width - 48
                spacing: 16
                M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "qr_code_2"; color: M3.Md.secondary }
                M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "headlineSmall"; wrapMode: Text.WordWrap
                    text: page.qr ? Lang.t("Join “%1”", page.qr.name) : Lang.t("Share a network") }
                // Voidline's own QR look: round dots, the three corner eyes as
                // rounded squares, a Wi-Fi cookie in the middle. Always light
                // with a dark ink, tinted by the accent, whatever the theme:
                // that is what cameras read. The code is made with the highest
                // error correction (H, 30 %), so the symbol covering about
                // 5 % of it is read around.
                Rectangle {
                    id: qrCard
                    visible: !!page.qr
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 272; height: 272
                    radius: M3.Md.cornerXL
                    readonly property color paper: M3.Md.tone(M3.Md.pPrimary, 98)
                    readonly property color ink: M3.Md.tone(M3.Md.pPrimary, 15)
                    readonly property color eye: M3.Md.tone(M3.Md.pPrimary, 25)
                    readonly property color pupil: M3.Md.tone(M3.Md.pPrimary, 40)
                    color: paper
                    Canvas {
                        id: qrCanvas
                        anchors.fill: parent
                        anchors.margins: 22
                        readonly property var code: page.qr
                        // The middle kept free for the symbol, in modules.
                        readonly property real hole: code ? Math.round(code.size * 0.24) | 1 : 0
                        onCodeChanged: requestPaint()
                        onWidthChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d")
                            c.reset()
                            if (!code) return
                            const n = code.size, cell = width / n
                            const mid = n / 2, free = hole / 2 + 0.6
                            const eyeAt = (x, y) => (x < 7 && y < 7) || (x >= n - 7 && y < 7) || (x < 7 && y >= n - 7)
                            c.fillStyle = qrCard.ink
                            for (let y = 0; y < n; y++)
                                for (let x = 0; x < n; x++) {
                                    if (code.dark[y * n + x] !== "1" || eyeAt(x, y)) continue
                                    if (Math.hypot(x + 0.5 - mid, y + 0.5 - mid) < free) continue
                                    c.beginPath()
                                    c.arc((x + 0.5) * cell, (y + 0.5) * cell, cell * 0.43, 0, 2 * Math.PI)
                                    c.fill()
                                }
                            // The eyes: a ring of 7 modules, a 3-module pupil.
                            for (const [ex, ey] of [[0, 0], [n - 7, 0], [0, n - 7]]) {
                                const x0 = ex * cell, y0 = ey * cell
                                c.fillStyle = qrCard.eye
                                c.beginPath(); c.roundedRect(x0, y0, 7 * cell, 7 * cell, 2.4 * cell, 2.4 * cell); c.fill()
                                c.fillStyle = qrCard.paper
                                c.beginPath(); c.roundedRect(x0 + cell, y0 + cell, 5 * cell, 5 * cell, 1.6 * cell, 1.6 * cell); c.fill()
                                c.fillStyle = qrCard.pupil
                                c.beginPath(); c.roundedRect(x0 + 2 * cell, y0 + 2 * cell, 3 * cell, 3 * cell, 1.1 * cell, 1.1 * cell); c.fill()
                            }
                        }
                    }
                    Blob {
                        visible: !!page.qr
                        anchors.centerIn: qrCanvas
                        size: page.qr ? qrCanvas.width / page.qr.size * qrCanvas.hole : 0
                        lobes: 8
                        fill: qrCard.pupil
                        M3.Icon { anchors.centerIn: parent; name: "wifi"; filled: true; size: parent.size * 0.55; color: qrCard.paper }
                    }
                }
                M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                    text: page.qrBusy ? Lang.t("Reading the network…") : page.qrNote.length > 0 ? page.qrNote : Lang.t("Point a phone camera at the code to join.") }
                Row {
                    anchors.right: parent.right
                    M3.Button { variant: "text"; text: Lang.t("Close"); onClicked: page.closeQr() }
                }
            }
        }
    }
}
