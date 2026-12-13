pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Screenshots (grim + slurp) and screen recording (wf-recorder).
// Pictures go to ~/Pictures/Screenshots and, with wl-clipboard installed, to
// the clipboard as well. Recordings go to ~/Videos/Recordings.
Singleton {
    id: root

    property bool canShoot: false
    property bool canRecord: false
    readonly property bool recording: recorder.running
    property real since: 0          // when the running recording started (ms)

    Process {
        running: true
        command: ["sh", "-c", "command -v grim >/dev/null && echo shoot; command -v wf-recorder >/dev/null && echo record"]
        stdout: StdioCollector {
            onStreamFinished: { root.canShoot = text.includes("shoot"); root.canRecord = text.includes("record") }
        }
    }

    readonly property string shootScript: `
dir="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/Screenshots"
mkdir -p "$dir"
file="$dir/Screenshot $(date '+%Y-%m-%d %H-%M-%S-%N').png"
if [ "$1" = region ]; then
    area=$(slurp 2>/dev/null) || exit 0
    grim -g "$area" "$file" || exit 1
else
    grim "$file" || exit 1
fi
# Draw on it first (arrows, text, blur) when the editor is installed and wanted.
if [ "$2" = edit ] && command -v swappy >/dev/null; then
    swappy -f "$file" -o "$file"
fi
command -v wl-copy >/dev/null && wl-copy --type image/png < "$file"
identity=$(stat -c '%d:%i:%z' -- "$file") || exit 1
# The popup can expire while its action remains in Notification Center.
# notify-send --action waits until the action is invoked or dismissed.
answer=$(notify-send -a Voidline -i "$file" --action="delete=$3" "$4" "$file")
if [ "$answer" = delete ]; then
    if [ ! -L "$file" ] && [ "$(stat -c '%d:%i:%z' -- "$file" 2>/dev/null)" = "$identity" ] && rm -- "$file"; then
        notify-send -a Voidline "$5"
    else
        notify-send -a Voidline "$6"
    fi
fi
`

    // mode: "screen" | "region"
    function shoot(mode) {
        if (!canShoot) { Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-screenshot_monitor", Lang.t("Screenshots need the package grim")]); return }
        Shell.close()
        later.mode = mode === "region" ? "region" : "screen"
        later.restart()
    }
    // Give an open panel time to disappear from the picture.
    Timer {
        id: later
        property string mode: "screen"
        interval: 350
        onTriggered: Quickshell.execDetached(["sh", "-c", root.shootScript, "sh", mode, Config.screenshotEdit ? "edit" : "", Lang.t("Delete"), Lang.t("Screenshot saved"), Lang.t("Screenshot deleted"), Lang.t("Could not delete the screenshot. Check the file and permissions.")])
    }

    // Click any pixel: its colour is copied as #RRGGBB.
    function pickColour() {
        Shell.close()
        if (!picker.running) picker.running = true
    }
    Process {
        id: picker
        command: ["sh", "-c", `
sleep 0.35
command -v wl-copy >/dev/null || exit 1
hex=$(python3 "$1")
case $? in
    0) [ -n "$hex" ] || exit 0 ;;
    2|127)
        # A minimal installation can still pick one pixel.
        p=$(slurp -p 2>/dev/null) || exit 0
        hex=$(grim -g "$p" -s 1 -t ppm - | tail -c 3 | od -An -tx1 | tr -d ' \n' | tr a-f A-F)
        hex="#$hex"
        printf '%s' "$hex" | grep -Eq '^#[[:xdigit:]]{6}$' || exit 1
        printf '%s' "$hex" | wl-copy || exit 1 ;;
    *) exit 1 ;;
esac
notify-send -a Voidline -i voidline-colorize "$2" "$hex"`, "sh",
            Quickshell.shellDir + "/colour-picker.py", Lang.t("Colour copied")]
        onExited: code => {
            if (code !== 0) Quickshell.execDetached(["notify-send", "-a", "Voidline", Lang.t("Could not pick a colour. Check grim and wl-clipboard.")])
        }
    }

    function toggleRecording() {
        if (recorder.running) { recorder.signal(2); return }       // SIGINT lets it finish the file
        if (!canRecord) { Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-videocam", Lang.t("Screen recording needs the package wf-recorder")]); return }
        Shell.close()
        since = Date.now()
        recorder.running = true
    }
    Process {
        id: recorder
        command: ["sh", "-c", `dir="$(xdg-user-dir VIDEOS 2>/dev/null || echo "$HOME/Videos")/Recordings"; mkdir -p "$dir"; file="$dir/Recording $(date '+%Y-%m-%d %H-%M-%S').mp4"; echo "$file"; exec wf-recorder -f "$file"`]
        property string file: ""
        stdout: SplitParser { onRead: line => { if (!recorder.file) recorder.file = line } }
        onStarted: file = ""
        onExited: Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-videocam", Lang.t("Recording saved"), file])
    }
}
