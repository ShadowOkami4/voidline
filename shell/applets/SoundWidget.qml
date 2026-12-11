import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Volume as a slider, mute, and the microphone.
Item {
    id: root
    property var options: ({})

    implicitWidth: 320
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ExpSlider {
                Layout.fillWidth: true
                icon: Audio.icon
                value: Audio.volume
                label: Lang.t("Volume")
                onMoved: v => Audio.setVolume(v)
            }
            IconBtn {
                icon: Audio.muted ? "volume_off" : "volume_up"
                size: 44
                tonal: true
                selected: Audio.muted
                label: Lang.t("Mute")
                onClicked: Audio.toggleMute()
            }
        }
        RowLayout {
            visible: root.options.mic !== false && Audio.hasMic
            Layout.fillWidth: true
            spacing: 10
            MIcon { icon: Audio.micMuted ? "mic_off" : "mic"; size: 20; color: Audio.micInUse ? Theme.error : Theme.inkMuted }
            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: Audio.micMuted ? Lang.t("Microphone off") : (Audio.micInUse ? Lang.t("Microphone in use") : Lang.t("Microphone on"))
                color: Theme.inkMuted
            }
            Toggle {
                checked: !Audio.micMuted
                label: Lang.t("Microphone")
                onToggled: v => { if (v === Audio.micMuted) Audio.toggleMic() }
            }
        }
    }
}
