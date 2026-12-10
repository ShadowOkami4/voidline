pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// The keyring: where browsers, mail, VS Code and Wi-Fi keep their passwords
// (the "Secret Service"). gnome-keyring is unlocked by the login screen with
// the password you sign in with, so apps never ask for it.
//
// Chromium, Chrome, Brave and Electron apps such as VS Code only use it on
// desktops they know (GNOME, KDE, ...). Elsewhere they fall back to keeping
// passwords in plain files, so Voidline can tell them through their flags
// files (~/.config/<name>-flags.conf, read by the Arch launchers).
Singleton {
    id: root

    property bool read: false
    property bool installed: false        // gnome-keyring
    property bool running: false          // something answers as the Secret Service
    property bool locked: true
    property bool hasFile: false          // a "login" keyring exists
    property bool signIn: false           // the login screen unlocks it (PAM)
    property bool manager: false          // seahorse, to see and edit passwords
    // Apps found that need the flag: [{ id, name, on }]
    property var apps: []
    readonly property bool appsOn: apps.length > 0 && apps.every(a => a.on)

    readonly property string flag: "--password-store=gnome-libsecret"
    // Flags file, binary, name.
    readonly property var known: [
        ["chromium", "chromium", "Chromium"],
        ["chrome", "google-chrome-stable", "Google Chrome"],
        ["brave", "brave", "Brave"],
        ["code", "code", "VS Code"],
        ["electron", "electron", "Electron apps"]
    ]

    function refresh() { if (!look.running) look.running = true }
    Component.onCompleted: refresh()

    Process {
        id: look
        command: ["sh", "-c", `
command -v gnome-keyring-daemon >/dev/null && echo installed
command -v seahorse >/dev/null && echo manager
[ -f "\${XDG_DATA_HOME:-$HOME/.local/share}/keyrings/login.keyring" ] && echo file
grep -qsE '^[^#]*pam_gnome_keyring\\.so' /etc/pam.d/sddm /etc/pam.d/greetd /etc/pam.d/lightdm /etc/pam.d/gdm-password /etc/pam.d/login && echo signin
if busctl --user status org.freedesktop.secrets >/dev/null 2>&1; then
    echo running
    busctl --user get-property org.freedesktop.secrets /org/freedesktop/secrets/aliases/default org.freedesktop.Secret.Collection Locked 2>/dev/null | grep -q false && echo open
fi
c="\${XDG_CONFIG_HOME:-$HOME/.config}"
while [ $# -ge 3 ]; do
    if command -v "$2" >/dev/null || { [ "$1" = electron ] && ls /usr/bin/electron[0-9]* >/dev/null 2>&1; }; then
        if grep -qsx -- "${"$"}{FLAG}" "$c/$1-flags.conf"; then echo "app=$1=1"; else echo "app=$1=0"; fi
    fi
    shift 3
done
exit 0`, "sh"].concat(root.known.reduce((all, k) => all.concat(k), []))
        environment: ({ FLAG: root.flag })
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n").map(l => l.trim())
                root.installed = lines.includes("installed")
                root.manager = lines.includes("manager")
                root.hasFile = lines.includes("file")
                root.signIn = lines.includes("signin")
                root.running = lines.includes("running")
                root.locked = !lines.includes("open")
                const list = []
                for (const l of lines) {
                    const m = l.match(/^app=([a-z]+)=([01])$/)
                    if (!m) continue
                    const k = root.known.find(x => x[0] === m[1])
                    if (k) list.push({ id: k[0], name: k[2], on: m[2] === "1" })
                }
                root.apps = list
                root.read = true
            }
        }
    }

    // Adds or removes the one line in each found app's flags file; other
    // lines in those files stay as they are.
    function setApps(on) {
        Quickshell.execDetached(["sh", "-c", `
c="\${XDG_CONFIG_HOME:-$HOME/.config}"; mode=$1; flag=$2; shift 2
for n in "$@"; do
    f="$c/$n-flags.conf"
    if [ "$mode" = on ]; then
        grep -qsx -- "$flag" "$f" || { mkdir -p "$c"; printf '%s\\n' "$flag" >> "$f"; }
    elif [ -f "$f" ]; then
        grep -vx -- "$flag" "$f" > "$f.tmp"; mv "$f.tmp" "$f"
        [ -s "$f" ] || rm -f "$f"
    fi
done`, "sh", on ? "on" : "off", flag].concat(apps.map(a => a.id)))
        apps = apps.map(a => ({ id: a.id, name: a.name, on: on }))
    }

    function openManager() {
        Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv, "seahorse"])
    }

    // After installing, look again.
    Connections {
        target: Packages
        function onBusyChanged() { if (Packages.busy === "") root.refresh() }
    }
}
