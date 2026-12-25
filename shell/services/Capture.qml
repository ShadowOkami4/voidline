pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.compositor

// Screenshots (grim; parts of the screen with Voidline's own picker, see
// panels/ScreenshotPicker.qml) and screen recording (wf-recorder).
// Pictures go to ~/Pictures/Screenshots and, with wl-clipboard installed, to
// the clipboard as well. Recordings go to ~/Videos/Recordings.
Singleton {
    id: root

    property bool canShoot: false
    property bool canRecord: false
    // gpu-screen-recorder installed: the pointer can be left out.
    property bool canHidePointer: false
    // A recording runs: the screen one (once the pick is done) or OBS's.
    readonly property bool recording: (recorder.running && recorder.file.length > 0) || obsRecording
    // The screen, area or window is being picked.
    readonly property bool picking: recorder.running && recorder.file.length === 0
    property real since: 0          // when the running recording started (ms)

    Process {
        running: true
        command: ["sh", "-c", "command -v grim >/dev/null && echo shoot; command -v gpu-screen-recorder >/dev/null && echo record gsr; command -v wf-recorder >/dev/null && echo record; command -v obs >/dev/null && echo obs"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.canShoot = text.includes("shoot"); root.canRecord = text.includes("record")
                root.canHidePointer = text.includes("gsr"); root.obsInstalled = text.includes("obs")
            }
        }
    }

    readonly property string shootScript: `
dir="$(xdg-user-dir PICTURES 2>/dev/null || echo "$HOME/Pictures")/Screenshots"
mkdir -p "$dir"
file="$dir/Screenshot $(date '+%Y-%m-%d %H-%M-%S')\${8:+ – $8}.png"
[ -e "$file" ] && file="$dir/Screenshot $(date '+%Y-%m-%d %H-%M-%S-%N')\${8:+ – $8}.png"
if [ "$1" = file ]; then
    # Cut out by the picker already.
    mv -- "$7" "$file" || exit 1
elif [ "$1" = region ]; then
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
        if (mode === "region") { freezeNow(); return }
        Shell.close()
        later.mode = "screen"
        later.restart()
    }

    // ---- part of the screen: Voidline's picker --------------------------------------------
    // The screens are frozen first, with whatever is open (a panel, a menu,
    // a notification), so it can be picked: hovering shows what lies under
    // the pointer (a panel, the bar, a window), a click takes exactly that,
    // dragging takes an area. See panels/ScreenshotPicker.qml.
    // { screens: [{ name, x, y, w, h, file }], regions: [{ kind, name, detail, x, y, w, h }] }
    // in the compositor's layout (logical pixels); null while not picking.
    property var shot: null
    readonly property string shotDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/voidline/shot"
    // Qt draws the shell at Voidline's interface scale: one unit is this many layout pixels.
    readonly property real uiScale: Number(Quickshell.env("QT_SCALE_FACTOR")) || 1
    // The panels' host (PanelHost) says where its open panels are.
    property var panelHost: null
    // `purpose`: "shot" (a screenshot) or "record" (what to record: the
    // same picker, then the recording starts there; recordPicked).
    function freezeNow(purpose) {
        if (freeze.running || shot) return
        freeze.purpose = purpose === "record" ? "record" : "shot"
        const outs = Compositor.outputs.length > 0 ? Compositor.outputs
            : Quickshell.screens.map(s => ({ name: s.name, x: s.x, y: s.y, w: s.width, h: s.height }))
        freeze.screens = JSON.stringify(outs.map(o => ({ name: o.name, x: o.x, y: o.y, w: o.w, h: o.h })))
        freeze.running = true
    }
    Process {
        id: freeze
        property string screens: "[]"
        property string purpose: "shot"
        command: ["python3", Quickshell.shellDir + "/shot-regions.py", root.shotDir, screens]
        stdout: StdioCollector {
            onStreamFinished: {
                let r = null
                try { r = JSON.parse(text) } catch (e) { r = null }
                if (!r || !r.screens || r.screens.length === 0) {
                    Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-screenshot_monitor", Lang.t("Could not take a screenshot. Check grim.")])
                    return
                }
                r.regions = (r.regions || []).filter(g => g.kind !== "host").concat(root.panelRegions(r))
                r.purpose = freeze.purpose
                root.shot = r
            }
        }
    }
    // The open panels (quick settings, launcher, menus ...), in layout pixels.
    function panelRegions(r) {
        if (!panelHost || typeof panelHost.shotRegions !== "function") return []
        const found = panelHost.shotRegions()
        if (found.length === 0) return []
        const host = (r.regions || []).find(g => g.kind === "host")
        const scr = r.screens.find(s => s.name === panelHost.screenName) ?? r.screens[0]
        // Without the compositor's word: the host fills the screen less the bar and frame.
        const hw = panelHost.width * uiScale, hh = panelHost.height * uiScale
        const ox = host ? host.x : scr.x + (scr.w - hw) / 2
        const oy = host ? host.y : scr.y + scr.h - hh - (scr.w - hw) / 2
        return found.map(f => ({ kind: "panel", name: f.name, detail: "voidline-panel", ns: "voidline-panel",
            x: Math.round(ox + f.x * uiScale), y: Math.round(oy + f.y * uiScale),
            w: Math.round(f.w * uiScale), h: Math.round(f.h * uiScale) }))
    }
    function cancelShot() { shot = null }
    readonly property bool pickingRecording: !!shot && shot.purpose === "record"
    // The picker cut the picture out to `file`; it goes where screenshots go.
    function deliver(file, label) {
        shot = null
        Quickshell.execDetached(["sh", "-c", root.shootScript, "sh", "file", Config.screenshotEdit ? "edit" : "", Lang.t("Delete"),
            Lang.t("Screenshot saved"), Lang.t("Screenshot deleted"), Lang.t("Could not delete the screenshot. Check the file and permissions."),
            file, String(label || "").replace(/[\/\x00-\x1f]/g, " ").slice(0, 60)])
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

    // What was recorded last; the shortcut and Quick settings record the
    // same way. `source`: "screen" (with more than one you click the one to
    // record), "area" (drag it out), "window" (click a window) or "obs"
    // (OBS records, through its WebSocket server). `mic` and `audio` add
    // the microphone and what you hear (mixed); `cursor` draws the pointer
    // (needs gpu-screen-recorder to be left out). See record.py.
    property string recSource: "screen"
    property bool recMic: false
    property bool recAudio: false
    property bool recCursor: false
    // Without a source (the shortcut, Quick settings): as the first
    // recording widget on the desktop is set, or the screen without sound.
    function toggleRecording(source, mic, audio, cursor) {
        if (source === undefined && !recording && !recorder.running) {
            const w = Widgets.desktop.find(e => e.kind === "record")
            const o = w ? Widgets.desktopOptions(w) : null
            source = recSource
            mic = !!o && o.mic !== false; audio = !!o && o.audio !== false; cursor = !!o && o.cursor === true
        }
        if (source !== undefined) {
            recSource = ["screen", "area", "window", "obs"].includes(source) ? source : "screen"
            recMic = mic === true; recAudio = audio === true; recCursor = cursor === true
        }
        if (obsRecording || (recSource === "obs" && !recorder.running)) {
            if (!obsReady) {
                Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-videocam", "OBS",
                    obsInstalled ? Lang.t("Turn on OBS's WebSocket server: Tools > WebSocket Server Settings.") : Lang.t("Recording with OBS needs the package obs-studio.")])
                obsRun(["status"])
                return
            }
            obsRun(["toggle"])
            return
        }
        if (recorder.running) { recorder.signal(2); return }       // SIGINT lets it finish the file
        if (pickingRecording) { cancelShot(); return }
        if (!canRecord) { Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-videocam", Lang.t("Screen recording needs the package wf-recorder or gpu-screen-recorder")]); return }
        Shell.close()
        // What to record is picked in Voidline's own picker (the screen with
        // more than one, a window, an area), once open panels are gone.
        if (recSource !== "screen" || Quickshell.screens.length > 1) { recordLater.restart(); return }
        recGeometry = ""; recOutput = ""
        recorder.running = true
    }
    Timer { id: recordLater; interval: 350; onTriggered: root.freezeNow("record") }
    // Where the picker says (in the compositor's layout): a whole screen by
    // its name, or an area { x, y, w, h }.
    property string recGeometry: ""
    property string recOutput: ""
    function recordPicked(output, g) {
        shot = null
        recOutput = output || ""
        recGeometry = output || !g ? "" : [g.x, g.y, g.w, g.h].map(v => Math.round(v)).join(",")
        if (!recOutput && !recGeometry) return
        recorder.running = true
    }
    Process {
        id: recorder
        command: ["python3", Quickshell.shellDir + "/record.py", root.recSource, "--screens", String(Quickshell.screens.length)]
            .concat(root.recOutput ? ["--output", root.recOutput] : []).concat(root.recGeometry ? ["--geometry", root.recGeometry] : [])
            .concat(root.recMic ? ["--mic"] : []).concat(root.recAudio ? ["--audio"] : []).concat(root.recCursor ? ["--cursor"] : [])
        property string file: ""
        stdout: SplitParser { onRead: line => {
            if (recorder.file) return
            if (line === "cancel" || line === "fail") { recorder.file = ""; return }
            root.since = Date.now()
            recorder.file = line
        } }
        onStarted: file = ""
        onExited: {
            if (file) Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-videocam", Lang.t("Recording saved"), file])
            file = ""
        }
    }

    // ---- OBS -----------------------------------------------------------------------------
    // Read through obs-ctl.py while a widget shows OBS (obsUsers) or it records.
    property bool obsInstalled: false
    property bool obsReady: false
    property bool obsRecording: false
    property int obsSeconds: 0
    property string obsScene: ""
    property var obsScenes: []
    property int obsUsers: 0
    // Start/stop and scene changes go out at once; the next look reads the result.
    function obsRun(args) {
        if (args[0] === "status") { obsCall.running = true; return }
        Quickshell.execDetached(["python3", Quickshell.shellDir + "/obs-ctl.py"].concat(args))
        obsAgain.restart()
    }
    Timer { id: obsAgain; interval: 400; onTriggered: if (!obsCall.running) obsCall.running = true }
    function setObsScene(name) { obsRun(["scene", name]) }
    Process {
        id: obsCall
        command: ["python3", Quickshell.shellDir + "/obs-ctl.py", "status"]
        stdout: StdioCollector { onStreamFinished: {
            try {
                const r = JSON.parse(text)
                root.obsReady = r.ok === true
                if (r.installed) root.obsInstalled = true
                root.obsRecording = r.recording === true
                if (root.obsRecording && root.obsSeconds === 0) root.since = Date.now() - (r.seconds || 0) * 1000
                root.obsSeconds = r.seconds || 0
                root.obsScene = r.scene || ""
                root.obsScenes = r.scenes || []
            } catch (e) { root.obsReady = false; root.obsRecording = false }
        } }
    }
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: root.obsInstalled && (root.obsUsers > 0 || root.obsRecording)
        onTriggered: if (!obsCall.running) root.obsRun(["status"])
    }
}
