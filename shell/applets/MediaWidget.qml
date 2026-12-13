import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.panels
import qs.services
import qs.widgets

// What is playing, with its buttons. Four styles (option "style"), for the
// bar's popup and the desktop card alike:
//   card      the card from quick settings
//   wide      long: a big cover, the title, a bar to seek in, the buttons
//   vinyl     a record that turns while it plays, the cover on its label
//   terminal  monospace, a prompt, a progress bar made of blocks
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    // On frosted glass, without a card or over the cover the styles drop
    // their own background, so what is behind shows through.
    readonly property bool clear: options.look === "glass" || options.look === "liquid" || options.look === "bare" || (options.artBack === true && Media.available && Media.art.length > 0)
    readonly property color face: clear ? "transparent" : Theme.secondaryContainer
    property var options: ({})

    property bool live: true
    readonly property string style: ["card", "wide", "vinyl", "terminal"].includes(options.style) ? options.style : "card"
    readonly property var player: Media.player
    readonly property bool timed: !!player && player.positionSupported && player.lengthSupported && player.length > 0
    readonly property real progress: timed ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    readonly property bool canSeek: timed && player.canSeek
    function clock(seconds) {
        const s = Math.max(0, Math.floor(seconds))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }
    function seek(fraction) {
        if (canSeek) player.position = Math.max(0, Math.min(1, fraction)) * player.length
    }
    // Players do not announce every second; ask while this is on screen.
    Timer {
        interval: 1000
        repeat: true
        running: root.live && root.visible && Media.playing && root.timed && root.style !== "card"
        onTriggered: root.player.positionChanged()
    }

    implicitWidth: style === "wide" ? 560 : (style === "terminal" ? 440 : 380)
    implicitHeight: view.active ? (view.item ? view.item.implicitHeight : 0) : idle.implicitHeight

    Loader {
        id: view
        active: Media.available
        width: parent.width
        sourceComponent: ({ card: card, wide: wide, vinyl: vinyl, terminal: terminal })[root.style]
    }
    Row {
        id: idle
        visible: !view.active
        spacing: 12
        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "music_off"; size: 24; color: Theme.inkMuted }
        Label { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Nothing is playing"); color: Theme.inkMuted }
    }

    // ---- shared parts ---------------------------------------------------------------------------
    // The cover, or a note while there is none.
    component Cover: ClippingRectangle {
        id: cover
        property int glyph: 30
        color: Theme.alpha(Theme.inkOnSecondaryContainer, 0.12)
        MIcon {
            anchors.centerIn: parent
            visible: pic.status !== Image.Ready
            icon: "music_note"
            filled: true
            size: cover.glyph
            color: Theme.inkOnSecondaryContainer
        }
        Image {
            id: pic
            anchors.fill: parent
            source: Media.art
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize: Qt.size(320, 320)
        }
    }
    // A bar that shows how far the track is; a click or drag seeks.
    component SeekBar: Item {
        id: bar
        property color fill: root.pal.accent
        property color track: Theme.alpha(Theme.inkOnSecondaryContainer, 0.18)
        implicitHeight: 16
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: seekArea.containsMouse ? 8 : 6
            radius: height / 2
            color: bar.track
            Behavior on height { NumberAnimation { duration: 120 } }
            Rectangle {
                width: Math.max(parent.height, parent.width * root.progress)
                height: parent.height
                radius: parent.radius
                color: bar.fill
            }
        }
        MouseArea {
            id: seekArea
            anchors.fill: parent
            enabled: root.canSeek
            hoverEnabled: true
            cursorShape: root.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
            onPressed: mouse => root.seek(mouse.x / width)
            onPositionChanged: mouse => { if (pressed) root.seek(mouse.x / width) }
        }
    }
    // Back, play or pause (round while paused, squarer while playing), next.
    component Transport: RowLayout {
        property int big: 54
        spacing: 10
        IconBtn {
            icon: "skip_previous"
            size: Math.round(parent.big * 0.85)
            iconSize: 26
            enabledInput: !!root.player && root.player.canGoPrevious
            opacity: enabledInput ? 1 : 0.4
            label: Lang.t("Previous")
            onClicked: Media.previous()
        }
        Pressable {
            implicitWidth: Math.round(parent.big * 1.4)
            implicitHeight: parent.big
            enabledInput: !!root.player && root.player.canTogglePlaying
            color: root.pal.accent
            tint: root.pal.onAccent
            restRadius: Media.playing ? Theme.cornerL : Theme.cornerFull
            pressedRadius: Theme.cornerM
            label: Media.playing ? Lang.t("Pause") : Lang.t("Play")
            onClicked: Media.toggle()
            Loader {
                anchors.fill: parent
                active: root.options.liquidGlass === true
                property real buttonRadius: parent.radius
                sourceComponent: playLens
            }
            MIcon {
                anchors.centerIn: parent
                icon: Media.playing ? "pause" : "play_arrow"
                filled: true
                size: 30
                color: root.pal.onAccent
            }
        }
        IconBtn {
            icon: "skip_next"
            size: Math.round(parent.big * 0.85)
            iconSize: 26
            enabledInput: !!root.player && root.player.canGoNext
            opacity: enabledInput ? 1 : 0.4
            label: Lang.t("Next")
            onClicked: Media.next()
        }
    }

    // ---- card ---------------------------------------------------------------------------------
    Component {
        id: card
        MediaCard {
            face: root.face
            accent: root.pal.accent
            onAccent: root.pal.onAccent
            playSurface: root.options.liquidGlass ? playLens : null
        }
    }

    // The existing button keeps its hit area, icon and play/pause shape.
    Component {
        id: playLens
        WidgetCard {
            id: lens
            radius: Math.min(height / 2, parent?.buttonRadius ?? 0)
            opts: ({ look: "liquid", outline: true, tone: root.options.accent })
            refraction: 5
            backdrop: texture
            area: Qt.rect(12, 12, width, height)
            Rectangle {
                id: texture
                visible: false
                width: lens.width + 24
                height: lens.height + 24
                gradient: Gradient {
                    GradientStop { position: 0; color: Theme.tertiary }
                    GradientStop { position: 1; color: root.pal.accent }
                }
                Image {
                    anchors.fill: parent
                    source: Media.art
                    sourceSize: Qt.size(120, 120)
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: lens.radius
                color: Theme.alpha(root.pal.accent, ({clear: 0.42, balanced: 0.64, bold: 0.82})[root.options.glassTint] ?? 0.64)
                border.color: Theme.alpha("#ffffff", 0.4)
            }
        }
    }

    // ---- wide ---------------------------------------------------------------------------------
    Component {
        id: wide
        Rectangle {
            implicitHeight: 168
            radius: Theme.cornerXL
            color: root.face
            RowLayout {
                anchors.fill: parent
                anchors.margins: 14
                spacing: 18
                Cover {
                    Layout.preferredWidth: 140
                    Layout.preferredHeight: 140
                    radius: Theme.cornerL
                    glyph: 48
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 2
                    Label {
                        Layout.fillWidth: true
                        text: Media.title
                        elide: Text.ElideRight
                        font.pixelSize: Theme.textTitle + 4
                        font.weight: Font.Bold
                        color: Theme.inkOnSecondaryContainer
                    }
                    Label {
                        Layout.fillWidth: true
                        text: Media.artist || Media.source
                        elide: Text.ElideRight
                        font.pixelSize: Theme.textBody
                        color: Theme.inkOnSecondaryContainer
                        opacity: 0.8
                    }
                    Item { Layout.fillHeight: true }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.timed
                        spacing: 10
                        Label { text: root.timed ? root.clock(root.player.position) : ""; font.pixelSize: Theme.textLabelS; font.features: ({ tnum: 1 }); color: Theme.inkOnSecondaryContainer; opacity: 0.7 }
                        SeekBar { Layout.fillWidth: true }
                        Label { text: root.timed ? root.clock(root.player.length) : ""; font.pixelSize: Theme.textLabelS; font.features: ({ tnum: 1 }); color: Theme.inkOnSecondaryContainer; opacity: 0.7 }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        Transport { big: 46 }
                        Item { Layout.fillWidth: true }
                        Label {
                            text: Media.source
                            elide: Text.ElideRight
                            Layout.maximumWidth: 120
                            font.pixelSize: Theme.textLabelS
                            color: Theme.inkOnSecondaryContainer
                            opacity: 0.6
                        }
                    }
                }
            }
        }
    }

    // ---- vinyl --------------------------------------------------------------------------------
    Component {
        id: vinyl
        Rectangle {
            implicitHeight: col.implicitHeight + 36
            radius: Theme.cornerXL
            color: root.face
            ColumnLayout {
                id: col
                x: 18
                y: 18
                width: parent.width - 36
                spacing: 12
                // The record: dark grooves, a shine, the cover as its label.
                Item {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 210
                    implicitHeight: 210
                    Item {
                        id: disc
                        anchors.fill: parent
                        RotationAnimation on rotation {
                            from: 0; to: 360
                            duration: 5000
                            loops: Animation.Infinite
                            running: true
                            paused: !Media.playing
                        }
                        Rectangle {
                            anchors.fill: parent
                            radius: width / 2
                            color: "#121016"
                            border.width: 1
                            border.color: Theme.alpha("#FFFFFF", 0.06)
                        }
                        Repeater {
                            model: 7
                            Rectangle {
                                required property int index
                                anchors.centerIn: parent
                                width: 196 - index * 14
                                height: width
                                radius: width / 2
                                color: "transparent"
                                border.width: 1
                                border.color: Theme.alpha("#FFFFFF", 0.04 + (index % 2) * 0.03)
                            }
                        }
                        Cover {
                            anchors.centerIn: parent
                            width: 92
                            height: 92
                            radius: 46
                            glyph: 32
                        }
                        Rectangle {
                            anchors.centerIn: parent
                            width: 10
                            height: 10
                            radius: 5
                            color: "#121016"
                        }
                    }
                    // A light that does not turn with the record.
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.35; color: Theme.alpha("#FFFFFF", 0.07) }
                            GradientStop { position: 0.5; color: "transparent" }
                        }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    text: Media.title
                    elide: Text.ElideRight
                    font.pixelSize: Theme.textTitle + 2
                    font.weight: Font.Bold
                    color: Theme.inkOnSecondaryContainer
                }
                Label {
                    Layout.fillWidth: true
                    Layout.topMargin: -10
                    horizontalAlignment: Text.AlignHCenter
                    text: Media.artist || Media.source
                    elide: Text.ElideRight
                    font.pixelSize: Theme.textLabel + 1
                    color: Theme.inkOnSecondaryContainer
                    opacity: 0.8
                }
                SeekBar { Layout.fillWidth: true; visible: root.timed }
                Transport { Layout.alignment: Qt.AlignHCenter; big: 50 }
            }
        }
    }

    // ---- terminal -----------------------------------------------------------------------------
    Component {
        id: terminal
        Rectangle {
            id: term
            readonly property color text: root.clear ? Theme.ink : "#D9D4E6"
            readonly property color dim: root.clear ? Theme.inkMuted : "#7D7690"
            readonly property color accent: root.pal.accent
            readonly property int cells: 30
            implicitHeight: lines.implicitHeight + 32
            radius: Theme.cornerM
            color: root.clear ? "transparent" : "#0C0B10"
            border.width: 1
            border.color: Theme.alpha(root.pal.accent, 0.35)

            component Mono: Text {
                font.family: "monospace"
                font.pixelSize: 13
                color: term.text
                textFormat: Text.PlainText
            }
            // A command, as a button: [ next ]
            component Key: Pressable {
                id: key
                property string word: ""
                implicitWidth: keyText.implicitWidth + 12
                implicitHeight: 26
                restRadius: 4
                pressedRadius: 2
                tint: term.accent
                label: word
                Mono { id: keyText; anchors.centerIn: parent; text: "[ " + key.word + " ]"; color: key.hovered ? term.accent : term.text }
            }

            ColumnLayout {
                id: lines
                x: 16
                y: 16
                width: parent.width - 32
                spacing: 4
                Row {
                    Mono { text: "~ "; color: term.accent; font.bold: true }
                    Mono { text: "now-playing --follow"; color: term.text }
                    Mono {
                        text: " █"
                        color: term.accent
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            NumberAnimation { to: 0; duration: 1; }
                            PauseAnimation { duration: 530 }
                            NumberAnimation { to: 1; duration: 1 }
                            PauseAnimation { duration: 530 }
                        }
                    }
                }
                Item { implicitHeight: 4 }
                Mono {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: (Media.playing ? "▶ " : "❚❚ ") + Media.title
                    font.bold: true
                }
                Mono {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: "  " + (Media.artist || Media.source)
                    color: term.dim
                }
                // [█████████░░░░░░░░] 2:25 / 3:56: done bright, the rest dim;
                // a click on the blocks seeks.
                Row {
                    id: meter
                    visible: root.timed
                    readonly property int done: Math.round(root.progress * term.cells)
                    Mono { text: "["; color: term.dim }
                    Item {
                        implicitWidth: blocks.implicitWidth
                        implicitHeight: blocks.implicitHeight
                        Row {
                            id: blocks
                            Mono { text: "█".repeat(meter.done); color: term.accent }
                            Mono { text: "░".repeat(term.cells - meter.done); color: term.dim }
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: root.canSeek
                            cursorShape: root.canSeek ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onPressed: mouse => root.seek(mouse.x / width)
                        }
                    }
                    Mono {
                        text: "] " + (root.timed ? root.clock(root.player.position) + " / " + root.clock(root.player.length) : "")
                        color: term.dim
                    }
                }
                Item { implicitHeight: 4 }
                Row {
                    spacing: 6
                    Key { word: "prev"; onClicked: Media.previous() }
                    Key { word: Media.playing ? "pause" : "play"; onClicked: Media.toggle() }
                    Key { word: "next"; onClicked: Media.next() }
                }
                Mono {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: "# " + Media.source.toLowerCase() + (Media.playing ? " · playing" : " · paused")
                    color: term.dim
                    font.pixelSize: 11
                }
            }
        }
    }
}
