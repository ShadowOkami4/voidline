pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Elgato Stream Decks. Voidline finds them, gives them to your user (the
// system only lets apps write to them with a rule for their USB vendor),
// and works with StreamController, the Linux app that lays out the keys.
// Voidline's own actions are commands its keys can run.
Singleton {
    id: root

    readonly property bool ready: true

    property bool scanned: false
    // [{ name, product }] connected now.
    property var decks: []
    // A deck is connected but apps may not open it.
    property bool locked: false
    property bool hasRule: false
    // "flatpak" | "native" | ""
    property string app: ""
    property bool running: false
    property bool busy: false
    property string problem: ""

    readonly property string flatpakId: "com.core447.StreamController"
    readonly property var appCommand: app === "flatpak" ? ["flatpak", "run", flatpakId] : ["streamcontroller"]

    function refresh() { if (!scan.running) scan.running = true }

    Process {
        id: scan
        running: true
        command: ["sh", "-c", `
for d in /sys/bus/usb/devices/*; do
    [ "$(cat "$d/idVendor" 2>/dev/null)" = 0fd9 ] || continue
    printf '@@deck %s\\t%s\\n' "$(cat "$d/idProduct" 2>/dev/null)" "$(cat "$d/product" 2>/dev/null)"
done
for h in /sys/class/hidraw/hidraw*; do
    grep -qi '^HID_ID=.*:00000FD9:' "$h/device/uevent" 2>/dev/null || continue
    [ -r "/dev/\${h##*/}" ] && [ -w "/dev/\${h##*/}" ] || echo "@@locked"
done
ls /etc/udev/rules.d/ /usr/lib/udev/rules.d/ 2>/dev/null | grep -qi 'stream.\\{0,1\\}deck\\|elgato' && echo "@@rule"
command -v flatpak >/dev/null && flatpak info com.core447.StreamController >/dev/null 2>&1 && echo "@@app flatpak"
command -v streamcontroller >/dev/null && echo "@@app native"
pgrep -f '[Ss]tream[Cc]ontroller' >/dev/null && echo "@@running"
true`]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text
                root.decks = t.split("\n").filter(l => l.startsWith("@@deck ")).map(l => {
                    const p = l.slice(7).split("\t")
                    return { product: p[0] || "", name: (p[1] || "").trim() || "Stream Deck" }
                })
                root.locked = t.includes("@@locked")
                root.hasRule = t.includes("@@rule")
                root.app = t.includes("@@app flatpak") ? "flatpak" : (t.includes("@@app native") ? "native" : "")
                root.running = t.includes("@@running")
                root.scanned = true
            }
        }
    }

    // Plugged in or out: look again.
    Connections { target: Backend; function onUdev(subsystem, action) { if (subsystem === "usb") settle.restart() } }
    Process {
        running: !Backend.connected
        command: Shell.solo("udev-usb", ["sh", "-c", "exec udevadm monitor --udev --subsystem-match=usb 2>/dev/null"])
        stdout: SplitParser { onRead: line => { if (/ (add|remove) /.test(line)) settle.restart() } }
    }
    Timer { id: settle; interval: 1500; onTriggered: root.refresh() }

    function run(command) {
        problem = ""
        busy = true
        job.command = command
        job.running = true
    }
    Process {
        id: job
        stderr: StdioCollector { id: jobErrors }
        onExited: code => {
            root.busy = false
            if (code === 126 || code === 127) root.problem = Lang.t("Cancelled: the password was not given.")
            else if (code !== 0) root.problem = jobErrors.text.trim().split("\n").pop() || Lang.t("That did not work.")
            root.refresh()
        }
    }

    // A rule that gives Elgato's devices to the person at the computer (the
    // same one StreamController asks for), applied to plugged-in decks at once.
    function allowAccess() {
        run(["pkexec", "sh", "-c", `
printf '%s\\n' '# Elgato Stream Deck: usable by the person at the computer (added by Voidline).' \
    'SUBSYSTEM=="usb", ATTRS{idVendor}=="0fd9", TAG+="uaccess"' \
    'KERNEL=="hidraw*", ATTRS{idVendor}=="0fd9", TAG+="uaccess"' > /etc/udev/rules.d/60-streamdeck.rules
udevadm control --reload-rules
udevadm trigger --subsystem-match=usb --attr-match=idVendor=0fd9
udevadm trigger --subsystem-match=hidraw
sleep 1`])
    }

    function openApp() { if (app.length > 0) Quickshell.execDetached(appCommand) }

    // Starting with the session, without its window ("-b"): the keys work
    // from the moment you log in.
    readonly property string autostartFile: "voidline-streamcontroller.desktop"
    readonly property bool autostart: Autostart.entries.some(e => e.file === autostartFile || /streamcontroller/i.test(e.exec))
    function setAutostart(on) {
        if (on) Autostart.add({ id: "voidline-streamcontroller", name: "StreamController", icon: flatpakId, command: appCommand.concat(["-b"]) })
        else for (const e of Autostart.entries) if (e.file === autostartFile || /streamcontroller/i.test(e.exec)) Autostart.remove(e.file)
    }

    // Voidline's own actions, as commands for a key ("Run command" in
    // StreamController's Os plugin).
    readonly property var actions: [
        { icon: "apps", label: Lang.t("Open the launcher"), args: "toggle launcher" },
        { icon: "screenshot_region", label: Lang.t("Screenshot of an area"), args: "screenshot region" },
        { icon: "screenshot_monitor", label: Lang.t("Screenshot of the screen"), args: "screenshot screen" },
        { icon: "radio_button_checked", label: Lang.t("Start or stop recording"), args: "record" },
        { icon: "colorize", label: Lang.t("Pick a colour"), args: "colour" },
        { icon: "volume_up", label: Lang.t("Louder"), args: "volume up" },
        { icon: "volume_down", label: Lang.t("Quieter"), args: "volume down" },
        { icon: "volume_off", label: Lang.t("Sound on or off"), args: "volume mute" },
        { icon: "mic_off", label: Lang.t("Microphone on or off"), args: "mic" },
        { icon: "play_pause", label: Lang.t("Play or pause"), args: "media toggle" },
        { icon: "skip_next", label: Lang.t("Next track"), args: "media next" },
        { icon: "do_not_disturb_on", label: Lang.t("Do not disturb for an hour"), args: "quiet 1" },
        { icon: "terminal", label: Lang.t("Open the terminal"), args: "terminal" },
        { icon: "lock", label: Lang.t("Lock the screen"), args: "lock" }
    ]
    function commandFor(a) { return "qs -p '" + Quickshell.shellDir.replace(/'/g, "'\\''") + "' ipc call shell " + a.args }
    function copy(a) {
        Quickshell.execDetached(["wl-copy", "--", commandFor(a)])
        copied = a.args
        copiedReset.restart()
    }
    property string copied: ""
    Timer { id: copiedReset; interval: 2000; onTriggered: root.copied = "" }
}
