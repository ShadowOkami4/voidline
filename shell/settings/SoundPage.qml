import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets

// Sound: what plays where and how loud.
//
//   the output in use, large, with its volume
//   the other outputs to switch to, each with the kind of device it is
//   the microphone, with its level and the other inputs
//   every app that plays sound, with its own volume
ColumnLayout {
    id: page
    spacing: 24

    readonly property var nodes: Pipewire.nodes.values.filter(n => !!n.audio)
    readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var streams: nodes.filter(n => n.isStream && n.isSink)
    // JACK clients can feed an output without exposing a mixer stream.
    // Track linked sources for metadata and collapse multiple output links.
    readonly property var linkedSources: [...new Set(Pipewire.linkGroups.values
        .filter(l => l.target?.isSink && !l.target.isStream && !!l.target.audio
            && l.source && !l.source.audio)
        .map(l => l.source))]
    PwObjectTracker { objects: page.linkedSources }
    readonly property var jackApps: linkedSources.filter(n =>
        prop(n, "client.api") === "jack" && prop(n, "media.type") === "Audio")
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    function label(n) { return n.description || n.nickname || n.name || Lang.t("Unknown device") }
    function prop(n, key) { return (n && n.properties && n.properties[key]) || "" }

    // What kind of device a node is, as an icon and a short name.
    function kind(n) {
        if (!n) return { icon: "volume_off", name: Lang.t("No output") }
        const text = (label(n) + " " + (n.name || "") + " " + prop(n, "device.form-factor") + " " + prop(n, "device.bus")).toLowerCase()
        if (n.name && n.name.startsWith("bluez")) return { icon: "headphones", name: Lang.t("Bluetooth") }
        if (/hdmi|displayport|\bdp\b/.test(text)) return { icon: "tv", name: Lang.t("Screen") }
        if (/headset/.test(text)) return { icon: "headset_mic", name: Lang.t("Headset") }
        if (/headphone/.test(text)) return { icon: "headphones", name: Lang.t("Headphones") }
        if (/usb/.test(text)) return { icon: "usb", name: Lang.t("USB audio") }
        if (/mic/.test(text) || !n.isSink) return { icon: "mic", name: Lang.t("Microphone") }
        return { icon: "speaker", name: Lang.t("Speakers") }
    }
    function appName(n) { return prop(n, "application.name") || n.description || n.name || Lang.t("Application") }
    function appIcon(n) { return prop(n, "application.icon-name") || prop(n, "application.process.binary").toLowerCase() }
    // What the app plays, when it says so ("Song - Artist", a video title).
    function playing(n) {
        const m = prop(n, "media.name")
        return m && m !== appName(n) && !/^(playback|audio stream|output|playstream)$/i.test(m) ? m : ""
    }
    function percent(v) { return Math.round(v * 100) + "%" }

    PwObjectTracker { objects: page.nodes }

    // ---- output: the device in use ---------------------------------------------------
    HeroCard {
        id: out
        readonly property bool ok: !!page.sink && !!page.sink.audio
        readonly property bool muted: ok && page.sink.audio.muted
        readonly property real volume: ok ? page.sink.audio.volume : 0
        active: ok && !muted
        icon: !ok ? "volume_off" : (muted ? "volume_off" : page.kind(page.sink).icon)
        lobes: 9
        title: !ok ? Lang.t("No output device found") : (muted ? Lang.t("Muted") : page.kind(page.sink).name)
        subtitle: ok ? page.label(page.sink) : Lang.t("Check the output profile and port in pavucontrol. If no cards appear, check PipeWire and WirePlumber.")

        Row {
            visible: out.ok
            spacing: 14
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: page.percent(out.volume)
                font.pixelSize: 40
                font.weight: Font.Black
                font.letterSpacing: -1.5
                color: out.ink
                opacity: out.muted ? 0.5 : 1
            }
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                icon: out.muted ? "volume_off" : "volume_up"
                size: 48
                tonal: true
                selected: out.muted
                onClicked: page.sink.audio.muted = !out.muted
            }
        }

        extra: ExpSlider {
            visible: out.ok
            Layout.fillWidth: true
            implicitHeight: 52
            icon: "volume_up"
            opacity: out.muted ? 0.5 : 1
            value: out.volume
            onMoved: v => { page.sink.audio.muted = false; page.sink.audio.volume = v }
        }
    }

    // ---- where sound goes --------------------------------------------------------------
    SegGroup {
        visible: page.outputs.length > 0
        title: Lang.t("Play sound on")
        Repeater {
            model: page.outputs
            DeviceRow {
                required property PwNode modelData
                what: page.kind(modelData)
                description: page.label(modelData)
                current: modelData === page.sink
                onPicked: Pipewire.preferredDefaultAudioSink = modelData
            }
        }
    }

    // ---- microphone --------------------------------------------------------------------
    SegGroup {
        title: Lang.t("Microphone")

        Label {
            Layout.margins: 18
            visible: !page.source
            text: Lang.t("No microphone found.")
            color: Theme.inkMuted
        }

        SegItem {
            id: mic
            visible: !!page.source
            readonly property bool ok: !!page.source && !!page.source.audio
            readonly property bool muted: ok && page.source.audio.muted
            icon: muted ? "mic_off" : "mic"
            hue: 2
            lobes: 5
            title: muted ? Lang.t("Microphone is off") : Lang.t("Input level")
            description: page.source ? page.label(page.source) : ""
            Row {
                spacing: 10
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: page.percent(mic.ok ? page.source.audio.volume : 0)
                    font.pixelSize: Theme.textTitle + 4
                    font.weight: Font.Black
                    color: mic.muted ? Theme.inkMuted : Theme.primary
                }
                IconBtn {
                    icon: mic.muted ? "mic_off" : "mic"
                    size: 40
                    tonal: true
                    selected: mic.muted
                    onClicked: if (mic.ok) page.source.audio.muted = !mic.muted
                }
            }
            extra: ExpSlider {
                Layout.fillWidth: true
                implicitHeight: 40
                icon: "mic"
                opacity: mic.muted ? 0.5 : 1
                value: mic.ok ? page.source.audio.volume : 0
                onMoved: v => { if (mic.ok) { page.source.audio.muted = false; page.source.audio.volume = v } }
            }
        }

        Repeater {
            model: page.inputs.length > 1 ? page.inputs : []
            DeviceRow {
                required property PwNode modelData
                what: page.kind(modelData)
                description: page.label(modelData)
                current: modelData === page.source
                onPicked: Pipewire.preferredDefaultAudioSource = modelData
            }
        }
    }

    // ---- apps --------------------------------------------------------------------------
    SegGroup {
        title: Lang.t("Apps")

        SegItem {
            visible: page.streams.length === 0 && page.jackApps.length === 0
            icon: "music_off"
            hue: 4
            lobes: 0
            title: Lang.t("No app is playing sound")
            description: Lang.t("Apps that play sound show up here, each with its own volume.")
        }

        Repeater {
            model: page.jackApps
            SegItem {
                required property PwNode modelData
                appIcon: page.appIcon(modelData) || appName.toLowerCase()
                appName: page.appName(modelData)
                title: appName
                description: Lang.t("JACK · Adjust volume in the app.")
            }
        }

        Repeater {
            model: page.streams
            SegItem {
                id: app
                required property PwNode modelData
                readonly property bool ok: !!modelData.audio
                readonly property bool muted: ok && modelData.audio.muted
                appIcon: page.appIcon(modelData)
                appName: page.appName(modelData)
                dimmed: muted
                title: page.appName(modelData)
                description: page.playing(modelData)

                Row {
                    spacing: 10
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: page.percent(app.ok ? app.modelData.audio.volume : 0)
                        font.pixelSize: Theme.textTitle + 2
                        font.weight: Font.Black
                        color: app.muted ? Theme.inkMuted : Theme.primary
                    }
                    IconBtn {
                        icon: app.muted ? "volume_off" : "volume_up"
                        size: 38
                        tonal: true
                        selected: app.muted
                        onClicked: if (app.ok) app.modelData.audio.muted = !app.muted
                    }
                }
                extra: ExpSlider {
                    Layout.fillWidth: true
                    implicitHeight: 32
                    opacity: app.muted ? 0.5 : 1
                    value: app.ok ? app.modelData.audio.volume : 0
                    onMoved: v => { if (app.ok) { app.modelData.audio.muted = false; app.modelData.audio.volume = v } }
                }
            }
        }
    }

    // One device to pick: its kind, its full name, and a mark on the one in use.
    component DeviceRow: SegItem {
        id: row
        // Inline components cannot see the page, so the page hands in
        // what to show: { icon, name }.
        property var what: ({ icon: "speaker", name: "" })
        property bool current: false
        signal picked()
        icon: what.icon
        hue: current ? 0 : 3
        lobes: current ? 8 : 0
        title: what.name
        clickable: !current
        onClicked: picked()
        Rectangle {
            width: 28
            height: 28
            radius: 14
            color: row.current ? Theme.primary : "transparent"
            border.width: row.current ? 0 : 2
            border.color: Theme.outline
            MIcon {
                anchors.centerIn: parent
                visible: row.current
                icon: "check"
                size: 18
                color: Theme.inkOnPrimary
            }
        }
    }
}
