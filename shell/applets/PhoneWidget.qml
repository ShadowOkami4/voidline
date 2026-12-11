import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Your phone through KDE Connect: its battery, send it the clipboard, ring it.
Item {
    id: root
    property var options: ({})

    implicitWidth: 300
    implicitHeight: row.implicitHeight

    readonly property var dev: Phone.main
    readonly property bool here: !!dev && dev.reachable
    // Look again when it comes on show, the regular check is slow.
    onVisibleChanged: if (visible && Phone.installed) Phone.refresh()

    RowLayout {
        id: row
        width: parent.width
        spacing: 12

        Item {
            implicitWidth: 44
            implicitHeight: 44
            Blob { anchors.fill: parent; lobes: 5; fill: root.here ? Theme.tertiaryContainer : Theme.surfaceContainerHighest }
            MIcon { anchors.centerIn: parent; icon: "smartphone"; size: 22; filled: true; color: Theme.inkOnTertiaryContainer }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.dev ? root.dev.name : Lang.t("Phone")
                font.weight: Font.Bold
            }
            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Theme.textLabelS
                color: Theme.inkMuted
                text: !Phone.installed ? Lang.t("KDE Connect is not installed")
                    : !root.dev ? Lang.t("No phone paired")
                    : !root.dev.reachable ? Lang.t("Not nearby")
                    : (root.dev.charge >= 0 ? Lang.t("%1 % battery", root.dev.charge) + (root.dev.charging ? " · " + Lang.t("charging") : "") : Lang.t("Connected"))
            }
        }
        IconBtn {
            visible: root.here
            icon: "content_paste_go"
            size: 40
            tonal: true
            label: Lang.t("Send clipboard")
            onClicked: Phone.sendClipboard(root.dev.id)
        }
        IconBtn {
            visible: root.here
            icon: "ring_volume"
            size: 40
            tonal: true
            label: Lang.t("Ring it")
            onClicked: Phone.ring(root.dev.id)
        }
        IconBtn {
            visible: !root.dev
            icon: "settings"
            size: 40
            tonal: true
            label: Lang.t("Phone settings")
            onClicked: Shell.openSettings("phone")
        }
    }
}
