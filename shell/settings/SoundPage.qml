import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Sound (Starlight): one big volume for where the sound goes now, the
// outputs as cards to pick from, the microphone, then each app's own volume.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860

    // Voidline's own filters (equaliser, noise filter) are not devices or apps.
    readonly property var nodes: Pipewire.nodes.values.filter(n => !!n.audio && !Audio.own(n))
    readonly property var outputs: nodes.filter(n => n.isSink && !n.isStream)
    readonly property var inputs: nodes.filter(n => !n.isSink && !n.isStream)
    readonly property var streams: nodes.filter(n => n.isStream && n.isSink)
    // JACK clients can feed an output without exposing a mixer stream.
    readonly property var linkedSources: [...new Set(Pipewire.linkGroups.values
        .filter(l => l.target?.isSink && !l.target.isStream && !!l.target.audio
            && l.source && !l.source.audio)
        .map(l => l.source))]
    PwObjectTracker { objects: page.trackedLinks }
    readonly property var jackApps: linkedSources.filter(n =>
        prop(n, "client.api") === "jack" && prop(n, "media.type") === "Audio")
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource
    // The trackers follow the lists after each PipeWire event, not inside
    // it: re-binding there while a Bluetooth headset swaps its nodes crashed
    // Quickshell. Only a real change re-binds.
    property PwNode meterNode: null
    property var trackedNodes: []
    property var trackedLinks: []
    function same(a, b) { return a.length === b.length && a.every((n, i) => n === b[i]) }
    function retrack() {
        if (!same(nodes, trackedNodes)) trackedNodes = nodes
        if (!same(linkedSources, trackedLinks)) trackedLinks = linkedSources
        if (meterNode !== source) meterNode = source
    }
    onSourceChanged: Qt.callLater(retrack)
    onNodesChanged: Qt.callLater(retrack)
    onLinkedSourcesChanged: Qt.callLater(retrack)
    Component.onCompleted: retrack()
    PwObjectTracker { objects: page.trackedNodes }

    function label(n) { return n.description || n.nickname || n.name || Lang.t("Unknown device") }
    // The device's name without what every card says anyway ("Analog
    // Stereo", "High Definition Audio Controller"), for the cards.
    function short(n) {
        // A screen's sound names the screen in brackets: "… (HDMI) [L24i-10]".
        const screen = label(n).match(/\[([^\]]+)\]\s*$/)
        if (screen) return screen[1]
        const t = label(n).replace(/\s+(Analog|Digital|Pro)\s+(Stereo|Mono|Surround[\s0-9.]*)(\s*\([^)]*\))?\s*$/i, "")
            .replace(/\s+High Definition Audio Controller/i, " HD Audio").replace(/\s+Audio CODEC/i, "").trim()
        return /^built-in audio$/i.test(t) ? Lang.t("Onboard") : (t || label(n))
    }
    readonly property string eqName: Audio.eqPreset === "custom" ? Lang.t("Custom")
        : (Audio.eqPresets.find(p => p.id === Audio.eqPreset) || { label: "" }).label
    function db(g) { return (g > 0 ? "+" : "") + g + " dB" }
    function prop(n, key) { return (n && n.properties && n.properties[key]) || "" }
    // What kind of device a node is, as an icon and a short name.
    function kind(n) {
        if (!n) return { icon: "volume_off", name: Lang.t("No output") }
        const text = (label(n) + " " + (n.name || "") + " " + prop(n, "device.form-factor") + " " + prop(n, "device.bus")).toLowerCase()
        const bt = !!n.name && n.name.startsWith("bluez")
        const via = bt ? "Bluetooth" : /usb/.test(text) ? "USB" : /displayport|\bdp\b/.test(text) ? "DisplayPort" : /hdmi/.test(text) ? "HDMI" : ""
        if (!n.isSink) {
            if (/headset/.test(text) || bt) return { icon: "headset_mic", name: Lang.t("Headset") + (via ? " · " + via : "") }
            return { icon: via === "USB" ? "usb" : "mic", name: Lang.t("Microphone") + (via ? " · " + via : "") }
        }
        if (via === "HDMI" || via === "DisplayPort") return { icon: "monitor", name: Lang.t("Monitor") + " · " + via }
        if (/headset/.test(text)) return { icon: "headset_mic", name: Lang.t("Headset") + (via ? " · " + via : "") }
        if (bt || /headphone/.test(text)) return { icon: "headphones", name: Lang.t("Headphones") + (via ? " · " + via : "") }
        if (via === "USB") return { icon: "speaker", name: Lang.t("Speakers") + " · USB" }
        return { icon: "settings_input_component", name: Lang.t("Jack") }
    }
    function appName(n) { return prop(n, "application.name") || n.description || n.name || Lang.t("Application") }
    function appIcon(n) { return prop(n, "application.icon-name") || prop(n, "application.process.binary").toLowerCase() }
    // What the app plays, when it says so ("Song - Artist", a video title).
    function playing(n) {
        const m = prop(n, "media.name")
        return m && m !== appName(n) && !/^(playback|audio stream|output|playstream)$/i.test(m) ? m : ""
    }

    // ---- output in use: name, mute, volume ----
    M3.Hero {
        id: out
        readonly property bool ok: !!page.sink && !!page.sink.audio
        readonly property bool muted: ok && page.sink.audio.muted
        readonly property real volume: ok ? page.sink.audio.volume : 0
        Layout.fillWidth: true
        variant: ok && !muted ? "primary" : "filled"
        icon: ok ? page.kind(page.sink).icon : "volume_off"
        label: ok ? Lang.t("Output") + " · " + page.kind(page.sink).name : Lang.t("Output")
        big: ok ? page.short(page.sink) : Lang.t("No output device found")
        text: !ok ? Lang.t("Check the output profile and port in pavucontrol. If no cards appear, check PipeWire and WirePlumber.")
            : muted ? Lang.t("Muted") : Lang.t("Volume %1 %", Math.round(volume * 100))
        slotHeight: 96
        Row {
            visible: out.ok
            anchors.fill: parent
            spacing: 12
            M3.Interactive {   // mute: a large round toggle that morphs
                width: 72; height: 72
                anchors.verticalCenter: parent.verticalCenter
                restRadius: out.muted ? M3.Md.cornerL : 36
                color: out.muted ? M3.Md.error : M3.Md.primary
                ink: out.muted ? M3.Md.errorInk : M3.Md.primaryInk
                tip: out.muted ? Lang.t("Unmute") : Lang.t("Mute")
                onClicked: page.sink.audio.muted = !out.muted
                Behavior on restRadius { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                M3.Icon { anchors.centerIn: parent; size: 32; filled: true; name: out.muted ? "volume_off" : "volume_up"; color: out.muted ? M3.Md.errorInk : M3.Md.primaryInk }
            }
            M3.Slider {
                width: parent.width - 84
                anchors.verticalCenter: parent.verticalCenter
                trackHeight: 56
                value: out.muted ? 0 : Math.min(1, out.volume)
                onMoved: v => { page.sink.audio.muted = false; page.sink.audio.volume = v }
            }
        }
    }

    // ---- where sound goes: every output as a card ----
    ColumnLayout {
        visible: page.outputs.length > 0
        Layout.fillWidth: true
        spacing: 12
        M3.Section { Layout.fillWidth: true; title: Lang.t("Where sound goes") }
        Grid {
            id: outGrid
            Layout.fillWidth: true
            columns: page.wide ? 4 : 2
            spacing: 8
            Repeater {
                model: page.outputs
                M3.Interactive {
                    id: oc
                    required property PwNode modelData
                    required property int index
                    readonly property bool on: modelData === page.sink
                    readonly property var what: page.kind(modelData)
                    width: (outGrid.width - outGrid.spacing * (outGrid.columns - 1)) / outGrid.columns
                    height: 128
                    restRadius: on ? M3.Md.cornerXL : M3.Md.cornerL
                    pressedRadius: M3.Md.cornerM
                    color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                    ink: on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                    tip: page.label(modelData)
                    Behavior on restRadius { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    onClicked: if (!on) Pipewire.preferredDefaultAudioSink = modelData
                    Blob { x: 16; y: 16; size: 44; lobes: [8, 5, 4, 9][oc.index % 4]; fill: oc.on ? M3.Md.primary : M3.Md.accent(oc.index)
                        M3.Icon { anchors.centerIn: parent; name: oc.what.icon; filled: true; color: oc.on ? M3.Md.primaryInk : M3.Md.accentInk(oc.index) } }
                    M3.Icon { visible: oc.on; anchors { right: parent.right; top: parent.top; margins: 16 } name: "check_circle"; filled: true; color: M3.Md.primary }
                    Column {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 14 }
                        M3.Txt { width: parent.width; role: "titleMedium"; emphasized: oc.on; text: page.short(oc.modelData); color: oc.ink }
                        M3.Txt { width: parent.width; role: "bodySmall"; text: oc.what.name; color: oc.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                    }
                }
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24
        rowSpacing: 32

        // ---- microphone ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Microphone") }
            Rectangle {
                id: mic
                readonly property bool ok: !!page.source && !!page.source.audio
                readonly property bool muted: ok && page.source.audio.muted
                Layout.fillWidth: true
                implicitHeight: ok ? 168 : 72
                // The live input level, from PipeWire. Only while this page
                // shows it and the microphone is on.
                PwNodePeakMonitor {
                    id: peak
                    node: page.meterNode
                    enabled: mic.ok && !mic.muted && page.visible && page.meterNode === page.source
                }
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                Row {
                    x: 20; y: mic.ok ? 20 : (parent.height - height) / 2
                    width: parent.width - 120
                    spacing: 12
                    Blob { size: 44; lobes: 5; fill: mic.muted || !mic.ok ? M3.Md.errorContainer : M3.Md.tertiaryContainer
                        M3.Icon { anchors.centerIn: parent; name: mic.muted || !mic.ok ? "mic_off" : "mic"; filled: true; color: mic.muted || !mic.ok ? M3.Md.errorContainerInk : M3.Md.tertiaryContainerInk } }
                    Column {
                        width: parent.width - 56
                        anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { width: parent.width; role: "titleMedium"; text: mic.ok ? page.short(page.source) : Lang.t("No microphone found.") }
                        M3.Txt { visible: mic.ok; width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                            text: mic.muted ? Lang.t("Muted") : Lang.t("Speak to see the level") }
                    }
                }
                M3.Switch {
                    visible: mic.ok
                    anchors { right: parent.right; top: parent.top; margins: 24 }
                    checked: !mic.muted
                    onToggled: page.source.audio.muted = !mic.muted
                }
                // Level meter: 24 bars, lit up to the current level.
                Row {
                    visible: mic.ok
                    x: 20; y: 84
                    spacing: 4
                    Repeater {
                        model: 24
                        Rectangle {
                            required property int index
                            readonly property bool lit: peak.enabled && index / 24 < Math.sqrt(Math.max(0, peak.peak))
                            width: (mic.width - 40 - 23 * 4) / 24; height: 16; radius: 4
                            color: lit ? (index > 19 ? M3.Md.error : M3.Md.tertiary) : M3.Md.surfaceContainerHighest
                            Behavior on color { ColorAnimation { duration: 60 } }
                        }
                    }
                }
                M3.Slider {
                    visible: mic.ok
                    x: 20; y: 116; width: parent.width - 40
                    trackHeight: 32
                    value: mic.ok ? Math.min(1, page.source.audio.volume) : 0
                    onMoved: v => { if (mic.ok) { page.source.audio.muted = false; page.source.audio.volume = v } }
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "noise_aware"; accent: 2; lobes: 8
                    headline: Lang.t("Filter out noise")
                    supporting: Audio.noiseAvailable ? Lang.t("Fans and typing get quieter") : Lang.t("Needs the package noise-suppression-for-voice.")
                    toggle: Audio.noiseAvailable; checked: Config.noiseFilter
                    trailing: Audio.noiseAvailable ? null : recheck
                    onClicked: if (Audio.noiseAvailable) Config.noiseFilter = !Config.noiseFilter
                    Component {
                        id: recheck
                        M3.Button { variant: "text"; text: Lang.t("Check again"); onClicked: Audio.recheckNoise() }
                    }
                }
                Rectangle {
                    property bool first: false
                    property bool last: false
                    visible: Config.noiseFilter && Audio.noiseAvailable
                    width: parent ? parent.width : 0
                    height: 88
                    radius: M3.Md.cornerXS
                    color: M3.Md.surfaceContainer
                    M3.Txt { x: 16; y: 14; role: "labelLarge"; text: Lang.t("How strict") }
                    M3.Txt { anchors.right: parent.right; anchors.rightMargin: 16; y: 14; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                        text: Config.noiseVad >= 70 ? Lang.t("Only clear speech") : Config.noiseVad >= 40 ? Lang.t("Balanced") : Lang.t("Gentle") }
                    M3.Slider {
                        x: 16; y: 44; width: parent.width - 32
                        trackHeight: 24
                        value: Config.noiseVad / 95
                        labelOf: v => Math.round(v * 95) + " %"
                        onMoved: v => Config.noiseVad = Math.round(v * 95)
                    }
                }
                // Input: opens in place; the microphones are plain rows.
                M3.ListItem {
                    id: inputRow
                    property bool open: false
                    icon: "settings_voice"; accent: 4; lobes: 4
                    headline: Lang.t("Audio input")
                    value: page.source ? page.short(page.source) : Lang.t("None")
                    trailing: arrow
                    onClicked: open = !open
                    Component {
                        id: arrow
                        M3.Icon {
                            name: "expand_more"; color: M3.Md.surfaceVariantInk
                            rotation: inputRow.open ? 180 : 0
                            Behavior on rotation { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                        }
                    }
                }
                Repeater {
                    model: page.inputs
                    M3.ListItem {
                        required property PwNode modelData
                        readonly property bool on: modelData === page.source
                        visible: inputRow.open
                        icon: page.kind(modelData).icon; accent: on ? 0 : 3; lobes: on ? 8 : 0
                        headline: page.short(modelData)
                        supporting: page.kind(modelData).name
                        trailing: on ? tick : null
                        onClicked: { if (!on) Pipewire.preferredDefaultAudioSource = modelData; inputRow.open = false }
                    }
                }
                Component { id: tick; M3.Icon { name: "check_circle"; filled: true; color: M3.Md.primary } }
            }
        }

        // ---- apps ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Apps") }
            M3.ListGroup {
                visible: page.streams.length === 0 && page.jackApps.length === 0
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "music_off"; accent: 4; lobes: 0
                    headline: Lang.t("No app is playing sound")
                    supporting: Lang.t("Apps that play sound show up here, each with its own volume.")
                    interactive: false
                }
            }
            Column {
                Layout.fillWidth: true
                spacing: 2
                readonly property int total: page.streams.length + page.jackApps.length
                Repeater {
                    model: page.streams
                    Rectangle {
                        id: ar
                        required property PwNode modelData
                        required property int index
                        readonly property bool ok: !!modelData.audio
                        width: parent.width; height: 72
                        topLeftRadius: index === 0 ? M3.Md.cornerL : M3.Md.cornerXS; topRightRadius: topLeftRadius
                        bottomLeftRadius: index === parent.total - 1 ? M3.Md.cornerL : M3.Md.cornerXS; bottomRightRadius: bottomLeftRadius
                        color: M3.Md.surfaceContainer
                        Blob { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 40; lobes: [9, 4, 8, 5][ar.index % 4]; fill: M3.Md.accent(ar.index + 1)
                            AppIcon { anchors.centerIn: parent; size: 22; icon: page.appIcon(ar.modelData); name: page.appName(ar.modelData) } }
                        M3.Txt { x: 72; y: 12; width: parent.width - 88; role: "labelLarge"; text: page.appName(ar.modelData) }
                        M3.Slider {
                            x: 72; y: 34; width: parent.width - 88
                            trackHeight: 24
                            value: ar.ok && !ar.modelData.audio.muted ? Math.min(1, ar.modelData.audio.volume) : 0
                            onMoved: v => { if (ar.ok) { ar.modelData.audio.muted = false; ar.modelData.audio.volume = v } }
                        }
                    }
                }
                Repeater {
                    model: page.jackApps
                    M3.ListItem {
                        required property PwNode modelData
                        required property int index
                        first: page.streams.length === 0 && index === 0
                        last: index === page.jackApps.length - 1
                        icon: "graphic_eq"; accent: 2; lobes: 4
                        headline: page.appName(modelData)
                        supporting: Lang.t("JACK · Adjust volume in the app.")
                        interactive: false
                    }
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "notifications_active"; accent: 1; lobes: 9
                    headline: Lang.t("System sounds")
                    supporting: Lang.t("When plugging in, for notifications")
                    toggle: true; checked: Config.systemSounds
                    onClicked: { Config.systemSounds = !Config.systemSounds; if (Config.systemSounds) Audio.preview() }
                }
                M3.ListItem {
                    icon: "tune"; accent: 3; lobes: 5
                    headline: Lang.t("Equaliser")
                    supporting: !Config.eqOn ? Lang.t("Off")
                        : Lang.t("For %1: %2").arg(page.sink ? page.short(page.sink) : "").arg(page.eqName)
                    chevron: true
                    onClicked: Shell.openSettings("equalizer")
                }
            }
        }
    }
}
