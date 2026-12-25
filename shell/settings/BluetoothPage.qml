import Quickshell
import Quickshell.Bluetooth
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Bluetooth: the radio as the page's hero, your devices as tiles (battery in
// the corner, connect and forget below), and devices nearby to pair, with
// three breathing dots while it searches.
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

    function busy(d) { return d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting || Bt.connectingAudio === d.address }
    function status(d) {
        if (d.state === BluetoothDeviceState.Connecting) return Lang.t("Connecting…")
        if (d.state === BluetoothDeviceState.Disconnecting) return Lang.t("Disconnecting…")
        if (Bt.connectingAudio === d.address) return Lang.t("Connecting stereo audio…")
        if (Bt.audioMissing(d)) return Lang.t("Bluetooth linked · audio unavailable")
        return d.connected ? Lang.t("Connected") : Lang.t("Not connected")
    }

    // ---- the radio ---------------------------------------------------------------------
    M3.Hero {
        Layout.fillWidth: true
        variant: page.btOn ? "primary" : "filled"
        icon: !page.adapter ? "bluetooth_disabled" : (page.btOn ? (Bt.connected.length > 0 ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled")
        label: "Bluetooth"
        big: !page.adapter ? Lang.t("No adapter") : Bt.switching ? Lang.t("Switching on…") : !page.btOn ? Lang.t("Off")
            : Bt.connected.length === 1 ? Bt.connected[0].name
            : Bt.connected.length > 1 ? Lang.t("%1 devices", Bt.connected.length) : Lang.t("On")
        text: Bt.message || (!page.adapter ? Lang.t("No Bluetooth adapter found")
            : !page.btOn ? Lang.t("Off. Switch it on to use headphones, mice, keyboards and controllers.")
            : Bt.connected.length > 0 ? Lang.t("Connected") : Lang.t("Nothing connected"))
        sideWidth: 0.3
        slotHeight: 56
        M3.Switch {
            visible: !!page.adapter
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            checked: page.btOn
            onToggled: Bt.setOn(!page.btOn)
        }
    }

    M3.ListGroup {
        visible: page.btOn || Bt.adapters.length > 1
        Layout.fillWidth: true
        M3.ListItem {
            width: parent?.width ?? 0
            visible: Bt.adapters.length > 1
            icon: "bluetooth"; accent: 0; lobes: 8
            headline: Lang.t("Bluetooth controller")
            trailing: Component {
                Dropdown {
                    width: 240
                    value: Bt.adapter?.adapterId || ""
                    options: Bt.adapters.map(a => ({value: a.adapterId, label: a.name + " · " + a.adapterId}))
                    onPicked: v => Bt.selected = v
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            visible: page.btOn
            icon: "visibility"; accent: 1; lobes: 4
            headline: Lang.t("Visible to other devices")
            supporting: Lang.t("Phones and other computers find this one as “%1”.", page.adapter ? page.adapter.name : "")
            toggle: true
            checked: !!page.adapter && page.adapter.discoverable
            onClicked: if (page.adapter) page.adapter.discoverable = !page.adapter.discoverable
        }
    }

    // ---- your devices --------------------------------------------------------------------
    ColumnLayout {
        visible: page.btOn && page.mine.length > 0
        Layout.fillWidth: true
        spacing: 8
        M3.Txt { Layout.leftMargin: 16; role: "titleSmall"; text: Lang.t("Your devices"); color: M3.Md.primary }
        GridLayout {
            id: tiles
            Layout.fillWidth: true
            columns: page.width >= 860 ? 3 : (page.width >= 520 ? 2 : 1)
            columnSpacing: 12
            rowSpacing: 12
            Repeater {
                model: page.mine
                Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property bool on: Bt.ready(modelData)
                    readonly property bool arming: page.forgetting === modelData
                    readonly property bool low: modelData.batteryAvailable && modelData.battery < 0.2
                    readonly property color ink: on ? M3.Md.primaryContainerInk : low ? M3.Md.errorContainerInk : M3.Md.surfaceInk
                    Layout.fillWidth: true
                    Layout.maximumWidth: Math.floor((page.width - tiles.columnSpacing * (tiles.columns - 1)) / tiles.columns)
                    implicitHeight: 196
                    radius: on ? M3.Md.cornerXXL : M3.Md.cornerXL
                    color: on ? M3.Md.primaryContainer : low ? M3.Md.errorContainer : M3.Md.surfaceContainer
                    Behavior on color { ColorAnimation { duration: M3.Md.medium2 } }
                    Behavior on radius { NumberAnimation { duration: M3.Md.medium2 } }

                    Blob {
                        x: 20; y: 20; size: 52
                        lobes: card.on ? 9 : [8, 5, 4, 0][card.index % 4]
                        fill: card.on ? M3.Md.primary : card.low ? M3.Md.error : M3.Md.surfaceContainerHighest
                        RotationAnimator on rotation { running: page.busy(card.modelData); from: 0; to: 360; duration: 3000; loops: Animation.Infinite }
                    }
                    M3.Icon {
                        x: 20 + 26 - size / 2; y: 20 + 26 - size / 2; size: 26
                        name: Bt.glyph(card.modelData); filled: true
                        color: card.on ? M3.Md.primaryInk : card.low ? M3.Md.errorInk : M3.Md.surfaceVariantInk
                    }
                    // Battery as a number in the corner, when the device reports it.
                    M3.Txt {
                        visible: card.modelData.batteryAvailable
                        anchors { right: parent.right; top: parent.top; margins: 20 }
                        role: "titleLarge"; emphasized: true
                        text: Math.round(card.modelData.battery * 100) + " %"
                        color: card.ink
                    }
                    Column {
                        x: 20; y: 84
                        width: parent.width - 40
                        M3.Txt { width: parent.width; role: "titleMedium"; emphasized: true; text: card.modelData.name; color: card.ink; elide: Text.ElideRight }
                        M3.Txt { width: parent.width; role: "bodySmall"; color: card.ink; opacity: 0.8; elide: Text.ElideRight
                            text: card.low && !card.on ? Lang.t("Almost empty, charge it soon") : page.status(card.modelData) }
                    }
                    RowLayout {
                        x: 16; width: parent.width - 32
                        anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                        spacing: 8
                        M3.Button {
                            Layout.fillWidth: true
                            visible: !card.arming
                            variant: card.on ? "tonal" : "filled"
                            interactive: !page.busy(card.modelData)
                            opacity: interactive ? 1 : 0.6
                            text: page.busy(card.modelData) ? "…" : card.on ? Lang.t("Disconnect") : Bt.audioMissing(card.modelData) ? Lang.t("Connect audio") : Lang.t("Connect")
                            onClicked: Bt.perform(card.modelData, card.on ? "disconnect" : "connect")
                        }
                        M3.Button {
                            Layout.fillWidth: card.arming
                            variant: card.arming ? "filled" : "text"
                            color: card.arming ? M3.Md.errorContainer : "transparent"
                            content: card.arming ? M3.Md.errorContainerInk : card.ink
                            icon: "delete"
                            text: card.arming ? Lang.t("Forget") : ""
                            tip: Lang.t("Forget")
                            onClicked: {
                                if (card.arming) { page.forgetting = null; card.modelData.forget() }
                                else { page.forgetting = card.modelData; disarm.restart() }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- nearby ----------------------------------------------------------------------------
    ColumnLayout {
        visible: page.btOn
        Layout.fillWidth: true
        spacing: 8
        M3.Txt { Layout.leftMargin: 16; role: "titleSmall"; text: Lang.t("Add a device"); color: M3.Md.primary }
        // While it searches: three dots that breathe, and how to get a device found.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: hint.implicitHeight + 32
            radius: M3.Md.cornerL
            color: M3.Md.surfaceContainerLow
            border.width: 1
            border.color: M3.Md.outlineVariant
            Row {
                id: dots
                x: 20
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        width: 8; height: 8; radius: 4
                        color: page.searching ? M3.Md.primary : M3.Md.outline
                        SequentialAnimation on opacity {
                            running: page.searching; loops: Animation.Infinite
                            PauseAnimation { duration: index * 160 }
                            NumberAnimation { to: 0.2; duration: 420 }
                            NumberAnimation { to: 1; duration: 420 }
                        }
                    }
                }
            }
            Column {
                id: hint
                x: dots.x + dots.width + 16
                width: parent.width - x - 20
                anchors.verticalCenter: parent.verticalCenter
                M3.Txt { width: parent.width; role: "bodyLarge"; text: page.searching ? Lang.t("Looking for devices…") : Lang.t("Not searching") }
                M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                    text: Lang.t("Put the device into pairing mode: usually a long press on its power or Bluetooth button until a light blinks.") }
            }
        }
        M3.ListGroup {
            visible: page.nearby.length > 0
            Layout.fillWidth: true
            Repeater {
                model: page.nearby
                M3.ListItem {
                    id: near
                    required property var modelData
                    width: parent?.width ?? 0
                    icon: Bt.glyph(modelData); accent: 4; lobes: 0
                    headline: modelData.name
                    supporting: modelData.pairing ? Lang.t("Pairing… Confirm on the device if it asks.") : ""
                    onClicked: if (!modelData.pairing) Bt.perform(modelData, "pair")
                    trailing: Component {
                        M3.Button {
                            variant: near.modelData.pairing ? "tonal" : "filled"
                            interactive: !near.modelData.pairing
                            text: near.modelData.pairing ? "…" : Lang.t("Pair")
                            onClicked: Bt.perform(near.modelData, "pair")
                        }
                    }
                }
            }
        }
    }
}
