import Quickshell
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Bluetooth: the radio, your devices as cards, and devices nearby to pair.
ColumnLayout {
    id: page
    spacing: 24

    readonly property var adapter: Bt.adapter
    readonly property bool btOn: Bt.on
    readonly property var mine: Bt.mine
    // Devices that announce no name show their address instead
    // ("61-0A-E8-68-BD-29"); nobody can tell what those are.
    readonly property var nearby: Bt.nearby.filter(d => !/^([0-9a-f]{2}[-:]){5}[0-9a-f]{2}$/i.test(d.name))
    readonly property bool searching: btOn && !!adapter && adapter.discovering

    // Search for new devices only while this page is open.
    Component.onCompleted: { Bt.pageOpen = visible; if (!adapter) Bt.diagnose() }
    onVisibleChanged: Bt.pageOpen = visible
    Component.onDestruction: Bt.pageOpen = false

    // The device whose "Forget" was clicked once; a second click forgets it.
    property var forgetting: null
    Timer { id: disarm; interval: 3000; onTriggered: page.forgetting = null }

    function busy(d) { return d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting }
    function status(d) {
        if (d.state === BluetoothDeviceState.Connecting) return Lang.t("Connecting…")
        if (d.state === BluetoothDeviceState.Disconnecting) return Lang.t("Disconnecting…")
        return d.connected ? Lang.t("Connected") : Lang.t("Not connected")
    }

    // ---- the radio ---------------------------------------------------------------------
    HeroCard {
        icon: !page.adapter ? "bluetooth_disabled" : (page.btOn ? (Bt.connected.length > 0 ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled")
        lobes: 8
        active: page.btOn
        busy: page.searching || Bt.switching
        title: "Bluetooth"
        subtitle: Bt.message || (!page.adapter ? Lang.t("No Bluetooth adapter found")
            : Bt.switching ? Lang.t("Switching on…")
            : !page.btOn ? Lang.t("Off. Switch it on to use headphones, mice, keyboards and controllers.")
            : Bt.connected.length === 1 ? Lang.t("On  ·  connected to %1", Bt.connected[0].name)
            : Bt.connected.length > 1 ? Lang.t("On  ·  %1 devices connected", Bt.connected.length)
            : Lang.t("On  ·  nothing connected"))
        Toggle {
            visible: !!page.adapter
            checked: page.btOn
            onToggled: v => Bt.setOn(v)
        }
    }

    SegGroup {
        visible: Bt.adapters.length > 1
        SegItem {
            icon: "bluetooth"
            title: Lang.t("Bluetooth controller")
            Dropdown {
                width: 240
                value: Bt.adapter?.adapterId || ""
                options: Bt.adapters.map(a => ({value: a.adapterId, label: a.name + " · " + a.adapterId}))
                onPicked: v => Bt.selected = v
            }
        }
    }

    SegGroup {
        visible: page.btOn
        SegItem {
            icon: "visibility"
            hue: 1
            lobes: 4
            title: Lang.t("Visible to other devices")
            description: Lang.t("Phones and other computers find this one as “%1”.", page.adapter ? page.adapter.name : "")
            Toggle {
                checked: !!page.adapter && page.adapter.discoverable
                onToggled: v => page.adapter.discoverable = v
            }
        }
    }

    // ---- your devices --------------------------------------------------------------------
    ColumnLayout {
        visible: page.btOn && page.mine.length > 0
        Layout.fillWidth: true
        spacing: 10

        Label {
            Layout.leftMargin: 8
            text: Lang.t("Your devices")
            font.pixelSize: Theme.textBody
            font.weight: Font.Bold
            color: Theme.primary
        }

        GridLayout {
            Layout.fillWidth: true
            columns: page.width > 620 ? 2 : 1
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: page.mine
                Rectangle {
                    id: card
                    required property var modelData
                    readonly property bool on: modelData.connected
                    readonly property bool arming: page.forgetting === modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 164
                    radius: Theme.cornerXL
                    color: on ? Theme.secondaryContainer : Theme.surfaceContainerHigh
                    Behavior on color { ColorAnimation { duration: Motion.effects } }

                    readonly property color ink: on ? Theme.inkOnSecondaryContainer : Theme.ink

                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 18
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 14
                            Item {
                                implicitWidth: 48
                                implicitHeight: 48
                                Blob {
                                    anchors.fill: parent
                                    lobes: card.on ? 8 : 0
                                    fill: card.on ? Theme.primary : Theme.surfaceContainerHighest
                                    RotationAnimator on rotation {
                                        running: page.busy(card.modelData)
                                        from: 0
                                        to: 360
                                        duration: 3000
                                        loops: Animation.Infinite
                                    }
                                }
                                MIcon {
                                    anchors.centerIn: parent
                                    icon: Bt.glyph(card.modelData)
                                    size: 24
                                    filled: true
                                    color: card.on ? Theme.inkOnPrimary : Theme.inkMuted
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1
                                Label {
                                    Layout.fillWidth: true
                                    text: card.modelData.name
                                    elide: Text.ElideRight
                                    font.pixelSize: Theme.textTitle
                                    font.weight: Font.Bold
                                    color: card.ink
                                }
                                Label {
                                    Layout.fillWidth: true
                                    text: page.status(card.modelData)
                                    elide: Text.ElideRight
                                    font.pixelSize: Theme.textLabel + 1
                                    color: card.on ? Theme.alpha(Theme.inkOnSecondaryContainer, 0.8) : Theme.inkMuted
                                }
                            }
                            // Battery, when the device reports it.
                            Rectangle {
                                visible: card.modelData.batteryAvailable
                                implicitWidth: level.implicitWidth + 34
                                implicitHeight: 28
                                radius: 14
                                color: Theme.alpha(card.ink, 0.10)
                                MIcon {
                                    x: 8
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: card.modelData.battery < 0.2 ? "battery_alert" : "battery_full"
                                    size: 16
                                    filled: true
                                    color: card.modelData.battery < 0.2 ? Theme.error : card.ink
                                }
                                Label {
                                    id: level
                                    x: 26
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: Math.round(card.modelData.battery * 100) + "%"
                                    font.pixelSize: Theme.textLabel
                                    font.weight: Font.Bold
                                    color: card.ink
                                }
                            }
                        }

                        Item { Layout.fillHeight: true }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Pressable {
                                Layout.fillWidth: true
                                implicitHeight: 44
                                enabledInput: !page.busy(card.modelData)
                                opacity: enabledInput ? 1 : 0.6
                                color: card.on ? Theme.alpha(Theme.inkOnSecondaryContainer, 0.12) : Theme.primary
                                tint: card.on ? Theme.inkOnSecondaryContainer : Theme.inkOnPrimary
                                onClicked: Bt.perform(card.modelData, card.on ? "disconnect" : "connect")
                                Label {
                                    anchors.centerIn: parent
                                    text: card.on ? Lang.t("Disconnect") : Lang.t("Connect")
                                    font.weight: Font.Bold
                                    color: card.on ? Theme.inkOnSecondaryContainer : Theme.inkOnPrimary
                                }
                            }
                            Pressable {
                                implicitWidth: card.arming ? 132 : 44
                                implicitHeight: 44
                                color: card.arming ? Theme.errorContainer : Theme.alpha(card.ink, 0.08)
                                tint: card.arming ? Theme.inkOnErrorContainer : card.ink
                                Behavior on implicitWidth { Spring {} }
                                onClicked: {
                                    if (card.arming) { page.forgetting = null; card.modelData.forget() }
                                    else { page.forgetting = card.modelData; disarm.restart() }
                                }
                                Row {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    MIcon {
                                        anchors.verticalCenter: parent.verticalCenter
                                        icon: "delete"
                                        size: 20
                                        color: card.arming ? Theme.inkOnErrorContainer : card.ink
                                    }
                                    Label {
                                        anchors.verticalCenter: parent.verticalCenter
                                        visible: card.arming
                                        text: Lang.t("Forget")
                                        font.weight: Font.Bold
                                        color: Theme.inkOnErrorContainer
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- nearby ----------------------------------------------------------------------------
    SegGroup {
        visible: page.btOn
        title: Lang.t("Add a device")

        SegItem {
            icon: "bluetooth_searching"
            hue: 3
            lobes: 5
            title: page.searching ? Lang.t("Looking for devices…") : Lang.t("Not searching")
            description: Lang.t("Put the device into pairing mode: usually a long press on its power or Bluetooth button until a light blinks.")
            Item {
                visible: page.searching
                implicitWidth: 28
                implicitHeight: 28
                Blob {
                    anchors.fill: parent
                    lobes: 6
                    fill: Theme.primary
                    RotationAnimator on rotation { running: page.searching; from: 0; to: 360; duration: 2400; loops: Animation.Infinite }
                }
            }
        }

        Repeater {
            model: page.nearby
            SegItem {
                id: near
                required property var modelData
                icon: Bt.glyph(modelData)
                hue: 4
                lobes: 0
                title: modelData.name
                description: modelData.pairing ? Lang.t("Pairing… Confirm on the device if it asks.") : ""
                clickable: !modelData.pairing
                onClicked: Bt.perform(modelData, "pair")
                Pressable {
                    width: 96
                    height: 40
                    color: near.modelData.pairing ? Theme.surfaceContainerHighest : Theme.primary
                    tint: near.modelData.pairing ? Theme.ink : Theme.inkOnPrimary
                    enabledInput: !near.modelData.pairing
                    onClicked: Bt.perform(near.modelData, "pair")
                    Label {
                        anchors.centerIn: parent
                        text: near.modelData.pairing ? "…" : Lang.t("Pair")
                        font.weight: Font.Bold
                        color: near.modelData.pairing ? Theme.ink : Theme.inkOnPrimary
                    }
                }
            }
        }
    }
}
