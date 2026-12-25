pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// voidlined, Voidline's background service (daemon/ in the repository):
// system load, network, drives, device and session events over one
// socket, instead of a monitor program for each. While it is not there
// (not installed, or stopped) the services use their own programs as
// before, so nothing is missing; once it answers they hand over, and back
// again if it goes away. VOIDLINE_NO_DAEMON=1 leaves it unused.
Singleton {
    id: root

    readonly property bool wanted: Quickshell.env("VOIDLINE_NO_DAEMON") !== "1"
    readonly property string path: Quickshell.env("VOIDLINE_DAEMON_SOCKET") || ((Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/voidline/voidlined.sock")
    // Connected and greeted: the services rely on it from then on.
    property bool connected: false
    property string version: ""
    // The latest network state ({ available, wifiEnabled, type, name }).
    property var network: null

    signal sys(var reading)
    signal power(var reading)
    signal drives()
    signal udev(string subsystem, string action)
    signal login(string event)
    // A scanned folder changed: "steam", "grid" or "engine".
    signal changed(string what)

    // VPN connections from NetworkManager ([{ name, active }]), null until known.
    property var vpn: null

    // The Bluetooth pairing agent: wanted while Bluetooth is on (Bt sets it).
    property bool btWanted: false
    property bool btReady: false
    signal btAsk(var ask)
    signal btCancel()
    onBtWantedChanged: send({ bt: btWanted })
    function btAnswer(text) { send({ btAnswer: String(text) }) }

    // Live audio bars (Cava sets barsWanted); barsFailed: no sound server
    // for the service, cava draws them instead.
    property bool barsWanted: false
    property bool barsFailed: false
    signal barsRead(var values)
    onBarsWantedChanged: send({ bars: barsWanted })

    // Monitor brightness over the cable: raw value, as the monitor counts.
    function ddc(bus, value) { send({ ddc: { bus: bus, value: Math.round(value) } }) }

    // How often the system load is wanted (ms, 0 = not at all).
    property int sysRate: 0
    onSysRateChanged: send({ sys: sysRate })
    // Heat and the graphics card's draw (PcPower), ms; 0 = not wanted.
    property int powerRate: 0
    onPowerRateChanged: send({ power: powerRate })

    // Right after the shell starts it may not have answered yet: work for
    // it waits until it does, or a second and a half at most.
    property bool settled: false
    property var queued: []
    function soon(fn) { if (settled) fn(); else queued.push(fn) }
    onSettledChanged: { const q = queued; queued = []; for (const fn of q) fn() }
    Timer { interval: 1500; running: true; onTriggered: root.settled = true }

    // Scans ("steam", "grid", "engine"): false when it is not there (the
    // caller uses its own program then); done(null) if it goes away before
    // answering.
    // An older service that does not know a request leaves it unanswered:
    // after ten seconds the caller is told so.
    property int asked: 0
    property var waiting: ({})
    property int open: 0
    // `extra`: more fields for the request (the text of a QR code).
    function ask(what, done, extra) {
        if (!connected) return false
        const id = ++asked
        waiting[id] = { done: done, at: Date.now() }
        open++
        send(Object.assign({ req: what, id: id }, extra || {}))
        return true
    }
    function answered(id, data) {
        const w = waiting[id]
        if (!w) return
        delete waiting[id]
        open--
        w.done(data)
    }
    Timer {
        interval: 2000
        repeat: true
        running: root.open > 0
        onTriggered: {
            for (const id in root.waiting)
                if (Date.now() - root.waiting[id].at > 10000) root.answered(id, null)
        }
    }
    function send(o) {
        if (!sock.connected) return
        sock.write(JSON.stringify(o) + "\n")
        sock.flush()
    }
    function hear(line) {
        let m
        try { m = JSON.parse(line) } catch (e) { return }
        switch (m.topic) {
        case "hello":
            version = m.version || ""
            connected = true
            settled = true
            if (sysRate > 0) send({ sys: sysRate })
            if (powerRate > 0) send({ power: powerRate })
            if (btWanted) send({ bt: true })
            if (barsWanted) send({ bars: true })
            break
        case "network": network = m; break
        case "sys": sys(m); break
        case "power": power(m); break
        case "drives": drives(); break
        case "udev": udev(m.subsystem || "", m.action || ""); break
        case "login": login(m.event || ""); break
        case "changed": changed(m.what || ""); break
        case "vpn": vpn = m.list || []; break
        case "bt":
            if (m.ready !== undefined) btReady = m.ready === true
            if (m.ask) btAsk(m.ask)
            if (m.cancel) btCancel()
            break
        case "bars":
            if (m.error) barsFailed = true
            else if (m.v) barsRead(m.v)
            break
        case "reply": answered(m.id, m.data ?? null); break
        }
    }

    Socket {
        id: sock
        path: root.path
        parser: SplitParser { onRead: line => root.hear(line) }
        onConnectedChanged: {
            if (connected) { look.interval = 5000; return }
            root.connected = false
            root.network = null
            root.vpn = null
            root.btReady = false
            for (const id in root.waiting) root.answered(id, null)
        }
    }
    // Looks for it now and then while it is not there; a try costs only a
    // connect on a local socket, no program. Waits longer each time (up to
    // five minutes), so a shell without it does not fill its log.
    Timer {
        id: look
        interval: 5000
        repeat: true
        triggeredOnStart: true
        running: root.wanted && !sock.connected
        onTriggered: {
            sock.connected = true
            interval = Math.min(300000, interval * 2)
        }
    }
}
