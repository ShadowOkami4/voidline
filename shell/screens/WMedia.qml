import QtQuick
import qs.services
import qs.widgets

// Media: cover art that rounds into a cookie while playing, title and
// artist, an expressive wavy progress, and the play button as a large
// morphing shape. "wide" or "square". Read from MPRIS (Media service).
WSurface {
    id: w
    property string variant: "wide"
    property var opts: ({})
    function on(k, d) { return opts[k] !== undefined ? opts[k] : (d === undefined ? true : d) }
    readonly property bool playing: Media.playing || !Media.available
    readonly property string title: Media.available ? Media.title : "Starlight"
    readonly property string artist: Media.available ? Media.artist : Proto.t("Nichts läuft gerade")
    implicitWidth: ({ square: 260, pill: 380, cover: 300 })[variant] || 440
    implicitHeight: ({ square: 300, pill: 84, cover: 300 })[variant] || 150
    radius: variant === "pill" ? height / 2 : Md.cornerXXL
    Rectangle {
        id: cover
        visible: w.variant === "wide" || w.variant === "square"
        x: 16; y: 16
        width: w.variant === "square" ? w.width - 32 : w.height - 32; height: w.variant === "square" ? 140 : width
        radius: w.playing ? Md.cornerXL : Md.cornerM
        color: Md.tertiaryContainer
        Behavior on radius { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
        layer.enabled: true
        layer.effect: RoundMask { radius: cover.radius }
        Icon { anchors.centerIn: parent; size: 40; name: "music_note"; filled: true; color: Md.tertiaryContainerInk; visible: !Media.art }
        Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; asynchronous: true; sourceSize.width: 300 }
    }
    Item {
        visible: w.variant === "wide" || w.variant === "square"
        x: w.variant === "square" ? 16 : cover.x + cover.width + 18
        y: w.variant === "square" ? cover.y + cover.height + 14 : 16
        width: w.width - x - 16
        height: w.height - y - 16
        Column {
            width: parent.width - 72
            Txt { width: parent.width; role: "titleLarge"; emphasized: true; text: w.title; elide: Text.ElideRight }
            Txt { width: parent.width; role: "bodyMedium"; color: Md.surfaceVariantInk; text: w.artist; elide: Text.ElideRight }
        }
        Interactive {   // play / pause: cookie while playing, circle when paused
            anchors.right: parent.right; y: 0
            width: 60; height: 60
            restRadius: w.playing ? Md.cornerL : 30
            color: Md.primary; ink: Md.primaryInk
            Behavior on restRadius { NumberAnimation { duration: Md.medium4 } }
            Icon { anchors.centerIn: parent; size: 30; filled: true; name: w.playing ? "pause" : "play_arrow"; color: Md.primaryInk }
        }
        Row {
            anchors.bottom: parent.bottom
            width: parent.width
            spacing: 6
            Icon { name: "skip_previous"; filled: true; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
            Wave { visible: w.on("wave"); width: parent.width - 60; value: 0.42; running: w.playing; anchors.verticalCenter: parent.verticalCenter }
            Icon { name: "skip_next"; filled: true; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    // pill: round cover, title over a wave, play
    Item {
        visible: w.variant === "pill"
        anchors.fill: parent
        Rectangle { id: pc; x: 10; anchors.verticalCenter: parent.verticalCenter; width: 64; height: 64; radius: 32; color: Md.tertiaryContainer
            layer.enabled: true; layer.effect: RoundMask { radius: 32 }
            Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; sourceSize.width: 128 }
            Icon { visible: !Media.art; anchors.centerIn: parent; name: "music_note"; filled: true; color: Md.tertiaryContainerInk } }
        Column { x: 88; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 88 - 76; spacing: 4
            Txt { width: parent.width; role: "titleMedium"; emphasized: true; text: w.title; elide: Text.ElideRight }
            Wave { visible: w.on("wave"); width: parent.width; height: 10; amp: 2; value: 0.42; running: w.playing } }
        Blob { anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter } size: 56; lobes: w.playing ? 9 : 0; fill: Md.primary
            Icon { anchors.centerIn: parent; size: 28; filled: true; name: w.playing ? "pause" : "play_arrow"; color: Md.primaryInk } }
    }
    // cover: the art fills the widget, controls on a scrim
    Item {
        visible: w.variant === "cover"
        anchors.fill: parent
        layer.enabled: true
        layer.effect: RoundMask { radius: w.radius }
        Rectangle { anchors.fill: parent; color: Md.tertiaryContainer
            Icon { anchors.centerIn: parent; anchors.verticalCenterOffset: -40; size: 90; name: "album"; filled: true; color: Md.tertiaryContainerInk; visible: !Media.art } }
        Image { anchors.fill: parent; source: Media.art; fillMode: Image.PreserveAspectCrop; sourceSize.width: 600 }
        Rectangle { anchors.fill: parent
            gradient: Gradient { GradientStop { position: 0.35; color: "transparent" } GradientStop { position: 1; color: Md.alpha("#000000", 0.75) } } }
        Column { x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 20; width: parent.width - 40; spacing: 8
            Txt { width: parent.width - 70; role: "titleLarge"; emphasized: true; text: w.title; color: "#FFFFFF"; elide: Text.ElideRight }
            Txt { width: parent.width - 70; role: "bodyMedium"; text: w.artist; color: "#FFFFFF"; opacity: 0.8; elide: Text.ElideRight }
            Wave { visible: w.on("wave"); width: parent.width; height: 12; value: 0.42; running: w.playing; ink: "#FFFFFF"; track: Md.alpha("#FFFFFF", 0.3) } }
        Blob { anchors { right: parent.right; rightMargin: 18; bottom: parent.bottom; bottomMargin: 52 } size: 60; lobes: 9; fill: Md.primary
            Icon { anchors.centerIn: parent; size: 30; filled: true; name: w.playing ? "pause" : "play_arrow"; color: Md.primaryInk } }
    }
}
