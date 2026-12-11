import QtQuick
import Quickshell.Services.UPower
import qs.core
import qs.services
import qs.widgets

// The widgets chosen for the bar, small, in the order of the widgets file.
// A click opens the full widget in a panel; the wheel changes the power mode.
// `contained` gives each one a pill (Voidline); the other styles draw them
// flat like the status icons next to them.
Row {
    id: root

    required property var screen
    property bool contained: true
    property int chipHeight: 30

    spacing: 8
    visible: Widgets.bar.length > 0

    Repeater {
        model: Widgets.bar

        Pressable {
            id: chip
            required property string modelData
            readonly property var info: Widgets.info(modelData)
            readonly property color ink: selected ? Theme.inkOnPrimaryContainer : Theme.inkMuted

            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            implicitWidth: content.implicitWidth + (root.contained ? 22 : 12)
            implicitHeight: root.chipHeight
            selected: Shell.panel === "widget" && Shell.widgetKind === modelData
            color: selected ? Theme.primaryContainer : (root.contained ? Theme.surfaceContainerHigh : "transparent")
            restRadius: selected ? Theme.cornerM : Theme.cornerFull
            Behavior on color { Tint {} }
            label: (info ? info.label : "") + (modelData === "power" ? ", " + power.modeName(PowerProfiles.profile)
                : (A11y.textIn(chip).length > 0 ? ", " + A11y.textIn(chip) : ""))
            wheelEnabled: modelData === "power"
            onClicked: Shell.openWidget(modelData, root.screen)
            property real wheelSum: 0
            onWheel: wheel => {
                wheelSum += wheel.angleDelta.y
                const notches = Math.trunc(wheelSum / 120)
                if (notches === 0) return
                wheelSum -= notches * 120
                power.step(notches > 0 ? 1 : -1)
            }

            Item {
                id: content
                anchors.centerIn: parent
                implicitWidth: shown ? shown.implicitWidth : 0
                implicitHeight: shown ? shown.implicitHeight : 0
                readonly property Item shown: chip.modelData === "system" ? load : (chip.modelData === "power" ? powerIcon : phone)

                // CPU and memory as small rings with their numbers.
                Row {
                    id: load
                    visible: chip.modelData === "system"
                    anchors.centerIn: parent
                    spacing: 5
                    // Reads /proc only while it is in a bar.
                    property bool counted: false
                    function sync() {
                        if (visible === counted) return
                        Sys.users += visible ? 1 : -1
                        counted = visible
                    }
                    onVisibleChanged: sync()
                    Component.onCompleted: sync()
                    Component.onDestruction: if (counted) Sys.users -= 1

                    Ring { anchors.verticalCenter: parent.verticalCenter; size: 16; thickness: 3; level: Sys.cpu; tone: Theme.primary }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(Sys.cpu * 100) + "%"
                        font.pixelSize: Theme.textLabel
                        font.weight: Font.DemiBold
                        font.features: ({ tnum: 1 })
                        color: chip.ink
                    }
                    Item { width: 2; height: 1 }
                    Ring { anchors.verticalCenter: parent.verticalCenter; size: 16; thickness: 3; level: Sys.memory; tone: Theme.tertiary }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Math.round(Sys.memory * 100) + "%"
                        font.pixelSize: Theme.textLabel
                        font.weight: Font.DemiBold
                        font.features: ({ tnum: 1 })
                        color: chip.ink
                    }
                }

                MIcon {
                    id: powerIcon
                    visible: chip.modelData === "power"
                    anchors.centerIn: parent
                    icon: power.modeIcon(PowerProfiles.profile)
                    filled: true
                    size: 17
                    color: PowerProfiles.profile === PowerProfile.Performance ? Theme.error
                        : (PowerProfiles.profile === PowerProfile.PowerSaver ? Theme.tertiary : chip.ink)
                }

                // The phone and its battery; faint while it is away.
                Row {
                    id: phone
                    visible: chip.modelData === "phone"
                    anchors.centerIn: parent
                    spacing: 3
                    readonly property var dev: Phone.main
                    readonly property bool here: !!dev && dev.reachable
                    opacity: here ? 1 : 0.5
                    MIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "smartphone"
                        filled: phone.here
                        size: 17
                        color: phone.here && phone.dev.charge >= 0 && phone.dev.charge <= 15 && !phone.dev.charging ? Theme.error : chip.ink
                    }
                    Label {
                        visible: phone.here && phone.dev.charge >= 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: phone.here ? phone.dev.charge + "%" : ""
                        font.pixelSize: Theme.textLabel
                        font.weight: Font.DemiBold
                        color: chip.ink
                    }
                }
            }
        }
    }

    // Names and steps of the power modes, shared with the full widget.
    PowerMode { id: power; visible: false; width: 0; height: 0 }
}
