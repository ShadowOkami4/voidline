pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Processor, memory and temperature at a glance. Reads /proc only while
// something is showing the numbers: `watching` for one user, or count up
// `users` for each of several (the widgets).
// How often: every 2 s, unless a view asks for faster (`rate(key, ms)`,
// down to 100 ms, like btop); the fastest asked wins. One small reader
// runs for as long as anyone watches and prints a line per reading, so a
// fast rate costs no new process each time.
Singleton {
    id: root

    property bool watching: false
    property int users: 0
    property real cpu: 0            // 0..1
    property real memory: 0         // 0..1
    property real memoryGb: 0
    property int temperature: 0     // degrees C, 0 when unknown
    property int uptime: 0          // seconds since the computer started

    // Rates asked by views: key -> ms. `interval` is the fastest of them.
    property var rates: ({})
    function rate(key, ms) {
        const r = Object.assign({}, rates)
        if (ms > 0) r[key] = Math.max(100, Math.round(ms)); else delete r[key]
        rates = r
    }
    readonly property int interval: {
        const v = Object.values(rates)
        return v.length ? Math.min(...v) : 2000
    }
    readonly property bool active: watching || users > 0

    function take(d) {
        if (d.cpu !== null && d.cpu !== undefined) cpu = d.cpu
        if (d.mt > 0) { memory = 1 - d.ma / d.mt; memoryGb = (d.mt - d.ma) / 1048576 }
        temperature = d.t || 0
        uptime = d.up || 0
    }

    readonly property string script: `import sys, time, glob, json
iv = max(0.1, float(sys.argv[1]) / 1000)
zones = glob.glob('/sys/class/thermal/thermal_zone*/temp')
prev = None
def num(p):
    try:
        with open(p) as f: return int(f.read().strip() or 0)
    except Exception: return 0
while True:
    with open('/proc/stat') as f: n = [int(x) for x in f.readline().split()[1:]]
    idle = n[3] + (n[4] if len(n) > 4 else 0); tot = sum(n)
    cpu = None if prev is None or tot <= prev[1] else 1 - (idle - prev[0]) / (tot - prev[1])
    prev = (idle, tot)
    mt = ma = 0
    with open('/proc/meminfo') as f:
        for l in f:
            if l.startswith('MemTotal:'): mt = int(l.split()[1])
            elif l.startswith('MemAvailable:'): ma = int(l.split()[1]); break
    t = max([num(z) for z in zones] or [0]) // 1000
    with open('/proc/uptime') as f: up = int(float(f.read().split()[0]))
    print(json.dumps({'cpu': cpu, 'mt': mt, 'ma': ma, 't': t, 'up': up}), flush=True)
    time.sleep(iv)
`

    // Through voidlined when it is there; otherwise a small reader of our
    // own (a new rate restarts it).
    Binding { target: Backend; property: "sysRate"; value: root.active ? root.interval : 0 }
    Connections { target: Backend; function onSys(d) { root.take(d) } }
    Process {
        id: stream
        property bool paused: false
        running: root.active && !paused && !Backend.connected
        command: Shell.solo("sysload", ["python3", "-u", "-c", root.script, String(root.interval)])
        stdout: SplitParser {
            onRead: line => { try { root.take(JSON.parse(line)) } catch (e) {} }
        }
    }
    onIntervalChanged: if (stream.running) { stream.paused = true; resume.restart() }
    Timer { id: resume; interval: 120; onTriggered: stream.paused = false }

    // One reading now, for things that only need it once (the uptime).
    Process {
        id: single
        command: ["sh", "-c", "cut -d. -f1 /proc/uptime"]
        stdout: StdioCollector { onStreamFinished: root.uptime = Number(text.trim()) || root.uptime }
    }
    function once() { if (!single.running && !stream.running && !(Backend.connected && root.active)) single.running = true }
}
