import Quickshell
import Quickshell.Widgets
import QtQuick
import Quickshell.Services.UPower
import qs.core
import qs.services
import qs.widgets

// The widgets chosen for one place of the bar (`zone`), small, in the order
// of the widgets file. A click opens the full widget in a panel; the wheel
// changes the power mode. `contained` is the style's own look (a pill in
// Voidline, flat in the others); Settings can choose pill, coloured or flat
// for all of them instead.
Row {
    id: root

    required property var screen
    property string zone: "right"
    property bool contained: true
    property int chipHeight: 30

    readonly property var kinds: Widgets.inZone(zone)
    readonly property bool pill: Widgets.barLook === "auto" ? contained : Widgets.barLook !== "flat"
    readonly property bool tinted: Widgets.barLook === "tinted"

    spacing: Widgets.barGap
    visible: kinds.length > 0 || Config.bellZone === zone
    IconBtn {
        visible: Config.bellZone === root.zone
        anchors.verticalCenter: parent.verticalCenter
        icon: Notifs.list.length ? "notifications_active" : "notifications"
        size: root.chipHeight
        selected: Notifs.list.length > 0
        label: Lang.t("Notifications")
        onClicked: Shell.toggle("quick", root.screen)
    }

    // Small text as the status icons have it.
    component Small: Label {
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Theme.textLabel
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }

    Repeater {
        model: root.kinds

        Pressable {
            id: chip
            required property string modelData
            readonly property var info: Widgets.info(modelData)
            readonly property var options: Widgets.barOptions(modelData)
            readonly property color ink: selected ? Theme.inkOnPrimaryContainer : (root.tinted ? Theme.inkOnSecondaryContainer : Theme.inkMuted)
            // The symbol: in the accent colour when asked for.
            readonly property color glyph: options.colour && !selected ? Theme.primary : ink
            readonly property bool text: options.text !== false

            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            // The media widget can step aside while nothing plays.
            visible: !(modelData === "media" && options.hide && !Media.available)
            implicitWidth: (content.item ? content.item.implicitWidth : 0) + (root.pill ? 22 : 12)
            implicitHeight: root.chipHeight
            selected: Shell.panel === "widget" && Shell.widgetKind === modelData
            color: selected ? Theme.primaryContainer : (root.tinted ? Theme.secondaryContainer : (root.pill ? Theme.surfaceContainerHigh : "transparent"))
            restRadius: selected ? Theme.cornerM : Theme.cornerFull
            Behavior on color { Tint {} }
            label: (info ? info.label : "") + (modelData === "power" ? ", " + power.modeName(PowerProfiles.profile)
                : (A11y.textIn(chip).length > 0 ? ", " + A11y.textIn(chip) : ""))
            wheelEnabled: modelData === "power" || (modelData === "media" && options.wheel === true)
            // A right click opens the full view with the widget settings
            // under it. The media widget can play and pause on a left click.
            readonly property bool clickToggles: modelData === "media" && options.click === "toggle"
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            // Its middle on the screen (the bar spans the screen), so the
            // panel opens right at it.
            function middle() { return chip.mapToItem(null, chip.width / 2, 0).x }
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) Shell.openWidget(modelData, root.screen, true, middle())
                else if (clickToggles) Media.toggle()
                else Shell.openWidget(modelData, root.screen, false, middle())
            }
            property real wheelSum: 0
            onWheel: wheel => {
                wheelSum += wheel.angleDelta.y
                const notches = Math.trunc(wheelSum / 120)
                if (notches === 0) return
                wheelSum -= notches * 120
                if (modelData === "media") { if (notches > 0) Media.previous(); else Media.next() }
                else power.step(notches > 0 ? 1 : -1)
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
                            Small { visible: chip.text; text: gauge.modelData.text; color: chip.ink }
                        }
                    }
                }
            }

            Component {
                id: mode
                Row {
                    spacing: 5
                    MIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: power.modeIcon(PowerProfiles.profile)
                        filled: true
                        size: 17
                        color: PowerProfiles.profile === PowerProfile.Performance ? Theme.error
                            : (PowerProfiles.profile === PowerProfile.PowerSaver ? Theme.tertiary : chip.glyph)
                    }
                    Small { visible: chip.text; text: power.modeName(PowerProfiles.profile); color: chip.ink }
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
                        color: phoneRow.here && phoneRow.dev.charge >= 0 && phoneRow.dev.charge <= 15 && !phoneRow.dev.charging ? Theme.error : chip.glyph
                    }
                    Small {
                        visible: chip.text && phoneRow.here && phoneRow.dev.charge >= 0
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
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: Weather.ready ? Weather.icon(Weather.code) : "partly_cloudy_day"; filled: true; size: 17; color: chip.glyph }
                    Small { visible: chip.text && Weather.ready; text: Weather.temperature + "°"; color: chip.ink }
                }
            }

            // What plays, cut short.
            // What is playing. Looks: the symbol only, symbol and title, the
            // cover with the title, or the cover with the title and buttons.
            // The title can scroll when it does not fit, the artist can follow
            // it, and a thin line can show how far the track is.
            Component {
                id: media
                Item {
                    id: tune
                    readonly property string look: chip.options.look
                    readonly property bool cover: look === "cover" || look === "player"
                    readonly property bool words: look !== "icon" && Media.available
                    readonly property var player: Media.player
                    readonly property bool timed: !!player && player.positionSupported && player.lengthSupported && player.length > 0
                    readonly property real progress: timed ? Math.max(0, Math.min(1, player.position / player.length)) : 0
                    // MPRIS does not report the position by itself.
                    Timer {
                        interval: 1000
                        repeat: true
                        running: chip.options.progress && Media.playing && tune.timed
                        onTriggered: tune.player.positionChanged()
                    }
                    implicitWidth: line.implicitWidth
                    implicitHeight: chip.height
                    opacity: Media.available ? 1 : 0.5

                    Row {
                        id: line
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 7

                        // The cover, round in a pill, else softly squared.
                        ClippingRectangle {
                            visible: tune.cover
                            anchors.verticalCenter: parent.verticalCenter
                            width: chip.height - 8
                            height: width
                            radius: root.pill ? width / 2 : 5
                            color: Theme.surfaceContainerHighest
                            Image {
                                id: art
                                anchors.fill: parent
                                source: Media.art
                                fillMode: Image.PreserveAspectCrop
                                sourceSize: Qt.size(64, 64)
                                asynchronous: true
                                visible: status === Image.Ready
                            }
                            MIcon {
                                anchors.centerIn: parent
                                visible: !art.visible
                                icon: "music_note"
                                filled: true
                                size: 14
                                color: chip.glyph
                            }
                        }
                        MIcon {
                            visible: !tune.cover
                            anchors.verticalCenter: parent.verticalCenter
                            icon: Media.playing ? "pause" : (Media.available ? "play_arrow" : "music_note")
                            filled: true
                            size: 17
                            color: Media.playing ? Theme.primary : chip.glyph
                        }
                        // The title (and artist), cut off or scrolling.
                        Item {
                            id: box
                            visible: tune.words
                            anchors.verticalCenter: parent.verticalCenter
                            readonly property real natural: title.implicitWidth
                            readonly property bool overflows: natural > chip.options.length
                            width: Math.min(natural, chip.options.length)
                            height: title.implicitHeight
                            clip: overflows && chip.options.scroll
                            Label {
                                id: title
                                width: box.overflows && chip.options.scroll ? implicitWidth : box.width
                                elide: chip.options.scroll ? Text.ElideNone : Text.ElideRight
                                text: Media.title + (chip.options.artist && Media.artist.length > 0 ? "  ·  " + Media.artist : "")
                                font.pixelSize: Theme.textLabel
                                font.weight: Font.DemiBold
                                color: chip.ink
                                // Waits, runs to the end, waits, comes back.
                                SequentialAnimation on x {
                                    running: box.overflows && chip.options.scroll && box.visible
                                    loops: Animation.Infinite
                                    alwaysRunToEnd: false
                                    PauseAnimation { duration: 2200 }
                                    NumberAnimation { to: box.width - title.implicitWidth; duration: Math.max(1500, (title.implicitWidth - box.width) * 28); easing.type: Easing.InOutSine }
                                    PauseAnimation { duration: 1600 }
                                    NumberAnimation { to: 0; duration: 700; easing.type: Easing.InOutSine }
                                }
                                onTextChanged: x = 0
                            }
                        }
                        // Back, play or pause, next.
                        Row {
                            visible: tune.look === "player" && Media.available
                            anchors.verticalCenter: parent.verticalCenter
                            IconBtn { icon: "skip_previous"; size: chip.height - 6; iconSize: 17; label: Lang.t("Previous"); onClicked: Media.previous() }
                            IconBtn { icon: Media.playing ? "pause" : "play_arrow"; size: chip.height - 6; iconSize: 18; label: Media.playing ? Lang.t("Pause") : Lang.t("Play"); onClicked: Media.toggle() }
                            IconBtn { icon: "skip_next"; size: chip.height - 6; iconSize: 17; label: Lang.t("Next"); onClicked: Media.next() }
                        }
                    }
                    // How far the track is, along the bottom edge.
                    Rectangle {
                        visible: chip.options.progress && tune.timed
                        x: 0
                        y: tune.height - 3
                        width: tune.width
                        height: 2
                        radius: 1
                        color: Theme.alpha(chip.ink, 0.2)
                        Rectangle {
                            width: parent.width * tune.progress
                            height: parent.height
                            radius: 1
                            color: Theme.primary
                            Behavior on width { NumberAnimation { duration: 900 } }
                        }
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
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "event"; filled: agendaRow.today.length > 0; size: 17; color: agendaRow.next ? Theme.primary : chip.glyph }
                    Small {
                        visible: chip.text && agendaRow.today.length > 0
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
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "timer"; filled: Countdown.running; size: 17; color: Countdown.running ? Theme.primary : chip.glyph }
                    Small { visible: Countdown.running; text: Countdown.text; color: Countdown.left <= 10 ? Theme.error : chip.ink }
                }
            }
        }
    }

    // Names and steps of the power modes, shared with the full widget.
    PowerMode { id: power; visible: false; width: 0; height: 0 }
}
