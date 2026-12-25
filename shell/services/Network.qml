pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Networking
import QtQuick
import qs.core

// Deliberately small: connection state via NetworkManager's `nmcli monitor`
// (event driven, no polling). Without NetworkManager the shell still works
// and simply shows a neutral icon. Full Wi-Fi management comes with Settings.
Singleton {
    id: root

    property bool available: false
    property string type: ""        // "wifi" | "ethernet" | ""
    property string name: ""
    property bool wifiEnabled: false
    readonly property bool hasWifi: available && Networking.devices.values.some(d => d.type === DeviceType.Wifi)
    onHasWifiChanged: debounce.restart()
    readonly property bool connected: type.length > 0
    readonly property string icon: !available ? "language"
        : (!hasWifi || type === "ethernet" ? "lan" : (type === "wifi" ? "wifi" : (wifiEnabled ? "wifi_find" : "wifi_off")))
    readonly property string label: !available ? Lang.t("Network") : (connected ? name : (wifiEnabled || !hasWifi ? Lang.t("Not connected") : Lang.t("Wi-Fi off")))

    function setWifi(on) {
        if (!hasWifi) return
        wifiEnabled = on
        Quickshell.execDetached(["nmcli", "radio", "wifi", on ? "on" : "off"])
    }
    function refresh() { if (Backend.connected) take(Backend.network); else query.running = true }
    // From voidlined, when it is there (NetworkManager over D-Bus).
    function take(n) {
        if (!n) return
        available = n.available === true
        wifiEnabled = n.wifiEnabled === true
        type = n.type || ""
        name = n.name || ""
    }
    Connections { target: Backend; function onNetworkChanged() { root.take(Backend.network) } }
    Component.onCompleted: take(Backend.network)

    Process {
        id: query
        running: true
        command: ["sh", "-c", "command -v nmcli >/dev/null && nmcli -t general status >/dev/null 2>&1 || exit 3; echo \"radio:$(nmcli radio wifi)\"; nmcli -t -f TYPE,NAME connection show --active"]
        stdout: StdioCollector {
            onStreamFinished: {
                let type = "", name = ""
                for (const line of text.split("\n")) {
                    if (line.startsWith("radio:")) root.wifiEnabled = line.endsWith("enabled")
                    else if (line.startsWith("802-3-ethernet:")) { type = "ethernet"; name = line.slice(15) }
                    else if (line.startsWith("802-11-wireless:") && type !== "ethernet") { type = "wifi"; name = line.slice(16) }
                }
                root.type = type
                root.name = name
            }
        }
        onExited: code => {
            if (Backend.connected) { root.take(Backend.network); return }
            root.available = code === 0
            if (code === 0) monitor.running = true
        }
    }

    Process {
        id: monitor
        running: false
        onRunningChanged: if (running && Backend.connected) running = false
        command: Shell.solo("nmcli", ["nmcli", "monitor"])
        stdout: SplitParser { onRead: debounce.restart() }
        onExited: debounce.restart()
    }

    // nmcli monitor exits with NetworkManager. Probe only while disconnected.
    Timer { interval: 5000; repeat: true; running: !root.available && !Backend.connected; onTriggered: root.refresh() }
    // voidlined gone again: back to nmcli.
    property bool viaBackend: Backend.connected
    onViaBackendChanged: { if (viaBackend) monitor.running = false; else refresh() }
    Timer { id: debounce; interval: 400; onTriggered: root.refresh() }
}
