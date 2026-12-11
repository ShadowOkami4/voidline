import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// A kitchen timer: start one with a click, see it count down, stop it.
// (The launcher starts any length: "timer 12".)
Item {
    id: root
    property var options: ({})

    implicitWidth: 300
    implicitHeight: column.implicitHeight

    readonly property var presets: [1, 5, 10, 15, 25, 45]

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: "timer"; size: 18; filled: Countdown.running; color: Theme.primary }
            Label { Layout.fillWidth: true; text: Lang.t("Timer"); font.weight: Font.Bold }
        }

        RowLayout {
            visible: Countdown.running
            Layout.fillWidth: true
            spacing: 12
            Ring {
                size: 56
                level: Countdown.total > 0 ? Countdown.left / Countdown.total : 0
                tone: Countdown.left <= 10 ? Theme.error : Theme.primary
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
}
