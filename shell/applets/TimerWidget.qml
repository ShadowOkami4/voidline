import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// A kitchen timer: start one with a click, see it count down, stop it.
// (The launcher starts any length: "timer 12".)
// Variants (options.style): "presets", "ring" (a large ring, the minutes
// around it) and "compact" (one row of chips).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["ring", "compact"].includes(options.style) ? options.style : "presets"

    implicitWidth: look === "presets" ? 300 : (look === "ring" ? 250 : compact.implicitWidth)
    implicitHeight: look === "presets" ? column.implicitHeight : (look === "ring" ? ringLook.implicitHeight : compact.implicitHeight)

    readonly property var presets: [1, 5, 10, 15, 25, 45]

    ColumnLayout {
        id: column
        visible: root.look === "presets"
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: "timer"; size: 18; filled: Countdown.running; color: root.pal.accent }
            Label { Layout.fillWidth: true; text: Lang.t("Timer"); font.weight: Font.Bold }
        }

        RowLayout {
            visible: Countdown.running
            Layout.fillWidth: true
            spacing: 12
            Ring {
                size: 56
                level: Countdown.total > 0 ? Countdown.left / Countdown.total : 0
                tone: Countdown.left <= 10 ? Theme.error : root.pal.accent
            }
            Label {
                Layout.fillWidth: true
                text: Countdown.text
                font.pixelSize: Theme.textHeadline + 4
                font.weight: Font.Black
                font.features: ({ tnum: 1 })
                color: Countdown.left <= 10 ? Theme.error : Theme.ink
            }
            IconBtn {
                icon: "stop"
                size: 44
                tonal: true
                label: Lang.t("Stop timer")
                onClicked: Countdown.stop()
            }
        }

        Flow {
            visible: !Countdown.running
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.presets
                Pressable {
                    id: preset
                    required property int modelData
                    width: (parent.width - 12) / 3
                    height: 40
                    color: Theme.secondaryContainer
                    tint: Theme.inkOnSecondaryContainer
                    restRadius: Theme.cornerM
                    label: Lang.t("%1 min", modelData)
                    onClicked: Countdown.start(modelData * 60)
                    Label {
                        anchors.centerIn: parent
                        text: Lang.t("%1 min", preset.modelData)
                        font.weight: Font.DemiBold
                        color: Theme.inkOnSecondaryContainer
                    }
                }
            }
        }
    }

    // ---- ring ------------------------------------------------------------------------
    ColumnLayout {
        id: ringLook
        visible: root.look === "ring"
        width: parent.width
        spacing: 12
        Item {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: 150
            implicitHeight: 150
            Ring {
                anchors.fill: parent
                size: 150
                thickness: 12
                level: Countdown.running && Countdown.total > 0 ? Countdown.left / Countdown.total : 0
                tone: Countdown.running && Countdown.left <= 10 ? Theme.error : root.pal.accent
            }
            ColumnLayout {
                anchors.centerIn: parent
                spacing: 0
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: Countdown.running ? Countdown.text : "0:00"
                    font.pixelSize: Theme.textHeadline + 6
                    font.weight: Font.Black
                    font.features: ({ tnum: 1 })
                    color: Countdown.running ? (Countdown.left <= 10 ? Theme.error : Theme.ink) : Theme.inkMuted
                }
                IconBtn {
                    Layout.alignment: Qt.AlignHCenter
                    visible: Countdown.running
                    icon: "stop"
                    size: 34
                    tonal: true
                    label: Lang.t("Stop timer")
                    onClicked: Countdown.stop()
                }
            }
        }
        RowLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6
            Repeater {
                model: [1, 5, 10, 25]
                Pressable {
                    id: quick
                    required property int modelData
                    implicitWidth: 52
                    implicitHeight: 34
                    color: Theme.secondaryContainer
                    tint: Theme.inkOnSecondaryContainer
                    label: Lang.t("%1 min", modelData)
                    onClicked: Countdown.start(modelData * 60)
                    Label { anchors.centerIn: parent; text: quick.modelData + "′"; font.weight: Font.Bold; color: Theme.inkOnSecondaryContainer }
                }
            }
        }
    }

    // ---- compact: one row ----------------------------------------------------------------
    RowLayout {
        id: compact
        visible: root.look === "compact"
        spacing: 6
        MIcon { icon: "timer"; size: 22; filled: Countdown.running; color: root.pal.accent }
        Label {
            visible: Countdown.running
            text: Countdown.text
            font.pixelSize: Theme.textTitle + 2
            font.weight: Font.Black
            font.features: ({ tnum: 1 })
        }
        IconBtn { visible: Countdown.running; icon: "stop"; size: 32; tonal: true; label: Lang.t("Stop timer"); onClicked: Countdown.stop() }
        Repeater {
            model: Countdown.running ? [] : [1, 5, 10, 15, 25]
            Pressable {
                id: chip
                required property int modelData
                implicitWidth: 46
                implicitHeight: 32
                color: Theme.secondaryContainer
                tint: Theme.inkOnSecondaryContainer
                label: Lang.t("%1 min", modelData)
                onClicked: Countdown.start(modelData * 60)
                Label { anchors.centerIn: parent; text: chip.modelData + "′"; font.weight: Font.Bold; color: Theme.inkOnSecondaryContainer }
            }
        }
    }
}
