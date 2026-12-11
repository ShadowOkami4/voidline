import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Processor, memory and heat as three rings. /proc is read only while
// one of these is on show (`live`).
Item {
    id: root

    property bool live: visible
    property var options: ({})
    implicitWidth: 320
    implicitHeight: column.implicitHeight

    // Counts itself among the readers of Sys while live.
    property bool counted: false
    function sync() {
        if (live === counted) return
        Sys.users += live ? 1 : -1
        counted = live
    }
    onLiveChanged: sync()
    Component.onCompleted: sync()
    Component.onDestruction: if (counted) Sys.users -= 1

    readonly property var gauges: [
        { key: "cpu", icon: "memory", label: "CPU", value: Math.round(Sys.cpu * 100) + " %", level: Sys.cpu, tone: Theme.primary },
        { key: "memory", icon: "memory_alt", label: Lang.t("Memory"), value: Sys.memoryGb.toFixed(1) + " GB", level: Sys.memory, tone: Theme.tertiary },
        { key: "heat", icon: "device_thermostat", label: Lang.t("Heat"), value: Sys.temperature > 0 ? Sys.temperature + " °C" : "–", level: Math.max(0, Math.min(1, (Sys.temperature - 30) / 65)), tone: Theme.secondary }
    ].filter(g => root.options[g.key] !== false)

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: "monitoring"; size: 18; color: Theme.primary }
            Label { Layout.fillWidth: true; text: Lang.t("System load"); font.weight: Font.Bold }
            Label {
                readonly property int minutes: Math.floor(Sys.uptime / 60)
                visible: minutes > 0 && root.options.uptime !== false
                text: Lang.t("Up %1", minutes >= 60 ? Lang.t("%1 h %2 min", Math.floor(minutes / 60), minutes % 60) : Lang.t("%1 min", minutes))
                font.pixelSize: Theme.textLabelS
                color: Theme.inkMuted
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: root.gauges
                ColumnLayout {
                    id: gauge
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    spacing: 6
                    Ring {
                        Layout.alignment: Qt.AlignHCenter
                        size: 56
                        level: gauge.modelData.level
                        tone: gauge.modelData.tone
                        icon: gauge.modelData.icon
                    }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: gauge.modelData.value
                        font.weight: Font.Black
                        font.features: ({ tnum: 1 })
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.topMargin: -6
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: gauge.modelData.label
                        font.pixelSize: Theme.textLabelS
                        color: Theme.inkMuted
                    }
                }
            }
        }
    }
}
