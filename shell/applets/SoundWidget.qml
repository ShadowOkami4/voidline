import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Volume as a slider, mute, and the microphone. Variants (options.style):
// "sliders", "dial" (a ring with - and +) and "compact" (two buttons).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["dial", "compact"].includes(options.style) ? options.style : "sliders"
    readonly property bool mic: options.mic !== false && Audio.hasMic

    component Big: Pressable {
        id: big
        property string icon
        property string text
        property bool off: false
        implicitWidth: 120
        implicitHeight: 56
        color: off ? Theme.surfaceContainerHighest : root.pal.soft
        tint: root.pal.onSoft
        restRadius: Theme.cornerL
        Row {
            anchors.centerIn: parent
            spacing: 8
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: big.icon; size: 22; filled: !big.off; color: big.off ? Theme.inkMuted : root.pal.onSoft }
            Label { anchors.verticalCenter: parent.verticalCenter; text: big.text; font.weight: Font.Black; color: big.off ? Theme.inkMuted : root.pal.onSoft }
        }
    }

    implicitWidth: look === "sliders" ? 320 : (look === "dial" ? 260 : compact.implicitWidth)
    implicitHeight: look === "sliders" ? column.implicitHeight : (look === "dial" ? dial.implicitHeight : compact.implicitHeight)

    ColumnLayout {
        id: column
        visible: root.look === "sliders"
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

    // ---- dial ---------------------------------------------------------------------
    RowLayout {
        id: dial
        visible: root.look === "dial"
        width: parent.width
        spacing: 14
        Item {
            implicitWidth: 104
            implicitHeight: 104
            Ring {
                anchors.fill: parent
                size: 104
                thickness: 10
                level: Audio.muted ? 0 : Audio.volume
                tone: root.pal.accent
            }
            ColumnLayout {
                anchors.centerIn: parent
                spacing: -2
                MIcon { Layout.alignment: Qt.AlignHCenter; icon: Audio.icon; size: 22; color: root.pal.accent }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: Audio.muted ? "–" : Math.round(Audio.volume * 100)
                    font.pixelSize: Theme.textHeadline
                    font.weight: Font.Black
                    font.features: ({ tnum: 1 })
                }
            }
            // Scrolling over the dial turns it.
            WheelHandler { onWheel: e => Audio.setVolume(Math.max(0, Math.min(1, Audio.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05)))) }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8
            RowLayout {
                spacing: 8
                IconBtn { icon: "remove"; size: 40; tonal: true; label: Lang.t("Quieter"); onClicked: Audio.setVolume(Math.max(0, Audio.volume - 0.05)) }
                IconBtn { icon: "add"; size: 40; tonal: true; label: Lang.t("Louder"); onClicked: Audio.setVolume(Math.min(1, Audio.volume + 0.05)) }
            }
            RowLayout {
                spacing: 8
                IconBtn { icon: Audio.muted ? "volume_off" : "volume_up"; size: 40; tonal: true; selected: Audio.muted; label: Lang.t("Mute"); onClicked: Audio.toggleMute() }
                IconBtn { visible: root.mic; icon: Audio.micMuted ? "mic_off" : "mic"; size: 40; tonal: true; selected: Audio.micMuted; label: Lang.t("Microphone"); onClicked: Audio.toggleMic() }
            }
        }
    }

    // ---- compact: two buttons with their levels ------------------------------------
    RowLayout {
        id: compact
        visible: root.look === "compact"
        spacing: 8
        Big {
            icon: Audio.muted ? "volume_off" : Audio.icon
            text: Audio.muted ? Lang.t("Off") : Math.round(Audio.volume * 100) + " %"
            off: Audio.muted
            label: Lang.t("Mute")
            onClicked: Audio.toggleMute()
            WheelHandler { onWheel: e => Audio.setVolume(Math.max(0, Math.min(1, Audio.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05)))) }
        }
        Big {
            visible: root.mic
            icon: Audio.micMuted ? "mic_off" : "mic"
            text: Audio.micMuted ? Lang.t("Off") : Lang.t("On")
            off: Audio.micMuted
            label: Lang.t("Microphone")
            onClicked: Audio.toggleMic()
        }
    }
}
