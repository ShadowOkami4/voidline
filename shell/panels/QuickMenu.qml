import Quickshell
import Quickshell.Networking
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The mini menus of quick settings: Wi-Fi networks and Bluetooth devices,
// opened with the arrow on their tiles. Enough for the everyday cases (join a
// known network, connect your headphones); everything else is one tap away in
// Settings.
ColumnLayout {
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

    spacing: 12

    RowLayout {
        Layout.fillWidth: true
        spacing: 8
        IconBtn { icon: "arrow_back"; size: 44; tonal: true; onClicked: root.back() }
        Label {
            Layout.fillWidth: true
            leftPadding: 6
            text: root.wifiKind ? Lang.t("Wi-Fi") : "Bluetooth"
            font.pixelSize: Theme.textHeadline
            font.weight: Font.Black
        }
        Toggle {
            checked: root.switchedOn
            onToggled: v => root.wifiKind ? (Networking.wifiEnabled = v) : Bt.setOn(v)
        }
    }

    Label {
        Layout.fillWidth: true
        Layout.topMargin: 10
        Layout.bottomMargin: 10
        visible: !root.switchedOn || list.count === 0 || (!root.wifiKind && !!Bt.message)
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.Wrap
        color: Theme.inkMuted
        text: !root.wifiKind && Bt.message ? Bt.message : !root.switchedOn ? (root.wifiKind ? Lang.t("Wi-Fi is off") : (Bt.switching ? Lang.t("Switching on…") : Lang.t("Bluetooth is off")))
            : (root.wifiKind ? Lang.t("Looking for networks…") : Lang.t("No devices yet. Add one in Bluetooth settings."))
    }

    ListView {
        id: list
        Layout.fillWidth: true
        implicitHeight: Math.min(contentHeight, 330)
        visible: root.switchedOn && count > 0
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        SettingsWheel { view: list }
        model: !root.switchedOn ? [] : (root.wifiKind ? root.networks : Bt.mine.concat(Bt.nearby))

        delegate: Pressable {
            id: row
            required property var modelData
            readonly property bool wifiRow: root.wifiKind
            readonly property bool live: !!modelData.connected
            readonly property bool secured: wifiRow && modelData.security !== WifiSecurityType.Open
            readonly property bool mine: wifiRow ? !!modelData.known : !!(modelData.paired || modelData.bonded || modelData.connected)
            readonly property bool busy: wifiRow ? !!modelData.stateChanging : !!modelData.pairing

            width: list.width
            height: 56
            color: live ? Theme.secondaryContainer : Theme.surfaceContainerHighest
            restRadius: live ? Theme.cornerFull : Theme.cornerL
            pressedRadius: Theme.cornerM
            Behavior on color { Tint {} }
            onClicked: {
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

            MIcon {
                id: glyph
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                icon: row.wifiRow ? root.bars(row.modelData.signalStrength) : Bt.glyph(row.modelData)
                filled: row.live
                size: 22
                color: row.live ? Theme.inkOnSecondaryContainer : Theme.ink
            }
            Column {
                anchors.left: glyph.right
                anchors.leftMargin: 14
                anchors.right: tail.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                Label {
                    width: parent.width
                    elide: Text.ElideRight
                    text: row.modelData.name
                    font.weight: row.live ? Font.Bold : Font.DemiBold
                    color: row.live ? Theme.inkOnSecondaryContainer : Theme.ink
                }
                Label {
                    width: parent.width
                    elide: Text.ElideRight
                    font.pixelSize: Theme.textLabelS
                    color: row.live ? Theme.inkOnSecondaryContainer : Theme.inkMuted
                    text: row.busy ? (row.wifiRow ? Lang.t("Connecting…") : Lang.t("Pairing…"))
                        : (row.live ? Lang.t("Connected  ·  tap to disconnect")
                            : (row.wifiRow ? (row.mine ? Lang.t("Saved") : (row.secured ? Lang.t("Needs a password") : Lang.t("Open")))
                                : (row.mine ? Lang.t("Tap to connect") : Lang.t("New  ·  tap to pair"))))
                }
            }
            MIcon {
                id: tail
                anchors.right: parent.right
                anchors.rightMargin: 18
                anchors.verticalCenter: parent.verticalCenter
                visible: row.live || (row.secured && !row.mine)
                icon: row.live ? "check" : "lock"
                size: 18
                color: row.live ? Theme.inkOnSecondaryContainer : Theme.inkMuted
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: !!root.asking && root.wifiKind
        spacing: 6
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 48
            radius: Theme.cornerM
            color: Theme.surfaceContainerHighest
            border.width: 2
            border.color: Theme.primary
            TextInput {
                id: secret
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                verticalAlignment: TextInput.AlignVCenter
                echoMode: TextInput.Password
                color: Theme.ink
                selectionColor: Theme.primaryContainer
                font.family: Theme.font
                font.features: ({ "liga": 0, "clig": 0 })
                font.pixelSize: Theme.textBody
                clip: true
                Keys.onEscapePressed: { text = ""; root.asking = null }
                onAccepted: if (text.length >= 8) join.clicked(null)
                Label {
                    visible: secret.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    elide: Text.ElideRight
                    width: parent.width
                    text: root.asking ? Lang.t("Password for ") + root.asking.name : ""
                    color: Theme.inkMuted
                }
            }
        }
        Pressable {
            id: join
            implicitWidth: 76
            implicitHeight: 48
            enabledInput: secret.text.length >= 8
            opacity: enabledInput ? 1 : 0.5
            color: Theme.primary
            tint: Theme.inkOnPrimary
            onClicked: {
                if (root.asking) root.asking.connectWithPsk(secret.text)
                secret.text = ""
                root.asking = null
            }
            Label { anchors.centerIn: parent; text: Lang.t("Join"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
        }
    }

    Pressable {
        Layout.fillWidth: true
        implicitHeight: 48
        color: Theme.surfaceContainerHigh
        onClicked: Shell.openSettings(root.wifiKind ? "network" : "bluetooth")
        Label {
            anchors.centerIn: parent
            text: root.wifiKind ? Lang.t("Network settings") : Lang.t("Bluetooth settings")
            font.weight: Font.DemiBold
        }
    }
}
