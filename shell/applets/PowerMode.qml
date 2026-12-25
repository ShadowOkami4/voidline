import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower
import qs.core
import qs.services
import qs.widgets

// Power saver, balanced or performance: a thick track with a thumb that
// slides between the modes (power-profiles-daemon).
// Variants (options.style): "track", "tiles" (a tile per mode with its
// name) and "compact" (the mode now; a click moves on).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["tiles", "compact"].includes(options.style) ? options.style : "track"

    implicitWidth: look === "compact" ? compact.implicitWidth : 300
    implicitHeight: look === "track" ? column.implicitHeight : (look === "tiles" ? tiles.implicitHeight : compact.implicitHeight)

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
        visible: root.look === "track"
        width: parent.width
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: root.modeIcon(PowerProfiles.profile); size: 18; filled: true; color: root.pal.accent }
            Label { Layout.fillWidth: true; text: Lang.t("Power mode"); font.weight: Font.Bold }
            Label { text: root.modeName(PowerProfiles.profile); font.pixelSize: Theme.textLabel; color: Theme.inkMuted }
        }

        Well {
            id: track
            Layout.fillWidth: true
            implicitHeight: 52
            radius: height / 2
            readonly property int count: root.modes.length
            readonly property int at: Math.max(0, root.modes.indexOf(PowerProfiles.profile))
            readonly property real cell: (width - 8) / count

            // The thumb: on glass a slab of glass in the mode's colour that
            // slides along (and bends the wallpaper as it goes).
            Rectangle {
                id: thumb
                x: 4 + track.at * track.cell
                y: 4
                width: track.cell
                height: parent.height - 8
                radius: height / 2
                readonly property color tone: track.at === 0 ? Theme.tertiary : (track.at === track.count - 1 && track.count > 2 ? Theme.error : root.pal.accent)
                color: track.glass ? "transparent" : tone
                Behavior on x { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }
                Behavior on color { Tint {} }
                Loader {
                    anchors.fill: parent
                    active: track.glass
                    sourceComponent: GlassSlab {
                        context: track.glassContext
                        tint: thumb.tone
                        radius: thumb.radius
                        strength: 2
                    }
                }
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
                            color: seg.here ? (track.glass ? Theme.ink : root.pal.onAccent) : Theme.inkMuted
                            scale: seg.here ? 1.15 : 1
                            Behavior on scale { Spring {} }
                        }
                    }
                }
            }
        }
    }

    function modeTone(m) { return m === PowerProfile.PowerSaver ? Theme.tertiary : (m === PowerProfile.Performance ? Theme.error : root.pal.accent) }

    // ---- tiles -----------------------------------------------------------------------------
    RowLayout {
        id: tiles
        visible: root.look === "tiles"
        width: parent.width
        spacing: 8
        Repeater {
            model: root.modes
            Pressable {
                id: tile
                required property var modelData
                readonly property bool here: PowerProfiles.profile === modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 84
                color: here ? root.modeTone(modelData) : Theme.surfaceContainerHighest
                tint: here ? root.pal.onAccent : Theme.ink
                restRadius: here ? Theme.cornerXL : Theme.cornerM
                role: Accessible.RadioButton
                checkable: true
                selected: here
                label: root.modeName(modelData)
                Behavior on color { Tint {} }
                onClicked: PowerProfiles.profile = modelData
                Column {
                    anchors.centerIn: parent
                    width: parent.width - 10
                    spacing: 4
                    MIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        icon: root.modeIcon(tile.modelData)
                        size: 26
                        filled: tile.here
                        color: tile.here ? (tile.glassy ? Theme.ink : root.pal.onAccent) : Theme.inkMuted
                        scale: tile.pressed ? 0.88 : (tile.here ? 1.1 : 1)
                        Behavior on scale { Spring {} }
                    }
                    Label {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: root.modeName(tile.modelData)
                        font.pixelSize: Theme.textLabel
                        font.weight: Font.DemiBold
                        color: tile.here && !tile.glassy ? root.pal.onAccent : Theme.ink
                    }
                }
            }
        }
    }

    // ---- compact: the mode now; a click moves on -------------------------------------------
    Pressable {
        id: compact
        visible: root.look === "compact"
        implicitWidth: compactRow.implicitWidth + 28
        implicitHeight: 52
        color: root.modeTone(PowerProfiles.profile)
        tint: root.pal.onAccent
        restRadius: Theme.cornerL
        label: Lang.t("Power mode") + ": " + root.modeName(PowerProfiles.profile)
        onClicked: {
            const i = root.modes.indexOf(PowerProfiles.profile)
            PowerProfiles.profile = root.modes[(i + 1) % root.modes.length]
        }
        Behavior on color { Tint {} }
        Row {
            id: compactRow
            anchors.centerIn: parent
            spacing: 10
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: root.modeIcon(PowerProfiles.profile); filled: true; size: 24; color: compact.glassy ? Theme.ink : root.pal.onAccent }
            Label { anchors.verticalCenter: parent.verticalCenter; text: root.modeName(PowerProfiles.profile); font.weight: Font.Black; color: compact.glassy ? Theme.ink : root.pal.onAccent }
        }
    }
}
