import QtQuick
import qs.services
import qs.widgets

// One part of the Voidline bar, by `kind`. The Voidline parts (clock,
// launcher, workspace dots, tray, status) stay as they are. The bar widgets
// are redesigned as compact expressive chips: a shaped symbol, a bold
// number, at most one small line. Live where a service has the data.
Item {
    id: k
    property string kind: "media"
    property real h: 44
    readonly property real ch: h - 12          // chip height
    property var pal: null                     // bar colours (Md.bar); null = neutral
    readonly property color ink: pal ? pal.ink : Md.surfaceInk
    readonly property color inkVar: pal ? pal.inkVar : Md.surfaceVariantInk
    readonly property color line: pal ? pal.line : Md.outlineVariant
    property var now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: k.now = new Date() }
    readonly property color chipColor: Proto.widgetLook === "expressive" ? Md.surfaceContainerHighest
        : Md.alpha(Md.surfaceContainerHighest, Proto.widgetLook === "frosted" ? 0.7 : 0.25)
    implicitHeight: h
    implicitWidth: loader.item ? loader.item.implicitWidth : 0
    Loader { id: loader; anchors.verticalCenter: parent.verticalCenter; sourceComponent: ({
        vclock: vclock, launcher: launcher, dots: dots, tray: tray, status: status,
        media: media, system: system, weather: weather, record: record, storage: storage, power: power, phone: phone, calendar: calendar })[k.kind] }

    component Chip2: Rectangle { height: k.ch; radius: k.ch / 2; color: k.chipColor
        border.width: Proto.widgetLook === "liquid" ? 1 : 0; border.color: Md.alpha("#FFFFFF", 0.45) }

    // ---- Voidline parts, unchanged ----
    Component { id: vclock
        Row { spacing: 8
            Txt { role: "titleSmall"; emphasized: true; color: k.ink; text: Qt.formatTime(k.now, "HH:mm"); anchors.verticalCenter: parent.verticalCenter }
            Rectangle { width: 1.5; height: 16; color: k.line; anchors.verticalCenter: parent.verticalCenter }
            Txt { role: "labelLarge"; color: k.inkVar; text: k.now.toLocaleDateString(Proto.locale, Proto.t("ddd dd.MM.")); anchors.verticalCenter: parent.verticalCenter } } }
    Component { id: launcher
        Rectangle { implicitWidth: 44; height: 30; radius: 15; color: Md.primary
            Icon { anchors.centerIn: parent; name: "apps"; size: 20; color: Md.primaryInk } } }
    Component { id: dots
        Row { spacing: 6
            Repeater { model: 5
                Rectangle { required property int index; width: index === 1 ? 22 : 8; height: 8; radius: 4; color: index === 1 ? Md.primary : Md.alpha(k.inkVar, 0.5); anchors.verticalCenter: parent.verticalCenter } } } }
    Component { id: tray
        Row { spacing: 10
            Repeater { model: ["sports_esports", "forum", "cloud"]
                Icon { required property string modelData; name: modelData; size: 18; color: k.inkVar } } } }
    Component { id: status
        Row { spacing: 10
            Icon { name: Network.type === "wifi" ? "wifi" : "lan"; size: 19; color: k.ink }
            Icon { name: "bluetooth_connected"; size: 19; color: k.ink }
            Icon { name: Audio.muted ? "volume_off" : "volume_up"; size: 19; color: k.ink } } }

    // ---- redesigned bar widgets ----
    // Media: round cover, title over a small wave, play/pause.
    Component { id: media
        Chip2 { implicitWidth: 210
            Rectangle { x: 3; anchors.verticalCenter: parent.verticalCenter; width: k.ch - 6; height: width; radius: width / 2; color: Md.tertiaryContainer
                layer.enabled: true; layer.effect: RoundMask { radius: (k.ch - 6) / 2 }
                Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; sourceSize.width: 64 }
                Icon { visible: !Media.art; anchors.centerIn: parent; name: "music_note"; size: 15; filled: true; color: Md.tertiaryContainerInk } }
            Column { x: k.ch + 4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - k.ch - 34
                Txt { width: parent.width; role: "labelMedium"; emphasized: true; text: Media.available ? Media.title : "Starlight"; elide: Text.ElideRight }
                Wave { width: parent.width; height: 8; amp: 1.6; value: 0.4; running: Media.playing } }
            Icon { anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter } size: 20; name: Media.playing ? "pause" : "play_arrow"; filled: true; color: Md.primary } } }
    // System: a four-lobed cookie with the chip, the load bold, the heat small.
    Component { id: system
        Chip2 { implicitWidth: sr.implicitWidth + 14
            Component.onCompleted: Sys.users += 1
            Component.onDestruction: Sys.users -= 1
            Row { id: sr; x: 3; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Blob { size: k.ch - 6; lobes: 4; depth: 0.12; fill: Md.primaryContainer; anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; name: "memory"; size: 15; filled: true; color: Md.primaryContainerInk } }
                Num { px: 17; text: Math.round(Sys.cpu * 100) + "%"; anchors.verticalCenter: parent.verticalCenter }
                Txt { role: "labelSmall"; color: Md.surfaceVariantInk; text: Sys.temperature + "°"; anchors.verticalCenter: parent.verticalCenter } } } }
    // Weather: the symbol in a scalloped cookie, the temperature bold, high
    // and low stacked small.
    Component { id: weather
        Chip2 { implicitWidth: wr.implicitWidth + 16
            readonly property var d: Weather.days.length ? Weather.days[0] : { min: 8, max: 11 }
            Row { id: wr; x: 3; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Blob { size: k.ch - 6; lobes: 9; fill: Md.secondaryContainer; anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; size: 15; filled: true; color: Md.secondaryContainerInk
                        name: k.now.getHours() >= 18 || k.now.getHours() < 7 ? "bedtime" : (Weather.ready ? Weather.icon(Weather.code) : "partly_cloudy_day") } }
                Num { px: 17; text: (Weather.ready ? Weather.temperature : 10) + "°"; anchors.verticalCenter: parent.verticalCenter }
                Column { anchors.verticalCenter: parent.verticalCenter
                    Txt { role: "labelSmall"; font.pixelSize: 9; color: Md.surfaceVariantInk; text: "↑" + parent.parent.parent.d.max + "°" }
                    Txt { role: "labelSmall"; font.pixelSize: 9; color: Md.surfaceVariantInk; text: "↓" + parent.parent.parent.d.min + "°" } } } } }
    // Recording (screen via wf-recorder, or OBS): idle a small red record
    // button; running a red pill – pulsing dot, time, source, stop.
    property bool demo: false
    readonly property bool rec: demo || Proto.recording
    readonly property int recSecs: demo ? 767 + now.getSeconds() % 60 : Proto.recording ? Math.floor((now - Proto.recSince) / 1000) : 0
    Component { id: record
        Rectangle {
            implicitWidth: k.rec ? rr.implicitWidth + 18 : k.ch; height: k.ch; radius: k.ch / 2
            color: k.rec ? Md.errorContainer : k.chipColor
            Behavior on implicitWidth { NumberAnimation { duration: Md.medium2; easing.type: Easing.OutCubic } }
            Rectangle { visible: !k.rec; anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: Md.error }
            Row { id: rr; visible: k.rec; x: 9; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                Rectangle { width: 9; height: 9; radius: 4.5; color: Md.error; anchors.verticalCenter: parent.verticalCenter
                    SequentialAnimation on opacity { running: k.rec; loops: Animation.Infinite; NumberAnimation { to: 0.25; duration: 650 } NumberAnimation { to: 1; duration: 650 } } }
                Num { px: 16; color: Md.errorContainerInk; anchors.verticalCenter: parent.verticalCenter
                    text: Math.floor(k.recSecs / 60).toString().padStart(2, "0") + ":" + (k.recSecs % 60).toString().padStart(2, "0") }
                Icon { name: Proto.recSource === "obs" ? "videocam" : "desktop_windows"; size: 15; color: Md.errorContainerInk; anchors.verticalCenter: parent.verticalCenter }
                Rectangle { width: k.ch - 10; height: width; radius: width / 2; color: Md.error; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 2; color: Md.errorInk } }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: if (!k.demo) { Proto.recording = !Proto.recording; if (Proto.recording) Proto.recSince = Date.now() } }
        } }
    // Storage: a small bar filling up, free space bold.
    Component { id: storage
        Chip2 { implicitWidth: 132
            Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: "hard_drive"; size: 17; filled: true; color: Md.primary }
            Column { x: 34; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Num { px: 13; text: Proto.t("78 GB frei") }
                Rectangle { width: 84; height: 4; radius: 2; color: Md.surfaceContainer
                    Rectangle { width: parent.width * 0.47; height: 4; radius: 2; color: Md.primary } } } } }
    // Power mode: three tiny buttons, the chosen one a wide primary pill.
    Component { id: power
        Chip2 { implicitWidth: pr.implicitWidth + 6
            Row { id: pr; anchors.centerIn: parent; spacing: 2
                Repeater { model: [{ i: "eco", on: false }, { i: "balance", on: true }, { i: "speed", on: false }]
                    Rectangle { required property var modelData; width: modelData.on ? 40 : 26; height: k.ch - 6; radius: height / 2
                        color: modelData.on ? Md.primary : "transparent"
                        Icon { anchors.centerIn: parent; name: parent.modelData.i; size: 16; filled: parent.modelData.on; color: parent.modelData.on ? Md.primaryInk : Md.surfaceVariantInk } } } } } }
    // Phone: the phone in a soft square, its battery as a short bar.
    Component { id: phone
        Chip2 { implicitWidth: 104
            Blob { x: 3; anchors.verticalCenter: parent.verticalCenter; size: k.ch - 6; lobes: 5; fill: Md.tertiaryContainer
                Icon { anchors.centerIn: parent; name: "smartphone"; size: 15; filled: true; color: Md.tertiaryContainerInk } }
            Column { x: k.ch + 2; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                Num { px: 13; text: "64%" }
                Rectangle { width: 44; height: 4; radius: 2; color: Md.surfaceContainer
                    Rectangle { width: parent.width * 0.64; height: 4; radius: 2; color: Md.tertiary } } } } }
    // Calendar: today's date in a cookie, the next event beside it.
    Component { id: calendar
        Chip2 { implicitWidth: 170
            Blob { x: 3; anchors.verticalCenter: parent.verticalCenter; size: k.ch - 6; lobes: 8; fill: Md.primary
                Num { anchors.centerIn: parent; px: 13; text: k.now.getDate(); color: Md.primaryInk } }
            Txt { x: k.ch + 4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - k.ch - 12; role: "labelMedium"; elide: Text.ElideRight
                text: Events.all.length ? (Events.all[0].title || Proto.t("Termin")) : Proto.t("Keine Termine") } } }
}
