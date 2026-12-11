import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.core
import qs.widgets

// Power saver, balanced or performance: a thick track with a thumb that
// slides between the modes (power-profiles-daemon).
Item {
    id: root
    property var options: ({})

    implicitWidth: 300
    implicitHeight: column.implicitHeight

    // Coolest first.
    readonly property var modes: PowerProfiles.hasPerformanceProfile
        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance] : [PowerProfile.PowerSaver, PowerProfile.Balanced]
    function modeName(m) { return m === PowerProfile.PowerSaver ? Lang.t("Power saver") : (m === PowerProfile.Performance ? Lang.t("Performance") : Lang.t("Balanced")) }
    function modeIcon(m) { return m === PowerProfile.PowerSaver ? "energy_savings_leaf" : (m === PowerProfile.Performance ? "bolt" : "balance") }
    // The next mode, round and round (the wheel and a bar click use it).
    function step(by) {
        const i = Math.max(0, modes.indexOf(PowerProfiles.profile))
        PowerProfiles.profile = modes[Math.max(0, Math.min(modes.length - 1, i + by))]
    }

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: root.modeIcon(PowerProfiles.profile); size: 18; filled: true; color: Theme.primary }
            Label { Layout.fillWidth: true; text: Lang.t("Power mode"); font.weight: Font.Bold }
            Label { text: root.modeName(PowerProfiles.profile); font.pixelSize: Theme.textLabel; color: Theme.inkMuted }
        }

        Rectangle {
            id: track
            Layout.fillWidth: true
            implicitHeight: 52
            radius: height / 2
            color: Theme.surfaceContainerHighest
            readonly property int count: root.modes.length
            readonly property int at: Math.max(0, root.modes.indexOf(PowerProfiles.profile))
            readonly property real cell: (width - 8) / count

            Rectangle {
                x: 4 + track.at * track.cell
                y: 4
                width: track.cell
                height: parent.height - 8
                radius: height / 2
                color: track.at === 0 ? Theme.tertiary : (track.at === track.count - 1 && track.count > 2 ? Theme.error : Theme.primary)
                Behavior on x { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }
                Behavior on color { Tint {} }
            }
            Row {
                x: 4
                y: 4
                Repeater {
                    model: root.modes
                    Pressable {
                        id: seg
                        required property var modelData
                        required property int index
                        readonly property bool here: track.at === index
                        width: track.cell
                        height: track.height - 8
                        color: "transparent"
                        tint: "transparent"
                        role: Accessible.RadioButton
                        checkable: true
                        selected: here
                        label: root.modeName(modelData)
                        onClicked: PowerProfiles.profile = modelData
                        MIcon {
                            anchors.centerIn: parent
                            icon: root.modeIcon(seg.modelData)
                            size: 22
                            filled: seg.here
                            color: seg.here ? Theme.inkOnPrimary : Theme.inkMuted
                            scale: seg.here ? 1.15 : 1
                            Behavior on scale { Spring {} }
                        }
                    }
                }
            }
        }
    }
}
