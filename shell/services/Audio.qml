pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import qs.core

Singleton {
    id: root

    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property bool available: !!sink && !!sink.audio
    readonly property real volume: available ? sink.audio.volume : 0
    readonly property bool muted: available ? sink.audio.muted : false
    // No output at all (headphones linked without sound, nothing plugged in)
    // looks different from muted: a speaker with a slash through nothing.
    readonly property string icon: !available ? "no_sound" : muted || volume <= 0 ? "volume_off"
        : (volume < 0.34 ? "volume_mute" : (volume < 0.67 ? "volume_down" : "volume_up"))

    function setVolume(v) {
        if (!available) return
        sink.audio.muted = false
        sink.audio.volume = Math.max(0, Math.min(1, v))
    }
    function toggleMute() { if (available) sink.audio.muted = !sink.audio.muted }

    // The microphone.
    readonly property PwNode source: Pipewire.defaultAudioSource
    readonly property bool hasMic: !!source && !!source.audio
    readonly property bool micMuted: hasMic ? source.audio.muted : false
    function toggleMic() { if (hasMic) source.audio.muted = !source.audio.muted }
    readonly property real micVolume: hasMic ? source.audio.volume : 0
    function setMicVolume(v) {
        if (!hasMic) return
        source.audio.muted = false
        source.audio.volume = Math.max(0, Math.min(1, v))
    }

    // ---- devices and apps, for the quick menu (Settings > Sound has more) ----
    // Voidline's own filters (equaliser, noise filter) are neither.
    readonly property var outputs: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && !!n.audio && !own(n))
    readonly property var playing: Pipewire.nodes.values.filter(n => n.isStream && n.isSink && !!n.audio && !own(n))
    function useOutput(n) { if (n && n !== sink) Pipewire.preferredDefaultAudioSink = n }
    function nodeProp(n, key) { return (n && n.properties && n.properties[key]) || "" }
    // A device's name without what every card says ("Analog Stereo").
    function deviceName(n) {
        const full = n ? (n.description || n.nickname || n.name || "") : ""
        const screen = full.match(/\[([^\]]+)\]\s*$/)
        if (screen) return screen[1]
        const t = full.replace(/\s+(Analog|Digital|Pro)\s+(Stereo|Mono|Surround[\s0-9.]*)(\s*\([^)]*\))?\s*$/i, "")
            .replace(/\s+High Definition Audio Controller/i, " HD Audio").replace(/\s+Audio CODEC/i, "").trim()
        return /^built-in audio$/i.test(t) ? Lang.t("Onboard") : (t || full || Lang.t("Unknown device"))
    }
    function deviceIcon(n) {
        if (!n) return "volume_off"
        const text = ((n.description || "") + " " + (n.name || "") + " " + nodeProp(n, "device.form-factor")).toLowerCase()
        if ((n.name || "").startsWith("bluez") || /headphone/.test(text)) return /headset/.test(text) ? "headset_mic" : "headphones"
        if (/hdmi|displayport|\bdp\b/.test(text)) return "monitor"
        if (/headset/.test(text)) return "headset_mic"
        return "speaker"
    }
    function appName(n) { return nodeProp(n, "application.name") || (n && (n.description || n.name)) || Lang.t("Application") }

    // Bound so volume and mute can be read. Changed after the PipeWire event
    // that moved the default (connecting headphones does), never inside it:
    // unbinding a node while PipeWire is still announcing it crashes
    // Quickshell (pw_proxy_destroy).
    property var tracked: []
    function retrack() {
        const want = [root.sink, root.source].filter(n => !!n)
        if (want.length !== tracked.length || want.some((n, i) => n !== tracked[i])) tracked = want
    }
    onSinkChanged: Qt.callLater(retrack)
    onSourceChanged: Qt.callLater(retrack)
    Component.onCompleted: { retrack(); Qt.callLater(findFx) }
    PwObjectTracker { objects: root.tracked }

    // Apps that are recording right now (a call, a voice message, a recorder).
    // Not counted: streams that only listen to an output or watch a level
    // (Wallpaper Engine's sound reaction, the level meter in Settings) and
    // Bluetooth's own internal capture.
    function watchOnly(n) {
        const p = n.properties || {}
        const yes = v => v === true || v === "true"
        return yes(p["stream.capture.sink"]) || yes(p["stream.monitor"]) || p["media.category"] === "Monitor"
            || String(p["media.class"] || "").endsWith("/Internal")
    }
    readonly property var listeners: Pipewire.nodes.values.filter(n => n.isStream && !n.isSink && !!n.audio && !watchOnly(n) && !own(n))
    readonly property bool micInUse: listeners.length > 0

    // ======================================================================
    // Sound effects and filters. Each filter is a PipeWire filter-chain run
    // as Voidline's own small PipeWire client (`pipewire -c <file>`), so
    // nothing in ~/.config/pipewire changes and PipeWire is never restarted;
    // switching a filter off ends that process. Both are WirePlumber "smart
    // filters": they slip in front of whichever output or microphone is in
    // use, and are never picked as the default themselves.
    // Their nodes are named voidline.*; lists of devices leave them out.
    function own(n) { return !!n && (n.name || "").startsWith("voidline.") }

    readonly property string fxDir: Quickshell.env("HOME") + "/.config/voidline/audio"
    // Write the config, then become the PipeWire client; it ends with the shell.
    function fxCommand(file, text) {
        return Shell.solo("fx-" + file.split("/").pop(), ["setpriv", "--pdeathsig", "TERM", "--", "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s" "$2" > "$1" && exec pipewire -c "$1"', "sh", file, text])
    }
    function fxConf(module) {
        return 'context.properties = { log.level = 0 }\n'
            + 'context.spa-libs = { audio.convert.* = audioconvert/libspa-audioconvert support.* = support/libspa-support }\n'
            + 'context.modules = [\n'
            + '  { name = libpipewire-module-rt args = { } flags = [ ifexists nofail ] }\n'
            + '  { name = libpipewire-module-protocol-native }\n'
            + '  { name = libpipewire-module-client-node }\n'
            + '  { name = libpipewire-module-adapter }\n'
            + module + '\n]\n'
    }
    // Change controls of a running filter without restarting it.
    function setControls(node, pairs) {
        if (!node) return
        const list = pairs.map(p => '"' + p[0] + '" ' + Number(p[1]).toFixed(2)).join(" ")
        Quickshell.execDetached(["pw-cli", "set-param", String(node.id), "Props", "{ params = [ " + list + " ] }"])
    }

    // ---- equaliser ---------------------------------------------------------------------
    // Six bands; the outer two are shelves. Gains in dB, -12 … +12.
    readonly property var eqFreqs: [
        { f: 64, label: "64", type: "bq_lowshelf", q: 0.7 },
        { f: 250, label: "250", type: "bq_peaking", q: 1.0 },
        { f: 1000, label: "1k", type: "bq_peaking", q: 1.0 },
        { f: 2500, label: "2.5k", type: "bq_peaking", q: 1.0 },
        { f: 6000, label: "6k", type: "bq_peaking", q: 1.0 },
        { f: 12000, label: "12k", type: "bq_highshelf", q: 0.7 }
    ]
    readonly property var eqPresets: [
        { id: "flat", label: Lang.t("Flat"), gains: [0, 0, 0, 0, 0, 0] },
        { id: "bass", label: Lang.t("More bass"), gains: [6, 3, 0, 0, 0, 0] },
        { id: "voice", label: Lang.t("Voices"), gains: [-3, -1, 2, 3, 2, 0] },
        { id: "treble", label: Lang.t("More treble"), gains: [0, 0, 0, 1, 3, 5] },
        { id: "loud", label: Lang.t("Loudness"), gains: [5, 2, -1, 0, 2, 4] }
    ]
    // Gains belong to an output: headphones and speakers want different ones.
    readonly property string eqDevice: sink && !own(sink) ? (sink.name || "") : ""
    readonly property var eqGains: {
        // Lists from the settings file are Qt lists, not JS arrays.
        const g = Array.from((Config.eqBands || {})[eqDevice] ?? []).map(Number)
        return g.length === eqFreqs.length && g.every(v => isFinite(v)) ? g : [0, 0, 0, 0, 0, 0]
    }
    readonly property string eqPreset: (eqPresets.find(p => p.gains.every((v, i) => v === eqGains[i])) || { id: "custom" }).id
    function setEqGains(gains) {
        if (!eqDevice) return
        Config.eqBands = Object.assign({}, Config.eqBands || {}, { [eqDevice]: gains.map(v => Math.max(-12, Math.min(12, Math.round(v * 2) / 2))) })
    }
    function setEqBand(i, v) { const g = eqGains.slice(); g[i] = v; setEqGains(g) }
    function setEqPreset(id) { const p = eqPresets.find(x => x.id === id); if (p) setEqGains(p.gains) }

    readonly property string eqText: fxConf(
        '  { name = libpipewire-module-filter-chain args = {\n'
        + '      node.description = "Voidline equaliser" media.name = "Voidline equaliser"\n'
        + '      filter.graph = {\n'
        + '        nodes = [\n'
        + eqFreqs.map((b, i) => '          { type = builtin name = b' + (i + 1) + ' label = ' + b.type
            + ' control = { "Freq" = ' + b.f.toFixed(1) + ' "Q" = ' + b.q.toFixed(2) + ' "Gain" = 0.0 } }').join("\n") + '\n'
        + '        ]\n'
        + '        links = [\n'
        + eqFreqs.slice(1).map((b, i) => '          { output = "b' + (i + 1) + ':Out" input = "b' + (i + 2) + ':In" }').join("\n") + '\n'
        + '        ]\n'
        + '      }\n'
        + '      audio.channels = 2 audio.position = [ FL FR ]\n'
        + '      capture.props = { node.name = "voidline.eq" media.class = Audio/Sink node.description = "Voidline equaliser"\n'
        + '        filter.smart = true filter.smart.name = "voidline.eq" }\n'
        + '      playback.props = { node.name = "voidline.eq.out" node.passive = true }\n'
        + '  } }')
    Process {
        id: eqProc
        running: Config.eqOn && Pipewire.ready
        command: root.fxCommand(root.fxDir + "/eq.conf", root.eqText)
        onRunningChanged: Qt.callLater(root.findFx)
    }
    // The running equaliser's node, found after PipeWire settles.
    property PwNode eqNode: null
    property PwNode noiseNode: null
    function findFx() {
        const all = Pipewire.nodes.values
        const eq = eqProc.running ? (all.find(n => n.name === "voidline.eq") ?? null) : null
        if (eq !== eqNode) eqNode = eq
        const nf = noiseProc.running ? (all.find(n => n.name === "voidline.mic") ?? null) : null
        if (nf !== noiseNode) noiseNode = nf
    }
    Connections {
        target: Pipewire.nodes
        function onValuesChanged() { Qt.callLater(root.findFx) }
    }
    function applyEq() { if (eqNode) setControls(eqNode, eqGains.map((g, i) => ["b" + (i + 1) + ":Gain", g])) }
    onEqNodeChanged: applyEq()
    onEqGainsChanged: eqApply.restart()
    // Dragging a band sends at most ten changes a second.
    Timer { id: eqApply; interval: 100; onTriggered: root.applyEq() }

    // ---- noise filter for the microphone ---------------------------------------------
    // rnnoise (package noise-suppression-for-voice). The capture side is
    // passive, so the microphone (and a Bluetooth headset's call mode) is
    // only used while an app records.
    property bool noiseAvailable: false
    Process {
        id: noiseCheck
        running: true
        command: ["sh", "-c", "for d in /usr/lib/ladspa /usr/lib64/ladspa /usr/local/lib/ladspa; do [ -f \"$d/librnnoise_ladspa.so\" ] && exit 0; done; exit 1"]
        onExited: code => root.noiseAvailable = code === 0
    }
    function recheckNoise() { noiseCheck.running = true }
    readonly property string noiseText: fxConf(
        '  { name = libpipewire-module-filter-chain args = {\n'
        + '      node.description = "Microphone, noise filtered" media.name = "Microphone, noise filtered"\n'
        + '      filter.graph = { nodes = [ { type = ladspa name = rnnoise plugin = "librnnoise_ladspa" label = noise_suppressor_mono\n'
        + '        control = { "VAD Threshold (%)" = 50.0 } } ] }\n'
        + '      audio.position = [ MONO ]\n'
        + '      capture.props = { node.name = "voidline.mic.in" node.passive = true }\n'
        + '      playback.props = { node.name = "voidline.mic" media.class = Audio/Source node.description = "Microphone, noise filtered"\n'
        + '        filter.smart = true filter.smart.name = "voidline.mic" }\n'
        + '  } }')
    Process {
        id: noiseProc
        running: Config.noiseFilter && root.noiseAvailable && Pipewire.ready
        command: root.fxCommand(root.fxDir + "/noise.conf", root.noiseText)
        onRunningChanged: Qt.callLater(root.findFx)
    }
    function applyNoise() { if (noiseNode) setControls(noiseNode, [["rnnoise:VAD Threshold (%)", Config.noiseVad]]) }
    onNoiseNodeChanged: applyNoise()
    Connections { target: Config; function onNoiseVadChanged() { noiseApply.restart() } }
    Timer { id: noiseApply; interval: 150; onTriggered: root.applyNoise() }

    // ---- system sounds ----------------------------------------------------------------
    // Short sounds from the freedesktop sound theme, for what happens on the
    // computer itself. Not while "Do not disturb" or a game runs.
    property double lastChime: 0
    function chime(id) {
        if (!Config.systemSounds || Config.doNotDisturb || GamingMode.active) return
        const now = Date.now()
        if (now - lastChime < 150) return
        lastChime = now
        Quickshell.execDetached(["canberra-gtk-play", "-i", id, "-d", "Voidline"])
    }
    // Played on purpose (the switch in Settings), even with the setting off.
    function preview() { Quickshell.execDetached(["canberra-gtk-play", "-i", "bell", "-d", "Voidline"]) }
    // Devices coming and going, after the first few seconds.
    property bool settled: false
    Timer { running: true; interval: 6000; onTriggered: root.settled = true }
    property int btCount: -1
    Connections {
        target: Bt
        function onConnectedChanged() {
            const n = Bt.connected.length
            if (root.settled && root.btCount >= 0 && n !== root.btCount) root.chime(n > root.btCount ? "device-added" : "device-removed")
            root.btCount = n
        }
    }
    Connections {
        target: Battery
        function onOnBatteryChanged() { if (root.settled && Battery.available) root.chime(Battery.onBattery ? "power-unplug" : "power-plug") }
    }
}
