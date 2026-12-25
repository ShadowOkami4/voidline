import Quickshell
import Quickshell.Networking
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The mini menus of quick settings, as the prototype draws them (MenusMock):
// Wi-Fi networks and Bluetooth devices, opened with the arrow on their
// tiles. The connected one on top as a tonal pill, then the saved ones,
// then the ones nearby. Enough for the everyday cases (join a
// known network, connect your headphones); everything else is one tap away in
// Settings.
Column {
    id: root

    // "wifi" | "bluetooth"
    property string kind: "wifi"
    signal back()

    readonly property bool wifiKind: kind === "wifi"
    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var networks: wifi ? wifi.networks.values.slice().sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength)).filter(n => n.name.length > 0) : []
    readonly property bool switchedOn: wifiKind ? Networking.wifiEnabled : Bt.on
    // Network waiting for its password.
    property var asking: null
    // Why the last Wi-Fi connection failed, in words ("" when none did).
    property string wifiIssue: ""
    function failText(name, reason) {
        const why = reason === ConnectionFailReason.NoSecrets ? Lang.t("The password is missing or wrong.")
            : reason === ConnectionFailReason.WifiAuthTimeout ? Lang.t("The network did not answer in time.")
            : reason === ConnectionFailReason.WifiNetworkLost ? Lang.t("The network went out of range.")
            : Lang.t("Could not connect.")
        return name + ": " + why
    }
    onKindChanged: asking = null

    // Scan only while the menu is open.
    onVisibleChanged: {
        if (wifi) wifi.scannerEnabled = visible && wifiKind
    }
    readonly property bool bluetoothOpen: visible && !wifiKind
    onBluetoothOpenChanged: Bt.menuOpen = bluetoothOpen
    Component.onDestruction: Bt.menuOpen = false
    Component.onCompleted: {
        Bt.menuOpen = bluetoothOpen
    }

    function bars(strength) {
        return strength > 0.75 ? "signal_wifi_4_bar" : (strength > 0.5 ? "network_wifi_3_bar"
            : (strength > 0.25 ? "network_wifi_2_bar" : "network_wifi_1_bar"))
    }

    spacing: 2

    readonly property var everything: !root.switchedOn ? [] : (root.wifiKind ? root.networks : Bt.mine.concat(Bt.nearby))
    function isMine(d) { return root.wifiKind ? !!d.known : !!(d.paired || d.bonded || d.connected) }
    readonly property var liveOnes: everything.filter(d => !!d.connected)
    readonly property var savedOnes: everything.filter(d => !d.connected && isMine(d))
    readonly property var nearOnes: everything.filter(d => !d.connected && !isMine(d))

    // ---- the switch ----
    Item {
        width: parent.width; height: 64
        Row {
            x: 0; anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            M3.IconButton { anchors.verticalCenter: parent.verticalCenter; icon: "arrow_back"; tip: Lang.t("Back"); onClicked: root.back() }
            Blob {
                anchors.verticalCenter: parent.verticalCenter
                size: 40; lobes: 7; fill: root.switchedOn ? M3.Md.primaryContainer : M3.Md.surfaceContainerHighest
                M3.Icon { anchors.centerIn: parent; name: root.wifiKind ? (root.switchedOn ? "wifi" : "wifi_off") : (root.switchedOn ? "bluetooth" : "bluetooth_disabled"); size: 22
                    color: root.switchedOn ? M3.Md.primaryContainerInk : M3.Md.surfaceVariantInk }
            }
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: root.wifiKind ? Lang.t("Wi-Fi") : "Bluetooth" }
        }
        M3.Switch {
            anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            checked: root.switchedOn
            onToggled: root.wifiKind ? (Networking.wifiEnabled = !Networking.wifiEnabled) : Bt.setOn(!Bt.on)
        }
    }

    M3.Txt {
        width: parent.width
        topPadding: 10; bottomPadding: 10
        visible: !root.switchedOn || root.everything.length === 0 || (!root.wifiKind && !!Bt.message) || (root.wifiKind && root.wifiIssue.length > 0)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        role: "bodyMedium"
        color: root.wifiKind && root.wifiIssue.length > 0 ? M3.Md.error : M3.Md.surfaceVariantInk
        text: root.wifiKind && root.wifiIssue.length > 0 ? root.wifiIssue : !root.wifiKind && Bt.message ? Bt.message : !root.switchedOn ? (root.wifiKind ? Lang.t("Wi-Fi is off") : (Bt.switching ? Lang.t("Switching on…") : Lang.t("Bluetooth is off")))
            : (root.wifiKind ? Lang.t("Looking for networks…") : Lang.t("No devices yet. Add one in Bluetooth settings."))
    }

    Flickable {
        id: list
        width: parent.width
        height: Math.min(lists.height, 400)
        visible: root.everything.length > 0
        contentHeight: lists.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        Column {
            id: lists
            width: list.width
            spacing: 2
            Repeater { model: root.liveOnes; delegate: entry }
            MenuHead { visible: root.savedOnes.length > 0; text: root.wifiKind ? Lang.t("Saved") : Lang.t("My devices") }
            Repeater { model: root.savedOnes; delegate: entry }
            MenuHead { visible: root.nearOnes.length > 0; text: Lang.t("Nearby") }
            Repeater { model: root.nearOnes; delegate: entry }
        }
    }

    Component {
        id: entry
        M3.Interactive {
            id: row
            required property var modelData
            readonly property bool wifiRow: root.wifiKind
            readonly property bool live: !!modelData.connected
            readonly property bool secured: wifiRow && modelData.security !== WifiSecurityType.Open
            readonly property bool mine: root.isMine(modelData)
            readonly property bool busy: wifiRow ? !!modelData.stateChanging : !!modelData.pairing
            // Headphones linked but with no sound output: the next step is
            // connecting the audio, not disconnecting.
            readonly property bool noAudio: !wifiRow && Bt.audioMissing(modelData)
            readonly property bool connectingAudio: !wifiRow && Bt.connectingAudio === modelData.address

            width: lists.width
            height: live ? 68 : 52
            restRadius: live ? 34 : M3.Md.cornerM
            pressedRadius: 12
            color: live ? M3.Md.secondaryContainer : "transparent"
            ink: live ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
            Behavior on color { ColorAnimation { duration: Motion.effects } }
            Connections {
                target: row.wifiRow ? row.modelData : null
                ignoreUnknownSignals: true
                function onConnectionFailed(reason) { root.wifiIssue = root.failText(row.modelData.name, reason) }
                function onConnectedChanged() { if (row.modelData.connected) root.wifiIssue = "" }
            }
            onClicked: {
                if (noAudio) { Bt.perform(modelData, "connect"); return }
                if (live) { if (wifiRow) modelData.disconnect(); else Bt.perform(modelData, "disconnect"); return }
                if (wifiRow) {
                    const s = modelData.security
                    if (mine || !secured) modelData.connect()
                    else if (s === WifiSecurityType.Wpa2Eap || s === WifiSecurityType.WpaEap || s === WifiSecurityType.Wpa3SuiteB192) Shell.openSettings("network")
                    else { root.asking = modelData; secret.forceActiveFocus() }
                } else {
                    Bt.perform(modelData, mine ? "connect" : "pair")
                }
            }

            Row {
                x: row.live ? 18 : 16; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - (tail.visible ? tail.width + 28 : 16)
                spacing: 14
                M3.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    name: row.wifiRow ? root.bars(row.modelData.signalStrength) : Bt.glyph(row.modelData)
                    filled: row.live
                    size: row.live ? 24 : 22
                    color: row.live ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 38
                    M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodyLarge"; text: row.modelData.name
                        color: row.live ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk }
                    M3.Txt {
                        visible: row.live || row.busy || row.connectingAudio
                        width: parent.width; elide: Text.ElideRight; role: "bodySmall"
                        color: row.live ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
                        text: row.connectingAudio ? Lang.t("Connecting stereo audio…")
                            : row.busy ? (row.wifiRow ? Lang.t("Connecting…") : Lang.t("Pairing…"))
                            : row.noAudio ? Lang.t("Linked, no audio  ·  tap to connect audio")
                            : Lang.t("Connected  ·  tap to disconnect")
                    }
                }
            }
            // what a tap does, or that it is connected
            Row {
                id: tail
                anchors.right: parent.right; anchors.rightMargin: row.live ? 18 : 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                visible: !row.busy
                M3.Icon { visible: row.live || (row.secured && !row.mine); anchors.verticalCenter: parent.verticalCenter
                    name: row.noAudio ? "volume_off" : row.live ? "check" : "lock"; size: row.live ? 22 : 16
                    color: row.live ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                M3.Txt { visible: !row.live; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: M3.Md.surfaceVariantInk
                    text: row.wifiRow ? (row.mine ? Lang.t("Connect") : row.secured ? "" : Lang.t("unsecured"))
                        : (row.mine ? Lang.t("Connect") : Lang.t("Pair")) }
            }
        }
    }

    // ---- the password of a new network ----
    Row {
        width: parent.width
        visible: !!root.asking && root.wifiKind
        spacing: 8
        topPadding: 8
        Rectangle {
            width: parent.width - join.width - 8
            height: 52
            radius: 16
            color: "transparent"
            border.width: 2
            border.color: M3.Md.primary
            TextInput {
                id: secret
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: M3.Md.surfaceInk
                selectionColor: M3.Md.primaryContainer
                font.family: M3.Md.font
                font.features: ({ "liga": 0, "clig": 0 })
                font.pixelSize: 16
                clip: true
                Keys.onEscapePressed: { text = ""; root.asking = null }
                onAccepted: if (text.length >= 8) join.clicked()
                M3.Txt {
                    visible: secret.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    width: parent.width
                    role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                    text: root.asking ? Lang.t("Password for ") + root.asking.name : ""
                }
            }
        }
        M3.Button {
            id: join
            anchors.verticalCenter: parent.verticalCenter
            variant: "filled"
            text: Lang.t("Join")
            enabled: secret.text.length >= 8
            onClicked: {
                if (root.asking) root.asking.connectWithPsk(secret.text)
                secret.text = ""
                root.asking = null
            }
        }
    }

    MenuSep {}
    MenuRow {
        icon: "settings"
        text: root.wifiKind ? Lang.t("Wi-Fi settings") : Lang.t("Bluetooth settings")
        chev: true
        onClicked: Shell.openSettings(root.wifiKind ? "network" : "bluetooth")
    }
}
