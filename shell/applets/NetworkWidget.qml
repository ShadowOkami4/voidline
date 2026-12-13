import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The connection in use, and Wi-Fi on or off. Variants (options.style):
// "row", "tile" (a square with a large symbol) and "minimal" (one line).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["tile", "minimal"].includes(options.style) ? options.style : "row"
    readonly property string kindText: Network.type === "wifi" ? "Wi-Fi" : (Network.type === "ethernet" ? Lang.t("Cable") : Lang.t("Not connected"))

    implicitWidth: look === "row" ? 340 : (look === "tile" ? 190 : minimal.implicitWidth)
    implicitHeight: look === "row" ? row.implicitHeight : (look === "tile" ? tile.implicitHeight : minimal.implicitHeight)

    RowLayout {
        id: row
        visible: root.look === "row"
        width: parent.width
        spacing: 12

        Item {
            implicitWidth: 44
            implicitHeight: 44
            Blob { anchors.fill: parent; lobes: 8; fill: Network.connected ? root.pal.soft : Theme.surfaceContainerHighest }
            MIcon { anchors.centerIn: parent; icon: Network.icon; size: 22; filled: true; color: Network.connected ? root.pal.onSoft : Theme.inkMuted }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { Layout.fillWidth: true; elide: Text.ElideRight; text: Network.label; font.weight: Font.Bold }
            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Theme.textLabelS
                color: Theme.inkMuted
                text: Network.type === "wifi" ? "Wi-Fi" : (Network.type === "ethernet" ? Lang.t("Cable") : Lang.t("Not connected"))
            }
        }
        Toggle {
            visible: Network.available && Network.hasWifi
            checked: Network.wifiEnabled
            label: "Wi-Fi"
            onToggled: v => Network.setWifi(v)
        }
        IconBtn {
            icon: "settings"
            size: 40
            tonal: true
            label: Lang.t("Network")
            onClicked: Shell.openSettings("network")
        }
    }

    // ---- tile -------------------------------------------------------------------------
    ColumnLayout {
        id: tile
        visible: root.look === "tile"
        width: parent.width
        spacing: 10
        Item {
            implicitWidth: 72
            implicitHeight: 72
            Blob { anchors.fill: parent; lobes: 8; fill: Network.connected ? root.pal.accent : Theme.surfaceContainerHighest }
            MIcon { anchors.centerIn: parent; icon: Network.icon; size: 36; filled: true; color: Network.connected ? root.pal.onAccent : Theme.inkMuted }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label { Layout.fillWidth: true; elide: Text.ElideRight; text: Network.label; font.pixelSize: Theme.textTitle; font.weight: Font.Black }
            Label { text: root.kindText; font.pixelSize: Theme.textLabel; color: Theme.inkMuted }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Toggle {
                visible: Network.available && Network.hasWifi
                checked: Network.wifiEnabled
                label: "Wi-Fi"
                onToggled: v => Network.setWifi(v)
            }
            Item { Layout.fillWidth: true }
            IconBtn {
                icon: "settings"
                size: 36
                tonal: true
                label: Lang.t("Network")
                onClicked: Shell.openSettings("network")
            }
        }
    }

    // ---- minimal: one line ------------------------------------------------------------
    RowLayout {
        id: minimal
        visible: root.look === "minimal"
        spacing: 10
        MIcon { icon: Network.icon; size: 22; filled: true; color: Network.connected ? root.pal.accent : Theme.inkMuted }
        Label { text: Network.label; font.weight: Font.Bold }
        Label { text: "· " + root.kindText; color: Theme.inkMuted }
    }
}
