import Quickshell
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

    // Small text as the status icons have it.
    component Small: Label {
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Theme.textLabel
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }

    Repeater {
        model: Widgets.bar

        Pressable {
            id: chip
            required property string modelData
            readonly property var info: Widgets.info(modelData)
            readonly property var options: Widgets.barOptions(modelData)
            readonly property color ink: selected ? Theme.inkOnPrimaryContainer : Theme.inkMuted

            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            implicitWidth: (content.item ? content.item.implicitWidth : 0) + (root.contained ? 22 : 12)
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

            Loader {
                id: content
                anchors.centerIn: parent
                readonly property var chips: ({ system: load, power: mode, phone: phone, weather: weather, media: media, calendar: agenda, timer: timer })
                sourceComponent: chips[chip.modelData] ?? null
            }

            // Processor, memory and heat as small rings with their numbers.
            Component {
                id: load
                Row {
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

                    Repeater {
                        model: [
                            { key: "cpu", level: Sys.cpu, tone: Theme.primary, text: Math.round(Sys.cpu * 100) + "%" },
                            { key: "memory", level: Sys.memory, tone: Theme.tertiary, text: Math.round(Sys.memory * 100) + "%" },
                            { key: "heat", level: Math.max(0, Math.min(1, (Sys.temperature - 30) / 65)), tone: Theme.secondary, text: Sys.temperature > 0 ? Sys.temperature + "°" : "–" }
                        ].filter(g => chip.options[g.key] !== false)
                        Row {
                            id: gauge
                            required property var modelData
                            required property int index
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5
                            leftPadding: index > 0 ? 4 : 0
                            Ring { anchors.verticalCenter: parent.verticalCenter; size: 16; thickness: 3; level: gauge.modelData.level; tone: gauge.modelData.tone }
                            Small { text: gauge.modelData.text; color: chip.ink }
                        }
                    }
                }
            }

            Component {
                id: mode
                MIcon {
                    icon: power.modeIcon(PowerProfiles.profile)
                    filled: true
                    size: 17
                    color: PowerProfiles.profile === PowerProfile.Performance ? Theme.error
                        : (PowerProfiles.profile === PowerProfile.PowerSaver ? Theme.tertiary : chip.ink)
                }
            }

            // The phone and its battery; faint while it is away.
            Component {
                id: phone
                Row {
                    id: phoneRow
                    spacing: 3
                    readonly property var dev: Phone.main
                    readonly property bool here: !!dev && dev.reachable
                    opacity: here ? 1 : 0.5
                    MIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "smartphone"
                        filled: phoneRow.here
                        size: 17
                        color: phoneRow.here && phoneRow.dev.charge >= 0 && phoneRow.dev.charge <= 15 && !phoneRow.dev.charging ? Theme.error : chip.ink
                    }
                    Small {
                        visible: phoneRow.here && phoneRow.dev.charge >= 0
                        text: phoneRow.here ? phoneRow.dev.charge + "%" : ""
                        color: chip.ink
                    }
                }
            }

            // The weather now: symbol and temperature.
            Component {
                id: weather
                Row {
                    spacing: 4
                    opacity: Weather.ready ? 1 : 0.5
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: Weather.ready ? Weather.icon(Weather.code) : "partly_cloudy_day"; filled: true; size: 17; color: chip.ink }
                    Small { visible: Weather.ready; text: Weather.temperature + "°"; color: chip.ink }
                }
            }

            // What plays, cut short.
            Component {
                id: media
                Row {
                    spacing: 5
                    opacity: Media.available ? 1 : 0.5
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: Media.playing ? "pause" : (Media.available ? "play_arrow" : "music_note"); filled: true; size: 17; color: Media.playing ? Theme.primary : chip.ink }
                    Small {
                        visible: Media.available
                        width: Math.min(implicitWidth, 150)
                        elide: Text.ElideRight
                        text: Media.title
                        color: chip.ink
                    }
                }
            }

            // The next event today: its time, or how many there are.
            Component {
                id: agenda
                Row {
                    id: agendaRow
                    spacing: 4
                    SystemClock { id: now; precision: SystemClock.Minutes }
                    readonly property var today: { void Events.all; return Events.on(now.date) }
                    readonly property string at: Qt.formatTime(now.date, "HH:mm")
                    readonly property var next: today.find(e => e.time && e.time >= at) ?? null
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "event"; filled: agendaRow.today.length > 0; size: 17; color: agendaRow.next ? Theme.primary : chip.ink }
                    Small {
                        visible: agendaRow.today.length > 0
                        width: Math.min(implicitWidth, 150)
                        elide: Text.ElideRight
                        text: agendaRow.next ? agendaRow.next.time + " " + agendaRow.next.title : String(agendaRow.today.length)
                        color: chip.ink
                    }
                }
            }

            // A running timer counts down here.
            Component {
                id: timer
                Row {
                    spacing: 4
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "timer"; filled: Countdown.running; size: 17; color: Countdown.running ? Theme.primary : chip.ink }
                    Small { visible: Countdown.running; text: Countdown.text; color: Countdown.left <= 10 ? Theme.error : chip.ink }
                }
            }
        }
    }

    // Names and steps of the power modes, shared with the full widget.
    PowerMode { id: power; visible: false; width: 0; height: 0 }
}
