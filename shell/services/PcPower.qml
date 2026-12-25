pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// What a computer on mains power draws and how warm it runs: the
// processor's temperature and the graphics card's draw, limit, heat and
// load. Read every 2 s while `users` > 0 (count up while shown), through
// voidlined (NVML, amdgpu hwmon); without it a small shell reader using
// hwmon and nvidia-smi. `history` keeps the last 40 readings of processor
// load and graphics load (0..1) for sparklines.
Singleton {
    id: root
    property int users: 0
    readonly property bool active: users > 0

    property int cpuHeat: 0            // °C, 0 when unknown
    // null, or { name, w (W, may be null), cap (W, 0 unknown), t (°C), load (%) }
    property var gpu: null
    property var cpuHistory: []
    property var gpuHistory: []

    function push(list, v) { const l = list.concat([Math.max(0, Math.min(1, v))]); return l.length > 40 ? l.slice(l.length - 40) : l }
    function take(d) {
        cpuHeat = d.ct || 0
        gpu = d.gpu && typeof d.gpu === "object" ? d.gpu : null
        cpuHistory = push(cpuHistory, Sys.cpu)
        if (gpu) gpuHistory = push(gpuHistory, (gpu.load || 0) / 100)
    }
    onActiveChanged: {
        if (active) { cpuHistory = []; gpuHistory = []; Sys.users += 1 }
        else Sys.users -= 1
    }

    Binding { target: Backend; property: "powerRate"; value: root.active ? 2000 : 0 }
    Connections { target: Backend; function onPower(d) { root.take(d) } }

    // Without voidlined.
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: root.active && !Backend.connected
        onTriggered: if (!reader.running) reader.running = true
    }
    Process {
        id: reader
        command: ["sh", "-c", `
for h in /sys/class/hwmon/hwmon*; do
  case "$(cat "$h/name" 2>/dev/null)" in
    coretemp|k10temp|zenpower) [ -z "$ct" ] && ct=$(cat "$h/temp1_input" 2>/dev/null) ;;
    amdgpu) amd="$(cat "$h/power1_average" 2>/dev/null || cat "$h/power1_input" 2>/dev/null)|$(cat "$h/power1_cap" 2>/dev/null)|$(cat "$h/temp1_input" 2>/dev/null)|$(cat "$h/device/gpu_busy_percent" 2>/dev/null)" ;;
  esac
done
echo "ct=$ct"
if command -v nvidia-smi >/dev/null; then echo "nv=$(nvidia-smi --query-gpu=name,power.draw,power.limit,temperature.gpu,utilization.gpu --format=csv,noheader,nounits 2>/dev/null | head -n1)"; fi
echo "amd=$amd"`]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = {}
                for (const line of text.split("\n")) { const i = line.indexOf("="); if (i > 0) o[line.slice(0, i)] = line.slice(i + 1).trim() }
                const d = { ct: Math.round((Number(o.ct) || 0) / 1000), gpu: null }
                const nv = (o.nv || "").split(",").map(x => x.trim())
                if (nv.length >= 5 && nv[0]) d.gpu = { name: nv[0], w: isNaN(Number(nv[1])) ? null : Number(nv[1]), cap: Number(nv[2]) || 0, t: Number(nv[3]) || 0, load: Number(nv[4]) || 0 }
                else if (o.amd && o.amd.split("|")[0]) {
                    const a = o.amd.split("|").map(Number)
                    d.gpu = { name: "AMD Radeon", w: a[0] / 1e6, cap: (a[1] || 0) / 1e6, t: (a[2] || 0) / 1000, load: a[3] || 0 }
                }
                root.take(d)
            }
        }
    }
}
