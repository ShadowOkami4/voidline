pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Live audio bars from cava (https://github.com/karlstav/cava), read from
// what PipeWire plays. Runs only while something shows the bars and music
// plays: views count up `users` while they are seen.
// Needs the package `cava`; without it `available` stays false and the
// views fall back to their still look.
Singleton {
    id: root

    property int users: 0
    readonly property int count: 32
    // `count` values from 0 to 1, low notes first.
    property var bars: []
    // cava installed, or voidlined reads the sound itself.
    property bool hasCava: false
    readonly property bool viaBackend: Backend.connected && !Backend.barsFailed
    readonly property bool available: hasCava || viaBackend
    readonly property bool running: proc.running || (viaBackend && Backend.barsWanted)

    Process {
        running: true
        command: ["sh", "-c", "command -v cava"]
        onExited: code => root.hasCava = code === 0
    }

    // Through voidlined when it is there: the same bars without cava.
    readonly property bool active: available && users > 0 && (wanted || hold)
    Binding { target: Backend; property: "barsWanted"; value: root.viaBackend && root.active }
    Connections {
        target: Backend
        function onBarsRead(v) { if (root.viaBackend && root.active) root.bars = v.slice(0, root.count).map(x => Math.min(1, x / 1000)) }
        function onBarsWantedChanged() { if (!Backend.barsWanted && !proc.running) root.bars = [] }
    }

    // Stops a little after the music stops, so the bars can fall.
    property bool hold: false
    Timer { id: holdOff; interval: 1500; onTriggered: root.hold = false }
    readonly property bool wanted: available && users > 0 && Media.playing
    onWantedChanged: if (wanted) { hold = true; holdOff.stop() } else holdOff.restart()

    Process {
        id: proc
        running: root.hasCava && !root.viaBackend && root.active
        command: Shell.solo("cava", ["sh", "-c", `cfg="\${XDG_RUNTIME_DIR:-/tmp}/voidline-cava.conf"
cat > "$cfg" <<EOF
[general]
bars = ${root.count}
framerate = 60
autosens = 1
[input]
method = pipewire
source = auto
[output]
method = raw
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = 1000
bar_delimiter = 59
frame_delimiter = 10
[smoothing]
noise_reduction = 70
EOF
exec cava -p "$cfg"`])
        stdout: SplitParser {
            onRead: line => {
                const v = line.split(";")
                const out = []
                for (let i = 0; i < root.count && i < v.length; i++) out.push(Math.min(1, (parseInt(v[i]) || 0) / 1000))
                if (out.length === root.count) root.bars = out
            }
        }
        onRunningChanged: if (!running) root.bars = []
    }
}
