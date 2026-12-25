import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services

// Equaliser (under Sound): six bands in front of the output in use. Each
// output keeps its own settings; the filter itself lives in Audio.qml.
ColumnLayout {
    id: page
    spacing: 32
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property string device: sink ? (sink.description || sink.nickname || sink.name || "") : ""
    function db(g) { return (g > 0 ? "+" : "") + g + " dB" }

    M3.ListGroup {
        Layout.fillWidth: true
        M3.ListItem {
            icon: "tune"; accent: 3; lobes: 5
            headline: Lang.t("Equaliser")
            supporting: Audio.eqDevice ? Lang.t("For %1 · each output keeps its own settings").arg(page.device) : Lang.t("Pick an output first.")
            toggle: true; checked: Config.eqOn
            onClicked: Config.eqOn = !Config.eqOn
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12
        enabled: Config.eqOn && !!Audio.eqDevice
        opacity: enabled ? 1 : 0.45
        M3.Section { Layout.fillWidth: true; title: Lang.t("Presets") }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: Audio.eqPresets
                M3.Chip {
                    required property var modelData
                    text: modelData.label
                    selected: Audio.eqPreset === modelData.id
                    onClicked: Audio.setEqPreset(modelData.id)
                }
            }
        }
        M3.Section { Layout.fillWidth: true; Layout.topMargin: 20; title: Lang.t("Bands") }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: bands.implicitHeight + 40
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainer
            ColumnLayout {
                id: bands
                x: 20; y: 20; width: parent.width - 40
                spacing: 14
                Repeater {
                    model: Audio.eqFreqs
                    RowLayout {
                        required property var modelData
                        required property int index
                        Layout.fillWidth: true
                        spacing: 16
                        M3.Txt { Layout.preferredWidth: 64; role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: modelData.label + " Hz" }
                        M3.Slider {
                            Layout.fillWidth: true
                            trackHeight: 24
                            step: 0.5 / 24
                            value: (Audio.eqGains[index] + 12) / 24
                            labelOf: v => page.db(Math.round((v * 24 - 12) * 2) / 2)
                            onMoved: v => Audio.setEqBand(index, v * 24 - 12)
                        }
                        M3.Txt { Layout.preferredWidth: 64; role: "labelLarge"; horizontalAlignment: Text.AlignRight; text: page.db(Audio.eqGains[index]) }
                    }
                }
            }
        }
        M3.Txt {
            Layout.fillWidth: true
            visible: Config.eqOn && !Audio.eqNode
            role: "bodySmall"; color: M3.Md.surfaceVariantInk
            text: Lang.t("Starting the equaliser …")
        }
    }
}
