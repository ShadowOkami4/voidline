import Quickshell
import Quickshell.Networking
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets

// Wi-Fi and wired connections through NetworkManager (Quickshell.Networking).
ColumnLayout {
    id: page
    spacing: 24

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
    readonly property var networks: wifi ? wifi.networks.values.slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)) : []

    // Network waiting for a password, and what the user typed.
    property var asking: null
    // Name of the network whose last attempt failed.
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
    // name and a password. Quickshell cannot join those, so nmcli does it, with
    // the usual method (PEAP with MSCHAPv2). The password reaches nmcli through
    // the environment and its input, never on a command line that other
    // programs could read.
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
    Component.onDestruction: if (wifi) wifi.scannerEnabled = false

    function bars(strength) {
        return strength > 0.75 ? "signal_wifi_4_bar" : (strength > 0.5 ? "network_wifi_3_bar"
            : (strength > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar"))
    }

    // ---- NetworkManager missing --------------------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        visible: !page.available
        implicitHeight: missing.implicitHeight + 48
        radius: Theme.cornerXXL
        color: Theme.tertiaryContainer

        ColumnLayout {
            id: missing
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 8
            Label {
                Layout.fillWidth: true
                text: Lang.t("NetworkManager is not running")
                font.pixelSize: Theme.textTitle + 4
                font.weight: Font.Black
                color: Theme.inkOnTertiaryContainer
            }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.inkOnTertiaryContainer
                opacity: 0.9
                text: Lang.t("Voidline manages networks through NetworkManager. Your connection is currently handled by something else, so it is left alone. To manage it here, enable NetworkManager in a terminal:")
            }
            Rectangle {
                Layout.fillWidth: true
                Layout.topMargin: 4
                implicitHeight: 44
                radius: Theme.cornerM
                color: Theme.alpha(Theme.inkOnTertiaryContainer, 0.14)
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    x: 16
                    text: "sudo systemctl enable --now NetworkManager"
                    font.family: "monospace"
                    color: Theme.inkOnTertiaryContainer
                }
            }
        }
    }

    // The connection the internet goes through: device, address, router,
    // kind, speed, and its name in NetworkManager. Read when the page opens
    // and every few seconds while it is open.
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
        command: ["sh", "-c", "r=$(ip -4 route get 1.1.1.1 2>/dev/null | head -1); dev=$(echo \"$r\" | sed -n 's/.* dev \\([^ ]*\\).*/\\1/p'); [ -n \"$dev\" ] || exit 0; echo \"dev=$dev\"; echo \"ip=$(echo \"$r\" | sed -n 's/.* src \\([^ ]*\\).*/\\1/p')\"; echo \"gw=$(echo \"$r\" | sed -n 's/.* via \\([^ ]*\\).*/\\1/p')\"; [ -d /sys/class/net/$dev/wireless ] && echo kind=wifi || echo kind=wired; echo \"speed=$(cat /sys/class/net/$dev/speed 2>/dev/null)\"; command -v nmcli >/dev/null && echo \"name=$(nmcli -t -f NAME,DEVICE connection show --active 2>/dev/null | grep \":$dev$\" | head -1 | sed 's/:[^:]*$//')\""]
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
    // ---- the connection in use ---------------------------------------------------------
    readonly property bool online: !!link.dev
    readonly property bool onWifi: link.kind === "wifi"
    readonly property var wifiNow: networks.find(n => n.connected) ?? null
    function speedText(mbit) {
        const n = Number(mbit)
        return n > 0 ? (n >= 1000 ? n / 1000 + " Gbit/s" : n + " Mbit/s") : ""
    }
    function signalText(strength) {
        return strength > 0.75 ? Lang.t("Excellent") : strength > 0.5 ? Lang.t("Good") : strength > 0.25 ? Lang.t("Fair") : Lang.t("Weak")
    }

    HeroCard {
        icon: !page.online ? "public_off" : (page.onWifi ? (page.wifiNow ? page.bars(page.wifiNow.signalStrength) : "wifi") : "lan")
        lobes: 9
        active: page.online
        title: !page.online ? Lang.t("Offline")
            : page.onWifi ? (page.wifiNow ? page.wifiNow.name : (page.link.name || Lang.t("Wi-Fi")))
            : (/^en.*u\d/.test(page.link.dev) ? Lang.t("Ethernet (USB adapter)") : Lang.t("Ethernet"))
        subtitle: !page.online ? Lang.t("No connection to the internet. Pick a Wi-Fi network below or plug in a cable.")
            : page.onWifi ? Lang.t("Connected to the internet over Wi-Fi") : Lang.t("Connected to the internet by cable")

        extra: RowLayout {
            visible: page.online
            Layout.fillWidth: true
            spacing: 10
            StatTile {
                icon: "tag"
                hue: 0
                value: page.link.ip || "–"
                label: Lang.t("Address")
            }
            StatTile {
                icon: "router"
                hue: 2
                value: page.link.gw || "–"
                label: Lang.t("Router")
            }
            StatTile {
                icon: page.onWifi ? "network_check" : "speed"
                hue: 4
                value: page.onWifi ? (page.wifiNow ? page.signalText(page.wifiNow.signalStrength) : "–") : (page.speedText(page.link.speed) || "–")
                label: page.onWifi ? Lang.t("Signal") : Lang.t("Speed")
            }
        }
    }

    // ---- Wi-Fi ----------------------------------------------------------------------------
    SegGroup {
        visible: page.available && !!page.wifi
        title: Lang.t("Wi-Fi")

        SegItem {
            icon: Networking.wifiEnabled ? "wifi" : "wifi_off"
            hue: 0
            lobes: 8
            title: Lang.t("Wi-Fi")
            description: !page.wifi ? Lang.t("No Wi-Fi adapter found") : (Networking.wifiEnabled ? Lang.t("On") : Lang.t("Off"))
            Toggle {
                checked: Networking.wifiEnabled
                onToggled: v => Networking.wifiEnabled = v
            }
        }

        Repeater {
            model: Networking.wifiEnabled ? page.networks : []

            SegItem {
                id: net
                required property var modelData
                readonly property bool open: modelData.security === WifiSecurityType.Open
                readonly property bool asking: page.asking === modelData
                readonly property bool company: page.company(modelData)

                icon: page.bars(modelData.signalStrength)
                hue: modelData.connected ? 0 : 2
                lobes: modelData.connected ? 8 : 0
                title: modelData.name || Lang.t("Hidden network")
                readonly property bool failed: page.failed === modelData.name && !modelData.connected
                description: modelData.stateChanging || page.companyBusy === modelData.name ? Lang.t("Connecting...")
                    : (modelData.connected ? Lang.t("Connected")
                        : (failed ? (company ? Lang.t("Could not sign in. Check the user name and password.") : Lang.t("Could not connect. Check the password and try again."))
                            : (modelData.known ? Lang.t("Saved") : (open ? Lang.t("Open") : (company ? Lang.t("Sign in with user name and password") : Lang.t("Secured"))))))
                clickable: !modelData.connected && !asking
                onClicked: {
                    page.failed = ""
                    if (failed && !open) page.asking = modelData
                    else if (modelData.known || open) modelData.connect()
                    else page.asking = modelData
                }
                // A failed attempt (wrong password) opens the password field again.
                Connections {
                    target: net.modelData
                    ignoreUnknownSignals: true
                    function onConnectionFailed(reason) {
                        page.failed = net.modelData.name
                        if (!net.open) page.asking = net.modelData
                    }
                }

                Row {
                    spacing: 6
                    MIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !net.open && !net.modelData.connected
                        icon: "lock"
                        size: 18
                        color: Theme.inkMuted
                    }
                    IconBtn {
                        visible: net.modelData.known && !net.modelData.connected && !net.open
                        icon: "key"
                        size: 38
                        onClicked: page.asking = net.modelData
                    }
                    IconBtn {
                        visible: net.modelData.known && !net.modelData.connected
                        icon: "delete"
                        size: 38
                        onClicked: net.modelData.forget()
                    }
                    Pressable {
                        visible: net.modelData.connected
                        width: 116
                        height: 40
                        color: Theme.surfaceContainerHighest
                        onClicked: net.modelData.disconnect()
                        Label { anchors.centerIn: parent; text: Lang.t("Disconnect"); font.pixelSize: Theme.textLabel + 1; font.weight: Font.DemiBold }
                    }
                }

                extra: RowLayout {
                    Layout.fillWidth: true
                    visible: net.asking
                    spacing: 8

                    Rectangle {
                        visible: net.company
                        Layout.fillWidth: true
                        implicitHeight: 48
                        radius: Theme.cornerM
                        color: Theme.surfaceContainerHighest
                        border.width: who.activeFocus ? 2 : 0
                        border.color: Theme.primary
                        TextInput {
                            id: who
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.ink
                            font.family: Theme.font
                            font.features: ({ "liga": 0, "clig": 0 })
                            font.pixelSize: Theme.textBody
                            clip: true
                            onVisibleChanged: if (visible) forceActiveFocus()
                            Keys.onEscapePressed: page.asking = null
                            KeyNavigation.tab: psk
                            onAccepted: psk.forceActiveFocus()
                            Label {
                                visible: who.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: Lang.t("User name")
                                color: Theme.inkMuted
                            }
                        }
                    }
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: 48
                        radius: Theme.cornerM
                        color: Theme.surfaceContainerHighest
                        border.width: !net.company || psk.activeFocus ? 2 : 0
                        border.color: Theme.primary
                        TextInput {
                            id: psk
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: TextInput.Password
                            color: Theme.ink
                            font.family: Theme.font
                            font.features: ({ "liga": 0, "clig": 0 })
                            font.pixelSize: Theme.textBody
                            clip: true
                            focus: net.asking && !net.company
                            onVisibleChanged: if (visible && !net.company) forceActiveFocus()
                            Keys.onEscapePressed: page.asking = null
                            onAccepted: join.clicked(null)
                            Label {
                                visible: psk.text.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: Lang.t("Password")
                                color: Theme.inkMuted
                            }
                        }
                    }
                    Pressable {
                        implicitWidth: 92
                        implicitHeight: 48
                        color: Theme.surfaceContainerHighest
                        onClicked: page.asking = null
                        Label { anchors.centerIn: parent; text: Lang.t("Cancel"); font.weight: Font.DemiBold }
                    }
                    Pressable {
                        id: join
                        implicitWidth: 92
                        implicitHeight: 48
                        enabledInput: net.company ? who.text.trim().length > 0 && psk.text.length > 0 : psk.text.length >= 8
                        opacity: enabledInput ? 1 : 0.5
                        color: Theme.primary
                        tint: Theme.inkOnPrimary
                        onClicked: {
                            if (!enabledInput) return
                            if (net.company) page.joinCompany(net.modelData.name, who.text.trim(), psk.text)
                            else page.join(net.modelData, psk.text)
                            psk.text = ""
                            page.asking = null
                        }
                        Label { anchors.centerIn: parent; text: Lang.t("Join"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                    }
                }
            }
        }
    }

    // ---- wired ------------------------------------------------------------------------------
    SegGroup {
        visible: page.available && page.wired.length > 0
        title: Lang.t("Wired")
        Repeater {
            model: page.wired
            SegItem {
                required property var modelData
                icon: "lan"
                hue: 4
                lobes: 4
                // "enp100s0f3u1c2" means little to anyone: say what it is,
                // and keep the name for those who need it.
                readonly property bool usb: /^en.*u\d/.test(modelData.name)
                readonly property bool main: page.link.dev === modelData.name
                title: (usb ? Lang.t("Ethernet (USB adapter)") : Lang.t("Ethernet"))
                description: (modelData.connected ? Lang.t("Connected") : Lang.t("Not connected"))
                    + (main && page.link.ip ? "  ·  " + page.link.ip : "")
                    + (main && page.speedText(page.link.speed) ? "  ·  " + page.speedText(page.link.speed) : "")
                    + "  ·  " + modelData.name
            }
        }
    }

    // ---- hotspot and VPN, through nmcli -----------------------------------------------
    property var vpns: []           // [{ name, active }]
    property bool hotspotOn: false
    property string hotspotName: Quickshell.env("USER") + "-hotspot"
    property string hotspotNote: ""

    function refreshExtras() { if (page.available) extras.running = true }
    onAvailableChanged: refreshExtras()
    Process {
        id: extras
        running: page.available
        command: ["nmcli", "-t", "-f", "NAME,TYPE,ACTIVE,802-11-wireless.mode", "connection", "show"]
        stdout: StdioCollector {
            onStreamFinished: {
                const vpns = []
                let hot = false
                for (const line of text.split("\n")) {
                    const p = line.split(":")
                    if (p.length < 3) continue
                    if (p[1] === "vpn" || p[1] === "wireguard") vpns.push({ name: p[0], active: p[2] === "yes" })
                    if (p[0] === "Hotspot" && p[2] === "yes") hot = true
                }
                page.vpns = vpns
                page.hotspotOn = hot
            }
        }
    }
    Process {
        id: nm
        stderr: StdioCollector { id: nmErrors }
        onExited: code => {
            page.hotspotNote = code === 0 ? "" : (nmErrors.text.trim().split("\n").pop() || Lang.t("That did not work."))
            page.refreshExtras()
        }
    }
    function nmcli(args) { hotspotNote = ""; nm.command = ["nmcli"].concat(args); nm.running = true }

    // A network that does not announce its name. The password goes to nmcli on
    // its input, not on the command line, so other programs cannot read it.
    property bool hiddenOpen: false
    SegGroup {
        visible: page.available && !!page.wifi && Networking.wifiEnabled
        title: Lang.t("Other networks")
        SegItem {
            icon: "wifi_find"
            hue: 5
            lobes: 0
            title: Lang.t("Join a hidden network")
            description: page.hotspotNote.length > 0 && page.hiddenOpen ? page.hotspotNote : Lang.t("For networks that do not show up in the list.")
            clickable: true
            onClicked: page.hiddenOpen = !page.hiddenOpen
            MIcon { icon: page.hiddenOpen ? "expand_less" : "expand_more"; size: 24; color: Theme.inkMuted }
            extra: RowLayout {
                visible: page.hiddenOpen
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: [{ id: "ssid", hint: Lang.t("Network name") }, { id: "pass", hint: Lang.t("Password") }]
                    Rectangle {
                        id: box
                        required property var modelData
                        property alias text: field.text
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 48
                        radius: field.activeFocus ? Theme.cornerM : height / 2
                        color: Theme.surfaceContainerHighest
                        border.width: field.activeFocus ? 2 : 0
                        border.color: Theme.primary
                        TextInput {
                            id: field
                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            verticalAlignment: TextInput.AlignVCenter
                            echoMode: box.modelData.id === "pass" ? TextInput.Password : TextInput.Normal
                            color: Theme.ink
                            selectionColor: Theme.primaryContainer
                            font.family: Theme.font
                            font.features: ({ "liga": 0, "clig": 0 })
                            font.pixelSize: Theme.textBody
                            clip: true
                            onTextChanged: box.modelData.id === "pass" ? (page.hiddenPass = text) : (page.hiddenName = text)
                            Label { visible: field.text.length === 0; anchors.verticalCenter: parent.verticalCenter; text: box.modelData.hint; color: Theme.inkMuted }
                        }
                    }
                }
                Pressable {
                    implicitWidth: 92
                    implicitHeight: 48
                    enabledInput: page.hiddenName.length > 0 && (page.hiddenPass.length === 0 || page.hiddenPass.length >= 8)
                    opacity: enabledInput ? 1 : 0.5
                    color: Theme.primary
                    tint: Theme.inkOnPrimary
                    onClicked: {
                        page.hotspotNote = ""
                        nm.command = ["sh", "-c", "if [ -n \"$2\" ]; then printf '%s\\n' \"$2\" | nmcli --ask device wifi connect \"$1\" hidden yes; else nmcli device wifi connect \"$1\" hidden yes; fi", "sh", page.hiddenName, page.hiddenPass]
                        nm.running = true
                    }
                    Label { anchors.centerIn: parent; text: Lang.t("Join"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                }
            }
        }
    }
    property string hiddenName: ""
    property string hiddenPass: ""

    SegGroup {
        visible: page.available && !!page.wifi
        title: "Hotspot"
        SegItem {
            icon: "wifi_tethering"
            hue: 3
            lobes: 5
            title: Lang.t("Share this connection")
            description: page.hotspotNote.length > 0 ? page.hotspotNote
                : (page.hotspotOn ? Lang.t("Other devices can join “") + page.hotspotName + "”." : Lang.t("Turns this computer's Wi-Fi into a network others can join. Wi-Fi itself disconnects while it is on."))
            Toggle {
                checked: page.hotspotOn
                onToggled: v => {
                    if (!v) page.nmcli(["connection", "down", "Hotspot"])
                    else if (hotPass.text.length >= 8) page.nmcli(["device", "wifi", "hotspot", "con-name", "Hotspot", "ssid", page.hotspotName, "password", hotPass.text])
                    else page.hotspotNote = Lang.t("Choose a password of at least 8 characters first.")
                }
            }
            extra: Rectangle {
                visible: !page.hotspotOn
                Layout.fillWidth: true
                implicitHeight: 48
                radius: hotPass.activeFocus ? Theme.cornerM : height / 2
                color: Theme.surfaceContainerHighest
                border.width: hotPass.activeFocus ? 2 : 0
                border.color: Theme.primary
                Behavior on radius { Spring {} }
                MIcon { id: keyIcon; x: 16; anchors.verticalCenter: parent.verticalCenter; icon: "key"; size: 20; color: Theme.inkMuted }
                TextInput {
                    id: hotPass
                    anchors.left: keyIcon.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    echoMode: TextInput.Password
                    color: Theme.ink
                    selectionColor: Theme.primaryContainer
                    font.family: Theme.font
                    font.features: ({ "liga": 0, "clig": 0 })
                    font.pixelSize: Theme.textBody
                    clip: true
                    Label {
                        visible: hotPass.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lang.t("Password for the hotspot")
                        color: Theme.inkMuted
                    }
                }
            }
        }
    }

    SegGroup {
        visible: page.available && page.vpns.length > 0
        title: "VPN"
        Repeater {
            model: page.vpns
            SegItem {
                id: tunnel
                required property var modelData
                required property int index
                icon: "vpn_lock"
                hue: index + 4
                lobes: [8, 0, 4, 5][index % 4]
                title: modelData.name
                description: modelData.active ? Lang.t("Connected") : Lang.t("Off")
                Toggle {
                    checked: tunnel.modelData.active
                    onToggled: v => page.nmcli(["connection", v ? "up" : "down", "id", tunnel.modelData.name])
                }
            }
        }
    }
}
