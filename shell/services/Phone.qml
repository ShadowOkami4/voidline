pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Your phone, through KDE Connect: battery, ring it, send the clipboard,
// and its notifications on the desktop (KDE Connect sends those to the
// notification server itself). Talks to the KDE Connect daemon on the
// session bus; it starts on demand and is started with the session once
// KDE Connect is installed, so the phone can find the computer.
Singleton {
    id: root

    property bool read: false
    property bool installed: false
    property bool firewall: false      // ufw is on: ports 1714-1764 must be open
    property string myName: ""
    // [{ id, name, type, reachable, pair, charge, charging }]
    // pair: 0 not paired, 1 we asked, 2 the phone asks, 3 paired
    property var devices: []
    property bool watching: false      // a page shows them: look every few seconds

    readonly property var paired: devices.filter(d => d.pair === 3)
    readonly property var connected: paired.filter(d => d.reachable)
    readonly property var asking: devices.filter(d => d.pair === 2)
    readonly property var nearby: devices.filter(d => d.reachable && d.pair !== 3 && d.pair !== 2)
    readonly property var main: connected[0] ?? paired[0] ?? null

    function refresh() { if (!look.running) look.running = true }
    Component.onCompleted: refresh()
    Timer { interval: 3000; repeat: true; running: root.watching && root.installed; onTriggered: root.refresh() }
    Timer { interval: 60000; repeat: true; running: !root.watching && root.installed; onTriggered: root.refresh() }

    readonly property string bus: "org.kde.kdeconnect"
    function dev(id) { return "/modules/kdeconnect/devices/" + id }
    function call(path, iface, method, sig, args) {
        if (!/^[A-Za-z0-9_\/]+$/.test(path)) return
        Quickshell.execDetached(["busctl", "--user", "call", bus, path, iface, method].concat(sig ? [sig].concat(args || []) : []))
        poke.restart()
    }
    Timer { id: poke; interval: 700; onTriggered: root.refresh() }

    function pair(id) { call(dev(id), "org.kde.kdeconnect.device", "requestPairing") }
    function accept(id) { call(dev(id), "org.kde.kdeconnect.device", "acceptPairing") }
    function reject(id) { call(dev(id), "org.kde.kdeconnect.device", "rejectPairing") }
    function unpair(id) { call(dev(id), "org.kde.kdeconnect.device", "unpair") }
    function ring(id) { call(dev(id) + "/findmyphone", "org.kde.kdeconnect.device.findmyphone", "ring") }
    function ping(id) { call(dev(id) + "/ping", "org.kde.kdeconnect.device.ping", "sendPing") }
    function sendClipboard(id) { call(dev(id) + "/clipboard", "org.kde.kdeconnect.device.clipboard", "sendClipboard") }
    function openApp() {
        Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv, "kdeconnect-app"])
    }
    // Opens the ports KDE Connect uses in ufw (asks for the password).
    function openFirewall() {
        Packages.start("install", Lang.t("Firewall rule for KDE Connect"), ["pkexec", "sh", "-c",
            "ufw allow 1714:1764/udp comment 'KDE Connect' && ufw allow 1714:1764/tcp comment 'KDE Connect'"])
    }
    Connections {
        target: Packages
        function onBusyChanged() {
            if (Packages.busy !== "") return
            if (Packages.lastOk && Packages.lastDone === Lang.t("Firewall rule for KDE Connect")) Config.phoneFirewall = true
            root.refresh()
        }
    }

    Process {
        id: look
        command: ["sh", "-c", `
command -v kdeconnect-cli >/dev/null || exit 0
echo installed
systemctl is-active -q ufw 2>/dev/null && echo firewall
B=org.kde.kdeconnect
v() { sed 's/^[a-z]* //; s/^"//; s/"$//'; }
p() { busctl --user get-property $B "$1" "$2" "$3" 2>/dev/null | v; }
echo "me=$(busctl --user call $B /modules/kdeconnect org.kde.kdeconnect.daemon announcedName 2>/dev/null | v)"
for id in $(busctl --user call $B /modules/kdeconnect org.kde.kdeconnect.daemon devices bb false false 2>/dev/null | grep -o '"[A-Za-z0-9_]*"' | tr -d '"'); do
    d=/modules/kdeconnect/devices/$id
    pair=$(p $d org.kde.kdeconnect.device pairState)
    [ -n "$pair" ] || { [ "$(p $d org.kde.kdeconnect.device isPaired)" = true ] && pair=3 || pair=0; }
    printf 'dev=%s|%s|%s|%s|%s|%s|%s\\n' "$id" "$(p $d org.kde.kdeconnect.device name | tr '|' ' ')" \\
        "$(p $d org.kde.kdeconnect.device type)" "$(p $d org.kde.kdeconnect.device isReachable)" "$pair" \\
        "$(p $d/battery org.kde.kdeconnect.device.battery charge)" "$(p $d/battery org.kde.kdeconnect.device.battery isCharging)"
done
exit 0`]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                root.installed = lines.includes("installed")
                root.firewall = lines.includes("firewall")
                const list = []
                for (const l of lines) {
                    if (l.startsWith("me=")) root.myName = l.slice(3)
                    if (!l.startsWith("dev=")) continue
                    const f = l.slice(4).split("|")
                    if (f.length < 7 || !f[0]) continue
                    const charge = parseInt(f[5])
                    list.push({ id: f[0], name: f[1] || f[0], type: f[2] || "phone", reachable: f[3] === "true",
                        pair: parseInt(f[4]) || 0, charge: isNaN(charge) || charge < 0 ? -1 : charge, charging: f[6] === "true" })
                }
                root.devices = list
                root.read = true
            }
        }
    }
}
