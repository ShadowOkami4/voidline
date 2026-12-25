import QtQuick
import qs.widgets

// Ton. One big volume for where the sound goes now, the outputs as cards to
// pick from, the microphone with a level meter, then each app's own volume.
// Device names are this PC's; volumes and choices are simulated.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property int out: 0
    property var outs: [
        { name: "ULT WEAR", kind: "Kopfhörer · Bluetooth", icon: "headphones", vol: 1.0 },
        { name: "PCM2900C", kind: "Lautsprecher · USB", icon: "speaker", vol: 0.40 },
        { name: "L24i-10", kind: "Monitor · HDMI", icon: "monitor", vol: 0.82 },
        { name: "Onboard", kind: "Klinke hinten", icon: "settings_input_component", vol: 1.0 }
    ]
    property real master: 1.0
    property bool muted: false
    property real mic: 0.7
    property bool micMuted: false
    property var apps: [
        { name: "THE FINALS", icon: "sports_esports", v: 0.9 },
        { name: "Firefox", icon: "language", v: 0.65 },
        { name: "Spotify", icon: "music_note", v: 0.5 },
        { name: "Discord", icon: "forum", v: 0.8 }
    ]
    property real level: 0
    Timer { interval: 90; repeat: true; running: !page.micMuted && page.visible; onTriggered: page.level = Math.max(0, Math.min(1, page.level * 0.6 + Math.random() * 0.55 * page.mic)) }

    Column {
        width: parent.width
        spacing: 32

        Hero {
            width: parent.width
            icon: page.outs[page.out].icon
            label: "Ausgabe · " + page.outs[page.out].kind
            big: page.outs[page.out].name
            text: page.muted ? "Stumm geschaltet" : "Lautstärke " + Math.round(page.master * 100) + " %"
            slotHeight: 96
            Row {
                anchors.fill: parent
                spacing: 12
                Interactive {   // mute: a large round toggle that morphs
                    width: 72; height: 72
                    anchors.verticalCenter: parent.verticalCenter
                    restRadius: page.muted ? Md.cornerL : 36
                    color: page.muted ? Md.error : Md.primary
                    ink: page.muted ? Md.errorInk : Md.primaryInk
                    tip: page.muted ? "Ton an" : "Stumm"
                    onClicked: page.muted = !page.muted
                    Behavior on restRadius { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                    Icon { anchors.centerIn: parent; size: 32; filled: true; name: page.muted ? "volume_off" : "volume_up"; color: page.muted ? Md.errorInk : Md.primaryInk }
                }
                Slider {
                    width: parent.width - 84
                    anchors.verticalCenter: parent.verticalCenter
                    trackHeight: 56
                    value: page.muted ? 0 : page.master
                    onMoved: v => { page.master = v; page.muted = false }
                }
            }
        }

        Column {
            width: parent.width
            spacing: 12
            Section { title: "Wohin der Ton geht" }
            Grid {
                id: outs
                width: parent.width
                columns: page.wide ? 4 : 2
                spacing: 8
                Repeater {
                    model: page.outs
                    Interactive {
                        id: oc
                        required property var modelData
                        required property int index
                        readonly property bool on: page.out === index
                        width: (outs.width - outs.spacing * (outs.columns - 1)) / outs.columns
                        height: 128
                        restRadius: on ? Md.cornerXL : Md.cornerL
                        pressedRadius: Md.cornerM
                        color: on ? Md.secondaryContainer : Md.surfaceContainer
                        ink: on ? Md.secondaryContainerInk : Md.surfaceInk
                        Behavior on restRadius { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                        onClicked: page.out = index
                        Blob { x: 16; y: 16; size: 44; lobes: [8, 5, 4, 9][oc.index]; fill: oc.on ? Md.primary : Md.accent(oc.index)
                            Icon { anchors.centerIn: parent; name: oc.modelData.icon; filled: true; color: oc.on ? Md.primaryInk : Md.accentInk(oc.index) } }
                        Icon { visible: oc.on; anchors { right: parent.right; top: parent.top; margins: 16 } name: "check_circle"; filled: true; color: Md.primary }
                        Column {
                            x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14
                            Txt { role: "titleMedium"; emphasized: oc.on; text: oc.modelData.name; color: oc.ink }
                            Txt { role: "bodySmall"; text: oc.modelData.kind; color: oc.on ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                        }
                    }
                }
            }
        }

        Grid {
            id: low
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 32
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            Column {
                width: low.colW
                spacing: 8
                Section { title: "Mikrofon" }
                Rectangle {
                    width: parent.width; height: 168
                    radius: Md.cornerXL
                    color: Md.surfaceContainer
                    Row {
                        x: 20; y: 20; spacing: 12
                        Blob { size: 44; lobes: 5; fill: page.micMuted ? Md.errorContainer : Md.tertiaryContainer
                            Icon { anchors.centerIn: parent; name: page.micMuted ? "mic_off" : "mic"; filled: true; color: page.micMuted ? Md.errorContainerInk : Md.tertiaryContainerInk } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { role: "titleMedium"; text: "UGREEN 15390" }
                            Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: page.micMuted ? "Stumm" : "Sprich, um den Pegel zu sehen" }
                        }
                    }
                    Switch { anchors { right: parent.right; top: parent.top; margins: 24 } checked: !page.micMuted; onToggled: page.micMuted = !page.micMuted }
                    // Level meter: 24 bars, lit up to the current level.
                    Row {
                        x: 20; y: 84
                        spacing: 4
                        Repeater {
                            model: 24
                            Rectangle {
                                required property int index
                                readonly property bool lit: !page.micMuted && index / 24 < page.level
                                width: (low.colW - 40 - 23 * 4) / 24; height: 16; radius: 4
                                color: lit ? (index > 19 ? Md.error : Md.tertiary) : Md.surfaceContainerHighest
                                Behavior on color { ColorAnimation { duration: 60 } }
                            }
                        }
                    }
                    Slider { x: 20; y: 116; width: parent.width - 40; trackHeight: 32; value: page.mic; onMoved: v => page.mic = v }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "noise_aware"; accent: 2; lobes: 8; headline: "Rauschen filtern"; supporting: "Lüfter und Tastatur werden leiser"; toggle: true; checked: true }
                    ListItem { icon: "settings_voice"; accent: 4; lobes: 4; headline: "Eingang"; value: "UGREEN 15390"; chevron: true }
                }
            }

            Column {
                width: low.colW
                spacing: 8
                Section { title: "Apps" }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: page.apps
                        Rectangle {
                            id: ar
                            required property var modelData
                            required property int index
                            width: parent.width; height: 72
                            topLeftRadius: index === 0 ? Md.cornerL : Md.cornerXS; topRightRadius: topLeftRadius
                            bottomLeftRadius: index === page.apps.length - 1 ? Md.cornerL : Md.cornerXS; bottomRightRadius: bottomLeftRadius
                            color: Md.surfaceContainer
                            Blob { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 40; lobes: [9, 4, 8, 5][ar.index]; fill: Md.accent(ar.index + 1)
                                Icon { anchors.centerIn: parent; name: ar.modelData.icon; size: 20; filled: true; color: Md.accentInk(ar.index + 1) } }
                            Txt { x: 72; y: 12; role: "labelLarge"; text: ar.modelData.name }
                            Slider { x: 72; y: 34; width: parent.width - 88; trackHeight: 24; value: ar.modelData.v }
                        }
                    }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "notifications_active"; accent: 1; lobes: 9; headline: "Systemklänge"; supporting: "Beim Anschließen, bei Benachrichtigungen"; toggle: true; checked: true }
                    ListItem { icon: "tune"; accent: 3; lobes: 5; headline: "Equalizer"; supporting: "Für ULT WEAR: Bass betont"; chevron: true }
                }
            }
        }
    }
}
