import QtQuick
import QtQuick.Window
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Media (MPRIS): cover art that rounds while it plays, title and artist,
// the play button as a shape that changes. Mix and match: every layout
// takes every line and the lyrics.
//  style   wide   – cover at the start, text and controls beside it.
//          square – cover on top, text and controls under it.
//          pill   – round cover, the title over the line, play.
//          cover  – the art fills the widget, the controls on a scrim.
//          remote – small cover and title, then back, play, next and the
//                   volume as large targets (for the lock screen).
//  line    wave (progress) | bars (live audio, cava) | off
//  lyrics  the line being sung (LRCLIB); on the cover also the next one.
Item {
    id: w
    property var options: ({})
    property bool live: true
    property Item backdrop: null
    readonly property string variant: ["wide", "square", "pill", "cover", "remote"].includes(options.style) ? options.style : "wide"
    function on(k) { return options[k] !== false }
    readonly property string line: ["wave", "bars", "off"].includes(options.line) ? options.line : "wave"
    readonly property bool lyricsOn: options.lyrics === true
    readonly property var pal: Widgets.palette(options.accent)
    readonly property bool playing: Media.playing
    readonly property string title: Media.available ? Media.title : Lang.t("Nothing playing")
    readonly property string artist: Media.available ? Media.artist : Lang.t("Start music in any player")
    readonly property bool hasArt: Media.available && Media.art.length > 0
    implicitWidth: ({ square: 260, pill: 380, cover: 300, remote: 420 })[variant] || 440
    implicitHeight: ({ square: 300, pill: 84, cover: 300, remote: 176 })[variant] || 150
    readonly property real cardRadius: variant === "pill" ? height / 2 : M3.Md.cornerXXL

    readonly property var player: Media.player
    readonly property bool timed: !!player && player.positionSupported && player.lengthSupported && player.length > 0
    readonly property real progress: timed ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    // Players do not announce every second; ask while this is seen.
    Timer {
        interval: 1000; repeat: true
        running: w.live && w.playing && w.timed && w.line === "wave"
        onTriggered: w.player.positionChanged()
    }
    readonly property bool moving: playing && live

    // Counts itself in with Lyrics while it shows them.
    property bool lyricsCounted: false
    readonly property bool lyricsWanted: lyricsOn && live && visible && Media.available
    onLyricsWantedChanged: countLyrics()
    Component.onCompleted: countLyrics()
    Component.onDestruction: if (lyricsCounted) Lyrics.users -= 1
    function countLyrics() { if (lyricsWanted !== lyricsCounted) { Lyrics.users += lyricsWanted ? 1 : -1; lyricsCounted = lyricsWanted } }
    // The line to show now (between verses the last one stays until the
    // next). Empty when the track has no synced lyrics: the widget then
    // looks as it does without them.
    readonly property string sung: !lyricsOn ? ""
        : Lyrics.status === "ready" ? (Lyrics.current || "♪")
        : Lyrics.status === "instrumental" ? Lang.t("Instrumental") : ""

    Rectangle {
        id: cover
        visible: w.variant === "wide" || w.variant === "square"
        x: 16; y: 16
        width: w.variant === "square" ? w.width - 32 : w.height - 32; height: w.variant === "square" ? 140 : width
        radius: w.playing ? M3.Md.cornerXL : M3.Md.cornerM
        color: M3.Md.tertiaryContainer
        Behavior on radius { NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
        layer.enabled: visible
        layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio)
        layer.smooth: true
        layer.effect: M3.RoundMask { radius: cover.radius }
        M3.Icon { anchors.centerIn: parent; size: 40; name: "music_note"; filled: true; color: M3.Md.tertiaryContainerInk; visible: !w.hasArt }
        Image { anchors.fill: parent; source: w.hasArt ? Media.art : ""; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 300 * Theme.renderScale(this) }
    }
    Item {
        visible: w.variant === "wide" || w.variant === "square"
        x: w.variant === "square" ? 16 : cover.x + cover.width + 18
        y: w.variant === "square" ? cover.y + cover.height + 14 : 16
        width: w.width - x - 16
        height: w.height - y - 16
        Column {
            width: parent.width - 72
            M3.Txt { width: parent.width; role: "titleLarge"; emphasized: true; text: w.title; elide: Text.ElideRight }
            // The sung line takes the artist's place.
            FreshText {
                width: parent.width
                role: "bodyMedium"
                emphasized: w.sung.length > 0
                color: w.sung.length > 0 ? w.pal.accent : M3.Md.surfaceVariantInk
                text: w.sung || w.artist
                elide: Text.ElideRight
            }
        }
        M3.Interactive {
            anchors.right: parent.right; y: 0
            width: 60; height: 60
            restRadius: w.playing ? M3.Md.cornerL : width / 2
            color: w.pal.accent; ink: w.pal.onAccent
            tip: w.playing ? Lang.t("Pause") : Lang.t("Play")
            onClicked: Media.toggle()
            Behavior on restRadius { NumberAnimation { duration: M3.Md.medium4 } }
            M3.Icon { anchors.centerIn: parent; size: parent.width / 2; filled: true; name: w.playing ? "pause" : "play_arrow"; color: w.pal.onAccent }
        }
        Row {
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 4
            M3.Interactive { width: 32; height: 32; color: "transparent"; anchors.verticalCenter: parent.verticalCenter; tip: Lang.t("Previous"); onClicked: Media.previous()
                M3.Icon { anchors.centerIn: parent; name: "skip_previous"; filled: true; color: M3.Md.surfaceVariantInk } }
            MediaLine { host: w; width: parent.width - 72; height: implicitHeight; anchors.verticalCenter: parent.verticalCenter; visible: w.line !== "off" }
            Item { visible: w.line === "off"; width: parent.width - 72; height: 1 }
            M3.Interactive { width: 32; height: 32; color: "transparent"; anchors.verticalCenter: parent.verticalCenter; tip: Lang.t("Next"); onClicked: Media.next()
                M3.Icon { anchors.centerIn: parent; name: "skip_next"; filled: true; color: M3.Md.surfaceVariantInk } }
        }
    }
    // pill
    Item {
        visible: w.variant === "pill"
        anchors.fill: parent
        Rectangle { x: 10; anchors.verticalCenter: parent.verticalCenter; width: 64; height: 64; radius: 32; color: M3.Md.tertiaryContainer
            layer.enabled: w.variant === "pill"; layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio); layer.smooth: true; layer.effect: M3.RoundMask { radius: 32 }
            Image { anchors.fill: parent; source: w.hasArt ? Media.art : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 128 * Theme.renderScale(this); asynchronous: true }
            M3.Icon { visible: !w.hasArt; anchors.centerIn: parent; name: "music_note"; filled: true; color: M3.Md.tertiaryContainerInk } }
        Column { x: 88; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 88 - 76; spacing: 4
            M3.Txt { width: parent.width; role: "titleMedium"; emphasized: true; text: w.title; elide: Text.ElideRight }
            // Second line: the sung line, else the line, else the artist.
            FreshText { visible: w.sung.length > 0; width: parent.width; role: "bodySmall"; emphasized: true; color: w.pal.accent; text: w.sung; elide: Text.ElideRight }
            MediaLine { host: w; visible: w.sung.length === 0 && w.line !== "off"; width: parent.width; height: w.line === "bars" ? 16 : 10; amp: 2 }
            M3.Txt { visible: w.sung.length === 0 && w.line === "off"; width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: w.artist; elide: Text.ElideRight } }
        M3.Interactive {
            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
            width: 56; height: 56; color: "transparent"; showLayer: false
            tip: w.playing ? Lang.t("Pause") : Lang.t("Play")
            onClicked: Media.toggle()
            Blob { anchors.centerIn: parent; size: 56; lobes: w.playing ? 9 : 0; fill: w.pal.accent
                M3.Icon { anchors.centerIn: parent; size: 28; filled: true; name: w.playing ? "pause" : "play_arrow"; color: w.pal.onAccent } }
        }
    }
    // cover
    Item {
        visible: w.variant === "cover"
        anchors.fill: parent
        layer.enabled: visible
        layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio)
        layer.smooth: true
        layer.effect: M3.RoundMask { radius: w.cardRadius }
        Rectangle { anchors.fill: parent; color: M3.Md.tertiaryContainer
            M3.Icon { anchors.centerIn: parent; anchors.verticalCenterOffset: -40; size: 90; name: "album"; filled: true; color: M3.Md.tertiaryContainerInk; visible: !w.hasArt } }
        Image { anchors.fill: parent; source: w.hasArt ? Media.art : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 600 * Theme.renderScale(this); asynchronous: true }
        // Darker and higher with lyrics, so the words read on any art.
        Rectangle { anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: w.sung.length > 0 ? 0 : 0.35; color: "transparent" }
                GradientStop { position: 0.3; color: Qt.rgba(0, 0, 0, w.sung.length > 0 ? 0.5 : 0) }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, w.sung.length > 0 ? 0.9 : 0.75) } } }
        Column { x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 20; width: parent.width - 40; spacing: 8
            FreshText { visible: w.sung.length > 0; width: parent.width; role: "titleLarge"; emphasized: true; color: "#FFFFFF"
                text: w.sung; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
            M3.Txt { visible: w.lyricsOn && Lyrics.status === "ready" && Lyrics.next.length > 0; width: parent.width - 70; role: "bodyMedium"; color: "#FFFFFF"; opacity: 0.55
                text: Lyrics.next; elide: Text.ElideRight; bottomPadding: 6 }
            M3.Txt { width: parent.width - 70; role: w.sung.length > 0 ? "titleSmall" : "titleLarge"; emphasized: true; text: w.title; color: "#FFFFFF"; elide: Text.ElideRight }
            M3.Txt { width: parent.width - 70; role: "bodyMedium"; text: w.artist; color: "#FFFFFF"; opacity: 0.8; elide: Text.ElideRight }
            MediaLine { host: w; visible: w.line !== "off"; width: parent.width; height: w.line === "bars" ? 36 : 12; amp: 3; mirror: false; ink: "#FFFFFF"; track: Qt.rgba(1, 1, 1, 0.3) } }
        M3.Interactive {
            // Beside the title and artist, whatever stands above them.
            anchors { right: parent.right; rightMargin: 18; bottom: parent.bottom; bottomMargin: 20 + (w.line === "off" ? 0 : (w.line === "bars" ? 36 : 12) + 8) + 12 }
            width: 60; height: 60; color: "transparent"; showLayer: false
            tip: w.playing ? Lang.t("Pause") : Lang.t("Play")
            onClicked: Media.toggle()
            Blob { anchors.centerIn: parent; size: 60; lobes: 9; fill: w.pal.accent
                M3.Icon { anchors.centerIn: parent; size: 30; filled: true; name: w.playing ? "pause" : "play_arrow"; color: w.pal.onAccent } }
        }
    }
    // remote
    Item {
        visible: w.variant === "remote"
        anchors.fill: parent
        Rectangle {
            id: remoteArt
            x: 16; y: 16; width: 56; height: 56; radius: w.playing ? M3.Md.cornerL : M3.Md.cornerS
            color: M3.Md.tertiaryContainer
            Behavior on radius { NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
            layer.enabled: w.variant === "remote"; layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio); layer.smooth: true
            layer.effect: M3.RoundMask { radius: remoteArt.radius }
            Image { anchors.fill: parent; source: w.hasArt ? Media.art : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 112 * Theme.renderScale(this); asynchronous: true }
            M3.Icon { visible: !w.hasArt; anchors.centerIn: parent; name: "music_note"; filled: true; color: M3.Md.tertiaryContainerInk }
        }
        Column {
            anchors { left: remoteArt.right; leftMargin: 14; right: parent.right; rightMargin: 18; verticalCenter: remoteArt.verticalCenter }
            M3.Txt { width: parent.width; role: "titleMedium"; emphasized: true; text: w.title; elide: Text.ElideRight }
            FreshText { width: parent.width; role: "bodySmall"; emphasized: w.sung.length > 0
                color: w.sung.length > 0 ? w.pal.accent : M3.Md.surfaceVariantInk; text: w.sung || w.artist; elide: Text.ElideRight }
        }
        Row {
            id: keys
            x: 12; y: 92
            spacing: 4
            M3.Interactive { width: 56; height: 64; restRadius: M3.Md.cornerL; color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.7)
                tip: Lang.t("Previous"); onClicked: Media.previous()
                M3.Icon { anchors.centerIn: parent; name: "skip_previous"; filled: true; size: 26; color: M3.Md.surfaceInk } }
            M3.Interactive { width: 76; height: 64; restRadius: w.playing ? M3.Md.cornerL : 32; pressedRadius: M3.Md.cornerS
                color: w.pal.accent; ink: w.pal.onAccent
                tip: w.playing ? Lang.t("Pause") : Lang.t("Play"); onClicked: Media.toggle()
                Behavior on restRadius { NumberAnimation { duration: M3.Md.medium4 } }
                M3.Icon { anchors.centerIn: parent; name: w.playing ? "pause" : "play_arrow"; filled: true; size: 30; color: w.pal.onAccent } }
            M3.Interactive { width: 56; height: 64; restRadius: M3.Md.cornerL; color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.7)
                tip: Lang.t("Next"); onClicked: Media.next()
                M3.Icon { anchors.centerIn: parent; name: "skip_next"; filled: true; size: 26; color: M3.Md.surfaceInk } }
        }
        // The volume: a slider pill, the value inside; the symbol mutes.
        Rectangle {
            anchors { left: keys.right; leftMargin: 10; right: parent.right; rightMargin: 12; verticalCenter: keys.verticalCenter }
            height: 64; radius: M3.Md.cornerL
            color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.7)
            Rectangle {
                width: Math.max(64, parent.width * (Audio.muted ? 0 : Audio.volume)); height: parent.height; radius: parent.radius
                color: Audio.muted ? M3.Md.surfaceContainerHighest : M3.Md.alpha(w.pal.accent, 0.35)
                Behavior on width { enabled: !volDrag.pressed; NumberAnimation { duration: M3.Md.short4 } }
            }
            MouseArea {
                id: volDrag
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function set(x) { Audio.setVolume(Math.max(0, Math.min(1, x / width))) }
                onPressed: e => { if (e.x > 56) set(e.x); else Audio.toggleMute() }
                onPositionChanged: e => { if (pressed && e.x > 56) set(e.x) }
                onWheel: e => Audio.setVolume(Math.max(0, Math.min(1, Audio.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
            }
            M3.Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: Audio.muted ? "volume_off" : Audio.volume < 0.4 ? "volume_down" : "volume_up"; filled: true; size: 24; color: M3.Md.surfaceInk }
            WNum { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } px: 22; text: Audio.muted ? "–" : Math.round(Audio.volume * 100) }
        }
    }
}
