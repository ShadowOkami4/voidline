pragma Singleton

import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.Pipewire
import QtQuick
import qs.core

// Bluetooth in one place for Settings, the quick tile and its mini menu.
// Switching on first lifts the radio block (rfkill): on many laptops the
// adapter is "soft blocked" after boot or airplane mode, and asking BlueZ to
// power it on then silently does nothing.
Singleton {
    id: root

    readonly property var adapters: Bluetooth.adapters.values
    property string selected: ""
    readonly property var adapter: adapters.find(a => a.adapterId === selected)
        || Bluetooth.defaultAdapter || adapters[0] || null
    readonly property bool available: !!adapter
    readonly property bool on: !!adapter && adapter.enabled
    // True from the click until the adapter reports back.
    property bool switching: false
    property string issue: ""
    property string agentIssue: ""
    property bool agentReady: false
    property string scanIssue: ""
    readonly property string message: issue || (on ? agentIssue || scanIssue : "")
    Component.onCompleted: if (!adapter) diagnose()
    function diagnose() { if (!diagnosis.running) { diagnosis.device = adapter; diagnosis.running = true } }
    Process {
        id: diagnosis
        property var device: null
        command: ["sh", "-c", `
if ! ls -d /sys/class/bluetooth/hci* >/dev/null 2>&1; then echo missing
elif ! systemctl is-active --quiet bluetooth.service || ! busctl --system --no-pager list | grep -q '^org[.]bluez '; then echo service
elif rfkill -n -o DEVICE,TYPE,HARD | awk -v id="$1" '$2=="bluetooth" && (id=="" || $1==id) && $3=="blocked" {found=1} END {exit !found}'; then echo blocked
else echo power; fi`, "sh", device?.adapterId || ""]
        stdout: StdioCollector {
            onStreamFinished: {
                if (diagnosis.device !== root.adapter) { if (!root.adapter) Qt.callLater(root.diagnose); return }
                if (root.on) { root.issue = ""; return }
                root.issue = text.trim() === "blocked" ? Lang.t("Bluetooth is hardware blocked. Check the radio switch.")
                    : text.trim() === "service" ? Lang.t("BlueZ unavailable. Start bluetooth.service and check D-Bus.")
                    : text.trim() === "missing" ? Lang.t("No controller detected. Check the adapter and firmware.")
                    : Lang.t("Bluetooth did not respond. Check rfkill and BlueZ.")
            }
        }
    }
    onAdapterChanged: {
        powerOn.stop()
        powerOffCheck.stop()
        switching = false
        clearOperation()
        issue = ""
        if (!adapter) diagnose()
        Qt.callLater(syncScan)
    }
    Timer { interval: 8000; repeat: true; running: !root.adapter; onTriggered: root.diagnose() }

    property bool menuOpen: false
    property bool pageOpen: false
    readonly property bool wantsScan: on && (menuOpen || pageOpen)
    property var scanningAdapter: null
    onWantsScanChanged: Qt.callLater(syncScan)
    function syncScan() {
        if (scanningAdapter && (scanningAdapter !== adapter || !wantsScan)) {
            if (scanningAdapter.enabled) scanningAdapter.discovering = false
            scanningAdapter = null
        }
        scanIssue = ""
        scanCheck.stop()
        if (!wantsScan || !adapter) return
        scanningAdapter = adapter
        adapter.discovering = true
        scanCheck.restart()
    }
    Timer {
        id: scanCheck
        interval: 5000
        onTriggered: if (root.wantsScan && !root.adapter?.discovering)
            root.scanIssue = Lang.t("Scan failed. Reopen Bluetooth settings to retry.")
    }

    property var pendingDevice: null
    property string operation: ""
    function clearOperation() {
        deadline.stop()
        pairSettled.stop()
        pendingDevice = null
        operation = ""
    }
    function perform(d, action) {
        if (!on || !d) return
        if (pendingDevice) { issue = Lang.t("Wait for the current Bluetooth operation to finish."); return }
        if (action === "pair" && !agentReady) {
            if (!agentIssue) agentIssue = Lang.t("Waiting for the pairing agent. Try again shortly.")
            if (!agent.running) again.restart()
            return
        }
        issue = ""
        operation = action
        pendingDevice = d
        deadline.restart()
        if (action === "pair") d.pair()
        else if (action === "connect") connectDevice(d)
        else d.disconnect()
    }
    readonly property bool succeeded: !!pendingDevice && (operation === "pair"
        ? pendingDevice.paired || pendingDevice.bonded
        : operation === "connect" ? ready(pendingDevice) : !pendingDevice.connected)

    // ---- stereo audio -----------------------------------------------------------------
    // Headphones often link up in the hands-free profile only, or with no
    // audio profile at all: BlueZ says "connected" but PipeWire has no output.
    // For those, connecting asks for A2DP (the stereo sink UUID) explicitly
    // and "connected" means a bluez_output node for that address exists.
    readonly property var audioOutputs: Pipewire.nodes.values.filter(n => n.isSink && !n.isStream && (n.name || "").startsWith("bluez_output."))
    readonly property string connectingAudio: audioConnect.running ? audioConnect.address : ""
    function headphones(d) { return /headset|headphone/.test(d?.icon || "") }
    function ready(d) {
        if (!d) return false
        if (!(d.paired || d.bonded) || !headphones(d)) return d.connected
        const address = String(d.address || "").replace(/:/g, "_").toLowerCase()
        return address.length > 0 && audioOutputs.some(n => n.name.toLowerCase().startsWith("bluez_output." + address + "."))
    }
    // Linked, but without a stereo output yet.
    function audioMissing(d) { return !!d && d.connected && !ready(d) }
    function connectDevice(d) {
        if (!(d.paired || d.bonded) || !headphones(d) || audioConnect.running) { d.connect(); return }
        audioConnect.address = d.address
        audioConnect.running = true
    }
    Process {
        id: audioConnect
        property string address: ""
        command: ["sh", "-c", `
ctl=$(command -v bluetoothctl) || ctl="$HOME/.local/lib/voidline/bluetoothctl"
[ -x "$ctl" ] || exit 127
exec timeout 20 "$ctl" connect "$1" 0000110b-0000-1000-8000-00805f9b34fb`, "sh", address]
        onExited: code => {
            // Success is judged by the PipeWire node (see `succeeded`), not the exit code.
            if (code === 0 || root.pendingDevice?.address !== audioConnect.address || root.succeeded) return
            root.issue = code === 127 ? Lang.t("Pairing needs bluetoothctl. Install bluez-utils.")
                : Lang.t("Stereo audio did not connect. Check that the headphones are in range and available for stereo audio.")
            root.clearOperation()
        }
    }
    onSucceededChanged: if (succeeded) Qt.callLater(checkResult)
    function checkResult() { if (succeeded) { issue = ""; clearOperation() } }
    Connections {
        target: root.pendingDevice
        ignoreUnknownSignals: true
        function onPairingChanged() {
            if (root.operation === "pair" && !root.pendingDevice?.pairing) pairSettled.restart()
        }
    }
    Timer {
        id: pairSettled
        interval: 1200
        onTriggered: if (root.operation === "pair" && !root.succeeded && !root.pendingDevice?.pairing) {
            root.issue = Lang.t("Pairing failed. Put the device in pairing mode and retry.")
            root.clearOperation()
        }
    }
    Timer {
        id: deadline
        // Longer than the 20 s an A2DP connect may take.
        interval: root.operation === "pair" ? 45000 : 22000
        onTriggered: {
            if (!root.succeeded) {
                if (root.operation === "pair" && root.pendingDevice?.pairing) root.pendingDevice.cancelPair()
                root.issue = root.operation === "pair" ? Lang.t("Pairing failed. Put the device in pairing mode and retry.")
                    : root.operation === "connect" ? Lang.t("Connection failed. Disconnect the device from other hosts and retry.")
                    : Lang.t("Disconnect failed. Check the device and retry.")
            }
            root.clearOperation()
        }
    }

    readonly property var all: adapter ? adapter.devices.values : []
    readonly property var mine: all.filter(d => d.paired || d.bonded || d.connected)
        .sort((a, b) => (b.connected - a.connected) || a.name.localeCompare(b.name))
    readonly property var nearby: all.filter(d => !(d.paired || d.bonded || d.connected) && d.name.length > 0)
        .sort((a, b) => a.name.localeCompare(b.name))
    readonly property var connected: mine.filter(d => ready(d))

    function setOn(v) {
        issue = ""
        if (!adapter) { diagnose(); return }
        if (!v) { powerOn.stop(); switching = false; adapter.enabled = false; powerOffCheck.restart(); return }
        powerOffCheck.stop()
        switching = true
        Quickshell.execDetached(["rfkill", "unblock", "bluetooth"])
        powerOn.tries = 0
        powerOn.restart()
    }
    Timer {
        id: powerOffCheck
        interval: 4000
        onTriggered: if (root.on) root.issue = Lang.t("Bluetooth did not turn off. Check BlueZ.")
    }
    // The unblock takes a moment to reach BlueZ; try a few times.
    Timer {
        id: powerOn
        property int tries: 0
        interval: 500
        onTriggered: {
            if (!root.adapter) { root.switching = false; return }
            if (root.adapter.enabled) { root.switching = false; return }
            root.adapter.enabled = true
            if (++tries < 6) restart()
            else { root.switching = false; root.diagnose() }
        }
    }
    onOnChanged: {
        if (on) { powerOn.stop(); switching = false; issue = "" }
        else { clearOperation(); agentIssue = ""; ask = null }
    }

    // ---- pairing questions ------------------------------------------------------------
    // Some devices want a number compared or a code typed before they pair.
    // BlueZ puts such questions to an "agent"; without one, pairing those
    // devices just fails. The agent here is bluetoothctl, kept running while
    // Bluetooth is on: its questions are read from its output and shown by
    // PairDialog, the answer is written back to it.
    //
    // ask: null, or { kind, code }
    //   confirm  both sides show `code`; yes or no
    //   show     type `code` on the device
    //   pin      the user types the device's PIN
    //   passkey  the user types a number of up to six digits
    //   accept   yes or no, nothing to compare
    //   service  a known device wants to connect; yes or no
    property var ask: null
    // The device the question is about, as far as it can be told.
    readonly property var asking: all.find(d => d.pairing) ?? null
    property real answered: 0
    property string heard: ""

    function answer(text) {
        if (!ask) return
        if (Backend.connected) Backend.btAnswer(text)
        else agent.write(text + "\n")
        answered = Date.now()
        ask = null
    }
    function refuse() {
        if (!ask) return
        const kind = ask.kind
        answered = Date.now()
        ask = null
        if (Backend.connected && kind !== "show") Backend.btAnswer("no")
        else if (kind === "confirm" || kind === "accept" || kind === "service") agent.write("no\n")
        // A question that waits for a code is ended by stopping the pairing.
        else for (const d of all) if (d.pairing) d.cancelPair()
    }
    // A shown code has done its job once nothing is pairing any more.
    onAskingChanged: if (!asking && ask && ask.kind === "show") ask = null

    function hear(data) {
        // Drop colours and cursor movement; keep the tail, questions are short.
        heard = (heard + data).replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "").replace(/\r/g, "\n").slice(-600)
        if (!agentReady && heard.includes("Default agent request successful")) {
            agentReady = true
            agentIssue = ""
            agentCheck.stop()
        }
        if (/Request canceled|Agent unregistered/.test(heard)) { ask = null; heard = ""; return }
        // bluetoothctl repeats the question when it echoes the answer.
        if (Date.now() - answered < 1500) { heard = ""; return }
        let m
        if ((m = heard.match(/Confirm passkey (\d+) \(yes\/no\):/))) ask = { kind: "confirm", code: m[1] }
        else if (/Enter PIN code:/.test(heard)) ask = { kind: "pin", code: "" }
        else if (/Enter passkey \(number/.test(heard)) ask = { kind: "passkey", code: "" }
        else if (/Accept pairing \(yes\/no\):/.test(heard)) ask = { kind: "accept", code: "" }
        else if (/Authorize service \S+ \(yes\/no\):/.test(heard)) ask = { kind: "service", code: "" }
        else if ((m = heard.match(/\] Passkey: (\d+)/)) || (m = heard.match(/\] PIN code: (\S+)/))) ask = { kind: "show", code: m[1] }
        else return
        heard = ""
    }

    // Through voidlined when it is there: it is the agent then, for every
    // shell at once, and puts its questions here.
    Binding { target: Backend; property: "btWanted"; value: root.on }
    readonly property bool viaBackend: Backend.connected
    onViaBackendChanged: { ask = null; agentReady = viaBackend && Backend.btReady; if (viaBackend) agentIssue = "" }
    Connections {
        target: Backend
        function onBtReadyChanged() { if (root.viaBackend) { root.agentReady = Backend.btReady; if (Backend.btReady) root.agentIssue = "" } }
        function onBtAsk(a) {
            if (!root.viaBackend) return
            if (a.kind === "show" && root.ask && root.ask.kind === "show" && root.ask.code === a.code) return
            root.ask = { kind: a.kind, code: a.code || "" }
        }
        function onBtCancel() { if (root.viaBackend) root.ask = null }
    }
    Timer {
        id: agentCheck
        interval: 8000
        onTriggered: if (root.on && !root.agentReady && agent.running) agent.running = false
    }
    Process {
        id: agent
        command: Shell.solo("bt-agent", ["sh", "-c", `
ctl=$(command -v bluetoothctl) || ctl="$HOME/.local/lib/voidline/bluetoothctl"
[ -x "$ctl" ] || exit 127
exec "$ctl" --agent KeyboardDisplay`])
        running: root.on && !Backend.connected
        stdinEnabled: true
        onStarted: { agentCheck.restart(); root.heard = ""; write("default-agent\n") }
        stdout: SplitParser { splitMarker: ""; onRead: data => root.hear(data) }
        onExited: code => {
            agentCheck.stop()
            if (Backend.connected) { root.agentReady = Backend.btReady; return }
            root.agentReady = false
            root.ask = null
            if (!root.on) return
            root.agentIssue = code === 127 ? Lang.t("Pairing needs bluetoothctl. Install bluez-utils.")
                : Lang.t("Bluetooth pairing agent stopped. Retrying…")
            again.restart()
        }
    }
    // bluetoothctl ends when the Bluetooth service restarts; start it again.
    Timer { id: again; interval: 5000; onTriggered: if (root.on && !agent.running && !Backend.connected) agent.running = true }

    function glyph(d) {
        const i = d.icon || ""
        if (i.includes("headset") || i.includes("headphone")) return "headphones"
        if (i.includes("audio")) return "speaker"
        if (i.includes("mouse")) return "mouse"
        if (i.includes("keyboard")) return "keyboard"
        if (i.includes("phone")) return "smartphone"
        if (i.includes("gaming")) return "sports_esports"
        if (i.includes("computer")) return "computer"
        return "bluetooth"
    }
}
