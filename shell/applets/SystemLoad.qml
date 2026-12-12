import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Processor, memory and heat as three rings. /proc is read only while
// one of these is on show (`live`).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)

    property bool live: visible
    property var options: ({})
    // Variants (options.style): "rings", "bars" (one line each) and
    // "compact" (small rings in a row, no heading).
    readonly property string look: ["bars", "compact"].includes(options.style) ? options.style : "rings"
    implicitWidth: look === "compact" ? compact.implicitWidth : 320
    implicitHeight: look === "rings" ? column.implicitHeight : (look === "bars" ? bars.implicitHeight : compact.implicitHeight)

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
        { key: "cpu", icon: "memory", label: "CPU", value: Math.round(Sys.cpu * 100) + " %", level: Sys.cpu, tone: root.pal.accent },
        { key: "memory", icon: "memory_alt", label: Lang.t("Memory"), value: Sys.memoryGb.toFixed(1) + " GB", level: Sys.memory, tone: Theme.tertiary },
        { key: "heat", icon: "device_thermostat", label: Lang.t("Heat"), value: Sys.temperature > 0 ? Sys.temperature + " °C" : "–", level: Math.max(0, Math.min(1, (Sys.temperature - 30) / 65)), tone: Theme.secondary }
    ].filter(g => root.options[g.key] !== false)

    ColumnLayout {
        id: column
        visible: root.look === "rings"
        width: parent.width
        spacing: 14

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: "monitoring"; size: 18; color: root.pal.accent }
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

    // ---- bars ------------------------------------------------------------------------
    ColumnLayout {
        id: bars
        visible: root.look === "bars"
        width: parent.width
        spacing: 12
        Repeater {
            model: root.gauges
            ColumnLayout {
                id: bar
                required property var modelData
                readonly property color ink: modelData.level > 0.85 ? Theme.error : modelData.tone
                Layout.fillWidth: true
                spacing: 5
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8
                    MIcon { icon: bar.modelData.icon; size: 18; color: bar.ink }
                    Label { Layout.fillWidth: true; text: bar.modelData.label; font.weight: Font.DemiBold }
                    Label { text: bar.modelData.value; font.weight: Font.Black; font.features: ({ tnum: 1 }) }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 10
                    radius: 5
                    color: Theme.alpha(Theme.ink, 0.1)
                    Rectangle {
                        width: Math.max(height, parent.width * Math.max(0, Math.min(1, bar.modelData.level)))
                        height: parent.height
                        radius: 5
                        color: bar.ink
                        Behavior on width { NumberAnimation { duration: Motion.spatialSlow; easing.type: Easing.OutCubic } }
                    }
                }
            }
        }
    }

    // ---- compact ----------------------------------------------------------------------
    RowLayout {
        id: compact
        visible: root.look === "compact"
        spacing: 16
        Repeater {
            model: root.gauges
            RowLayout {
                id: chip
                required property var modelData
                spacing: 8
                Ring { size: 34; thickness: 4; level: chip.modelData.level; tone: chip.modelData.tone; icon: chip.modelData.icon }
                Label { text: chip.modelData.value; font.weight: Font.Black; font.features: ({ tnum: 1 }) }
            }
        }
    }
}
