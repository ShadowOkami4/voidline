import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The connection in use, and Wi-Fi on or off.
Item {
    id: root
    property var options: ({})

    implicitWidth: 340
    implicitHeight: row.implicitHeight

    RowLayout {
        id: row
        width: parent.width
        spacing: 12

        Item {
            implicitWidth: 44
            implicitHeight: 44
            Blob { anchors.fill: parent; lobes: 8; fill: Network.connected ? Theme.primaryContainer : Theme.surfaceContainerHighest }
            MIcon { anchors.centerIn: parent; icon: Network.icon; size: 22; filled: true; color: Network.connected ? Theme.inkOnPrimaryContainer : Theme.inkMuted }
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
            visible: Network.available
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
}
