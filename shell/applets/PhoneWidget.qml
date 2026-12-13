import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Your phone through KDE Connect: its battery, send it the clipboard, ring it.
// Variants (options.style): "row" and "card" (the phone large, with its
// battery as a bar and wide buttons).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: options.style === "card" ? "card" : "row"

    implicitWidth: look === "card" ? 240 : 300
    implicitHeight: look === "card" ? card.implicitHeight : row.implicitHeight

    readonly property var dev: Phone.main
    readonly property bool here: !!dev && dev.reachable
    // Look again when it comes on show, the regular check is slow.
    onVisibleChanged: if (visible && Phone.installed) Phone.refresh()

    readonly property string status: !Phone.installed ? Lang.t("KDE Connect is not installed")
        : !dev ? Lang.t("No phone paired")
        : !dev.reachable ? Lang.t("Not nearby")
        : (dev.charge >= 0 ? Lang.t("%1 % battery", dev.charge) + (dev.charging ? " · " + Lang.t("charging") : "") : Lang.t("Connected"))

    RowLayout {
        id: row
        visible: root.look === "row"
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
                horizontalAlignment: Text.AlignLeft
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: root.dev ? root.dev.name : Lang.t("Phone")
                font.weight: Font.Bold
            }
            Label {
                horizontalAlignment: Text.AlignLeft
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

    // ---- card ---------------------------------------------------------------------------
    ColumnLayout {
        id: card
        visible: root.look === "card"
        width: parent.width
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Item {
                implicitWidth: 60
                implicitHeight: 60
                Blob { anchors.fill: parent; lobes: 5; fill: root.here ? Theme.tertiary : Theme.surfaceContainerHighest }
                MIcon { anchors.centerIn: parent; icon: "smartphone"; size: 30; filled: true; color: root.here ? root.pal.onAccent : Theme.inkMuted }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; elide: Text.ElideRight; text: root.dev ? root.dev.name : Lang.t("Phone"); font.pixelSize: Theme.textTitle; font.weight: Font.Black }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; elide: Text.ElideRight; text: root.status; font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
            }
        }
        Rectangle {
            visible: root.here && root.dev.charge >= 0
            Layout.fillWidth: true
            implicitHeight: 10
            radius: 5
            color: Theme.alpha(Theme.ink, 0.1)
            Rectangle {
                width: parent.width * Math.max(0, Math.min(1, (root.dev ? root.dev.charge : 0) / 100))
                height: parent.height
                radius: 5
                color: Theme.tertiary
            }
        }
        RowLayout {
            visible: root.here
            Layout.fillWidth: true
            spacing: 8
            Pressable {
                Layout.fillWidth: true
                implicitHeight: 40
                color: Theme.secondaryContainer
                tint: Theme.inkOnSecondaryContainer
                label: Lang.t("Send clipboard")
                onClicked: Phone.sendClipboard(root.dev.id)
                MIcon { anchors.centerIn: parent; icon: "content_paste_go"; size: 20; color: Theme.inkOnSecondaryContainer }
            }
            Pressable {
                Layout.fillWidth: true
                implicitHeight: 40
                color: Theme.secondaryContainer
                tint: Theme.inkOnSecondaryContainer
                label: Lang.t("Ring it")
                onClicked: Phone.ring(root.dev.id)
                MIcon { anchors.centerIn: parent; icon: "ring_volume"; size: 20; color: Theme.inkOnSecondaryContainer }
            }
        }
    }
}
