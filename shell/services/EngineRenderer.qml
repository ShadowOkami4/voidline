pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.compositor

// Draws Wallpaper Engine scenes with rl-wallpaper-engine (engine/ in this
// repository), on the background layer. The Voidline wallpaper window of
// those screens moves one layer up and turns see-through once the scene
// draws, so the desktop icons and widgets stay on top.
//
// One process per scene: every screen showing the same wallpaper (and so
// the same settings) is drawn by one renderer, which loads textures,
// shaders, videos and sound once; only the first screen's sound plays.
// The renderer is steered through its standard input, one command a line:
// pause, frame rate, placement, volume and clicks reach the running scene,
// the scene's own settings through a file it watches ($VOIDLINE_PROPS).
// Only a change of scene, screens, particles or sound on/off starts a new
// renderer, next to the old one; it takes over once it draws.
//
// What it cannot show (a web or video wallpaper, missing files, no
// OpenGL 3.3, ...) it says with an error code before drawing; the screen
// keeps the preview picture with the code on it ("RL-03"), see errorOf.
// There is no fallback to another renderer.
Singleton {
    id: root

    // The program: rl-wallpaper-engine on PATH (the package puts it in
    // /usr/bin, install.sh in ~/.local/bin, which is looked at too in case
    // the shell's PATH lacks it); config.json's engineProgram overrides.
    property string program: ""
    readonly property bool installed: program.length > 0
    readonly property Process finder: Process {
        command: ["sh", "-c", `for c in "$1" "$(command -v rl-wallpaper-engine)" "$HOME/.local/bin/rl-wallpaper-engine"; do
  [ -n "$c" ] && [ -x "$c" ] && [ -f "$c" ] && { echo "$c"; exit 0; }
done; exit 1`, "sh", Config.engineProgram]
        running: true
        stdout: SplitParser { onRead: line => root.program = line.trim() }
        onExited: code => { if (code !== 0) root.program = ""; root.looked = true }
    }
    property bool looked: false
    // Installed later, or another path chosen: look again.
    function recheck() { finder.running = false; finder.running = true }
    readonly property Connections pathSeen: Connections {
        target: Config
        function onEngineProgramChanged() { root.recheck() }
    }

    // A small copy of each screen's scene for glass widgets, and the glass
    // the renderer draws over it (in RAM, see EngineGlass).
    readonly property string framesDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/voidline/engine"
    function framePath(screen) { return framesDir + "/" + screen + ".ppm" }
    // The renderer writes those copies and draws card glass (always, with rl).
    readonly property bool framesOn: true
    function glassOn(screen) { return !pausedOn(screen) && shows(screen) }
    readonly property Process makeFrames: Process {
        command: ["mkdir", "-p", root.framesDir]
        running: true
    }

    // Wallpaper Engine's own assets folder (rl reads it as it is) and its
    // config.json, which carries the settings chosen on Windows (the
    // scene's own settings from Voidline win over them).
    readonly property string assets: Wallpapers.engineAssets
    readonly property string weConfig: Wallpapers.enginePath ? Wallpapers.enginePath + "/config.json" : ""
    property bool weConfigThere: false
    // Looked for before the first renderer starts, so it is not started
    // again a moment later with it.
    property string weChecked: ""
    onWeConfigChanged: lookForWeConfig()
    Component.onCompleted: lookForWeConfig()
    function lookForWeConfig() {
        if (!weConfig) return
        weCheck.running = false
        weCheck.path = weConfig
        weCheck.command = ["test", "-f", weConfig]
        weCheck.running = true
    }
    readonly property Process weCheck: Process {
        property string path: ""
        onExited: code => {
            if (path !== root.weConfig) return
            root.weConfigThere = code === 0
            root.weChecked = path
        }
    }

    // [{ dir, screens: [name] }]: one renderer per wallpaper.
    readonly property var groups: {
        const by = {}
        for (const s of Quickshell.screens) {
            const dir = Config.engineOf(Config.entryFor(s.name))
            if (!dir) continue
            ;(by[dir] = by[dir] || []).push(s.name)
        }
        return Object.keys(by).sort().map(d => ({ dir: d, screens: by[d].sort() }))
    }
    // Only the shell that draws the wallpapers runs renderers (the wallpaper
    // windows switch this on), never a settings window on its own or a test.
    property bool enabled: false
    // Everything that goes into the command is known first, so the shell's
    // start runs one renderer and not a second one a moment later.
    readonly property bool wanted: enabled && Config.loaded && installed && Wallpapers.engineScanned
        && swept && groups.length > 0 && (!weConfig || weChecked === weConfig)

    // ---- renderers left over from an earlier start of this shell ----
    // Each renderer notes itself (process id and start time) in a folder of
    // this shell's own. Seen: Quickshell crashed (the graphics card's memory
    // was full) and started again in the same process, so the renderers'
    // end-with-the-shell signal never came; the new start ran a second set
    // beside the old one (five renderers, 21 GB, for three screens). Before
    // the first renderer starts, those still alive are ended (TERM, then
    // KILL after 5 s); other shells (another config folder) keep theirs.
    readonly property string regDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/voidline-engines/" + Shell.soloKey
    readonly property string bornFn: "born() { sed 's/.*) //' \"/proc/$1/stat\" 2>/dev/null | cut -d' ' -f20; }"
    property bool swept: false
    Process {
        running: true
        command: ["sh", "-c", root.bornFn + `
d="$1"; mkdir -p "$d"; : > "$d/.ending"
for f in "$d"/*; do
  [ -f "$f" ] || continue
  read -r p t < "$f" || continue
  [ -n "$p" ] && [ "$(born "$p")" = "$t" ] && { kill -CONT "$p"; kill -TERM "$p"; echo "$p $t" >> "$d/.ending"; }
done 2>/dev/null
i=0
while [ -s "$d/.ending" ] && [ $i -lt 25 ]; do
  alive=0
  while read -r p t; do [ "$(born "$p")" = "$t" ] && alive=1; done < "$d/.ending"
  [ $alive = 0 ] && break
  sleep 0.2; i=$((i+1))
done
while read -r p t; do [ "$(born "$p")" = "$t" ] && kill -KILL "$p"; done < "$d/.ending" 2>/dev/null
n=$(wc -l < "$d/.ending")
rm -f "$d"/* "$d/.ending"
[ "$n" -gt 0 ] && echo "ended $n left over"
exit 0`, "sh", root.regDir]
        stdout: SplitParser { onRead: line => console.info("rl-wallpaper-engine:", line) }
        onExited: root.swept = true
    }
    // Ends a renderer whose Process is going away (its screen's wallpaper
    // changed, the shell reloads): TERM, and KILL if it still runs after 5 s.
    function bury(pid) {
        if (!(pid > 0)) return
        Quickshell.execDetached(["sh", "-c", bornFn + `
t=$(born "$1"); [ -n "$t" ] || exit 0
kill -CONT "$1"; kill -TERM "$1"; sleep 5
[ "$(born "$1")" = "$t" ] && kill -KILL "$1"; exit 0`, "sh", String(pid)])
    }

    // ---- not more than the computer has ----
    // A scene can take gigabytes (seen: 3.3 to 5.6 GB per screen for a room
    // of 4096 px pictures and five videos; the graphics driver moves what
    // does not fit on the card into RAM). With less than 2 GB left, the
    // renderer started last is ended and its screen shows the preview, so
    // the desktop stays usable; a new choice of wallpaper tries again.
    // The same for the graphics card's memory (NVIDIA, through nvidia-smi):
    // when it was full, Quickshell itself could not start drawing any more
    // and crashed. Below 400 MB free on the card the last renderer ends too.
    property int availMb: -1
    property int vramFreeMb: -1
    readonly property Process memRead: Process {
        command: ["sh", "-c", "echo ram $(sed -n 's/^MemAvailable: *\\([0-9]*\\).*/\\1/p' /proc/meminfo); "
            + "command -v nvidia-smi >/dev/null && echo vram $(nvidia-smi --query-gpu=memory.free --format=csv,noheader,nounits 2>/dev/null | head -1)"]
        stdout: SplitParser {
            onRead: line => {
                const f = line.trim().split(" "), n = Number(f[1])
                if (f[0] === "ram" && n > 0) root.availMb = n / 1024
                if (f[0] === "vram" && n >= 0 && f[1] !== "") root.vramFreeMb = n
            }
        }
        onExited: root.checkMemory()
    }
    readonly property Timer memWatch: Timer {
        interval: 4000; repeat: true
        running: root.runs.some(r => r.busy)
        onTriggered: root.memRead.running = true
    }
    function checkMemory() {
        const ramLow = availMb >= 0 && availMb < 2048
        const cardLow = vramFreeMb >= 0 && vramFreeMb < 400
        if (!ramLow && !cardLow) return
        const live = runs.filter(r => r.busy && !r.starved).sort((a, b) => b.startedAt - a.startedAt)
        if (!live.length) return
        live[0].starve()
        problem = ramLow ? Lang.t("Stopped on %1: the computer was almost out of memory.", live[0].modelData.screens.join(", "))
            : Lang.t("Stopped on %1: the graphics card's memory was almost full.", live[0].modelData.screens.join(", "))
        console.warn("rl-wallpaper-engine: stopped on", live[0].modelData.screens.join(", "), "RAM", Math.round(availMb), "MB, card", vramFreeMb, "MB free")
        // Check again soon: the next one may have to go too.
        availMb = -1; vramFreeMb = -1
    }
    // An engine wallpaper is on screen `name` and a renderer is drawing it.
    function shows(name) { return drawing.includes(name) }
    // An engine wallpaper is meant for `name` (the renderer may still be starting).
    function meant(name) { return installed && groups.some(g => g.screens.includes(name)) && !gaveUp.includes(name) }
    // How far a scene meant for `name` is, for the loading screen:
    // 2 the renderer starting, 3 drawing (0 and 1 were preparing steps).
    function stageOf(name) { return shows(name) ? 3 : 2 }
    // Screens whose scene cannot be shown: they keep its preview picture.
    property var gaveUp: []
    property var drawing: []
    // Why the last renderer stopped, for the settings page; "" while fine.
    property string problem: ""
    // Per screen, why its scene is not shown: { code, text }. The renderer's
    // own codes are 1-9 (it says them before drawing), the shell's from 20:
    readonly property int errLowMemory: 20     // stopped: RAM or the card's memory almost full
    readonly property int errCrashed: 21       // ended by a signal, or without a code
    readonly property int errGaveUp: 22        // failed three times
    property var errors: ({})
    function errorOf(name) { return errors[name] ?? null }
    function errorLabel(code) { return "RL-" + (code < 10 ? "0" : "") + code }
    function noteError(screens, code, text) {
        const e = Object.assign({}, errors)
        for (const s of screens) { if (code > 0) e[s] = { code: code, text: text }; else delete e[s] }
        errors = e
    }
    // Codes the renderer gives for things that will not change by trying again.
    function final(code) { return code >= 1 && code <= 7 }
    function describe(code) {
        return ({
            1: Lang.t("Not a scene: web, video and application wallpapers are not drawn by rl-wallpaper-engine."),
            2: Lang.t("The scene's files are missing."),
            3: Lang.t("The scene's package (scene.pkg) is broken."),
            4: Lang.t("Wallpaper Engine's assets folder was not found."),
            5: Lang.t("The graphics driver offers no OpenGL 3.3."),
            6: Lang.t("No Wayland compositor with layer shell."),
            7: Lang.t("The screen was not found."),
            9: Lang.t("rl-wallpaper-engine stopped."),
            20: Lang.t("Stopped: the computer or the graphics card was almost out of memory."),
            21: Lang.t("rl-wallpaper-engine crashed."),
            22: Lang.t("It failed three times.")
        })[code] ?? Lang.t("rl-wallpaper-engine stopped.")
    }

    // Same reasons to rest as the other live wallpapers. One renderer draws
    // all screens of its scene, so it rests when every one of them may.
    readonly property bool paused: !!GamingMode.active || (Config.livePauseOnBattery && !!Battery.onBattery)
    function pausedOn(screen) { return paused || (Config.livePauseWhenCovered && Compositor.covered(screen)) }

    function scaling(fit) { return ({ fill: "fill", fit: "fit", stretch: "stretch" })[fit] ?? "fill" }
    function propValue(v) { return typeof v === "boolean" ? (v ? "1" : "0") : String(v) }
    function propsFile(group) { return framesDir + "/" + group.screens[0] + ".props" }
    function propsText(key) {
        const props = Config.wpProps(key)
        return Object.keys(props).map(n => n + "\t" + propValue(props[n])).join("\n") + "\n"
    }
    // What only a new renderer can change: scene, screens, particles, sound
    // on or off, the program. Frame rate, placement, volume, pause and the
    // scene's settings reach the running one.
    function baseFor(group) {
        const cmd = [program, group.dir, "--layer", "background"]
        if (assets) cmd.push("--assets", assets)
        for (const s of group.screens) cmd.push("--screen", s)
        if (Config.wpGet(group.dir, "sound", false)) cmd.push("--volume", "100")
        else cmd.push("--silent")
        if (!Config.engineParticles) cmd.push("--no-particles")
        if (weConfigThere) cmd.push("--we-config", weConfig)
        return cmd
    }
    function commandFor(group, base) {
        const cmd = base.concat(["--fps", String(Config.liveFps)])
        for (const s of group.screens) cmd.push("--scaling", s + "=" + scaling(Config.fitFor(s).fit))
        const props = Config.wpProps(group.dir)
        for (const n of Object.keys(props)) cmd.push("--set", n + "=" + propValue(props[n]))
        const env = ["env", "VOIDLINE_FRAMES=" + framesDir, "VOIDLINE_PROPS=" + propsFile(group)]
        // Noted first (see regDir); the id stays the renderer's through the execs.
        // The kernel ends the renderer with the shell, even when the shell is
        // killed or reloaded and cannot stop it itself.
        const note = ["sh", "-c", bornFn + '\n d="$1"; shift; mkdir -p "$d"; echo "$$ $(born $$)" > "$d/$$"; exec "$@"', "sh", regDir]
        return note.concat(["setpriv", "--pdeathsig", "TERM", "--"], env, cmd)
    }

    // A click on the desktop of `screen` reaches the scene drawn there.
    function button(screen, which, down) {
        const r = runs.find(r => r.modelData.screens.includes(screen) && r.up)
        if (r) r.say("button " + which + (down ? " down" : " up"))
    }

    Instantiator {
        model: root.wanted ? root.groups : []
        delegate: QtObject {
            id: run
            required property var modelData
            readonly property string key: modelData.dir
            // What the running scene is told to change (see propsText).
            readonly property FileView liveProps: FileView {
                path: root.propsFile(run.modelData)
                atomicWrites: true
                printErrors: false
                readonly property string wanted: root.propsText(run.key)
                onWantedChanged: setText(wanted)
                Component.onCompleted: setText(wanted)
            }
            readonly property var base: root.baseFor(modelData)
            property int failures: 0
            // The renderer on screen, and the one taking over after a change.
            property Process shown: null
            property Process next: null
            readonly property bool up: !!shown && shown.running && shown.drawing
            onUpChanged: root.update()
            // A web page asks for its text (prompt()) only once: after the
            // text changed, and the props file with it, it is loaded again.
            readonly property string promptText: String(Config.wpProps(key).prompt ?? "")
            onPromptTextChanged: promptReload.restart()
            readonly property Timer promptReload: Timer { interval: 500; onTriggered: run.say("reload") }

            readonly property Component maker: Component {
                Process {
                    id: proc
                    stdinEnabled: true
                    property bool drawing: false
                    property var base: []
                    property bool retired: false
                    property string tail: ""
                    property int code: 0
                    property string reason: ""
                    stderr: SplitParser {
                        onRead: line => {
                            if (line === "voidline: drawing") {
                                if (proc.running && !proc.drawing) run.ready(proc)
                                return
                            }
                            const m = /^voidline: error (\d+) ?(.*)$/.exec(line)
                            if (m) { proc.code = Number(m[1]); proc.reason = m[2]; return }
                            proc.tail = (proc.tail + "\n" + line).split("\n").slice(-6).join("\n")
                        }
                    }
                    // It says when every screen has drawn (above); this only
                    // catches a renderer that is drawing but never said so.
                    readonly property Timer settle: Timer {
                        interval: 6000
                        onTriggered: if (proc.running) run.ready(proc)
                    }
                    // One that does not end on quit or TERM (stuck in the driver) is killed.
                    readonly property Timer soft: Timer { interval: 1500; onTriggered: if (proc.running) proc.signal(15) }
                    readonly property Timer hard: Timer { interval: 5000; onTriggered: if (proc.running) proc.signal(9) }
                    onRunningChanged: if (running) settle.restart()
                    onExited: (exitCode, exitStatus) => run.ended(proc, exitCode, exitStatus)
                }
            }
            function say(line) { if (shown && shown.running) shown.write(line + "\n") }
            property bool starved: false
            property real startedAt: 0
            readonly property bool busy: !!shown || !!next
            function starve() {
                starved = true
                for (const p of [shown, next]) if (p) retire(p)
                shown = null; next = null
                root.gaveUp = root.gaveUp.concat(run.modelData.screens)
                root.noteError(run.modelData.screens, root.errLowMemory, root.describe(root.errLowMemory))
                root.update()
            }
            function launch() {
                if (next || starved || !root.installed) return
                startedAt = Date.now()
                // Already drawing exactly this.
                if (shown && shown.running && JSON.stringify(shown.base) === JSON.stringify(base)) return
                // A heavy scene: the old renderer goes first, so the two never
                // hold memory together (a short gap, the wallpaper shows).
                if (shown && lastMb > 2500) {
                    const old = shown
                    shown = null
                    retire(old)
                }
                next = maker.createObject(run, { command: root.commandFor(modelData, base), base: base })
                next.running = true
            }
            function ready(p) {
                p.drawing = true
                if (p !== next) return
                const old = shown
                shown = p
                next = null
                failures = 0
                root.problem = ""
                root.noteError(run.modelData.screens, 0, "")
                // Started with these; changes since then are sent now.
                sentFps = Config.liveFps
                sentScaling = scalingNow
                applyPause()
                applyVolume()
                if (old) retire(old)
                // Settings that need a new renderer changed while it was starting.
                if (JSON.stringify(p.base) !== JSON.stringify(base)) changed.restart()
            }
            function retire(p) {
                p.retired = true
                if (p.running) { p.write("quit\n"); p.soft.start(); p.hard.start() } else p.destroy()
            }
            function ended(p, exitCode, exitStatus) {
                if (p.retired) { p.destroy(); return }
                // Exit status 10 + N goes with "voidline: error N"; a signal or
                // no code at all is a crash (21).
                const code = p.code > 0 ? p.code
                    : (exitStatus === 0 && exitCode >= 11 && exitCode <= 19) ? exitCode - 10
                    : root.errCrashed
                const text = p.reason || root.describe(code)
                console.warn("rl-wallpaper-engine stopped on", run.modelData.screens.join(", ") + ":", root.errorLabel(code), text,
                    p.tail.trim().split("\n").slice(-2).join(" "))
                if (p === next) next = null
                if (p === shown) shown = null
                p.destroy()
                failures += 1
                root.problem = root.errorLabel(code) + " · " + text
                root.update()
                if (root.final(code)) {
                    root.noteError(run.modelData.screens, code, text)
                    if (!shown) root.gaveUp = root.gaveUp.concat(run.modelData.screens)
                } else if (failures < 3) retry.restart()
                else if (!shown) {
                    root.noteError(run.modelData.screens, root.errGaveUp, root.describe(root.errGaveUp) + " " + text)
                    root.gaveUp = root.gaveUp.concat(run.modelData.screens)
                }
            }
            readonly property Timer retry: Timer { interval: 600; onTriggered: run.launch() }
            // Collected for a moment, so a quick series of changes starts one renderer.
            onBaseChanged: changed.restart()
            readonly property Timer changed: Timer { interval: 700; onTriggered: run.launch() }

            // ---- live changes, over standard input ----
            readonly property bool paused: run.modelData.screens.every(s => root.pausedOn(s))
            onPausedChanged: applyPause()
            function applyPause() { say("pause " + (paused ? "on" : "off")) }
            readonly property real volume: Config.wpGet(key, "volume", 50)
            onVolumeChanged: applyVolume()
            function applyVolume() { say("volume " + Math.round(Math.max(0, Math.min(100, volume)))) }
            property int sentFps: 0
            readonly property int fps: Config.liveFps
            onFpsChanged: if (up && fps !== sentFps) { sentFps = fps; say("fps " + fps) }
            property string sentScaling: ""
            readonly property string scalingNow: run.modelData.screens.map(s => s + "=" + root.scaling(Config.fitFor(s).fit)).join(" ")
            onScalingNowChanged: {
                if (!up || scalingNow === sentScaling) return
                const was = sentScaling.split(" ")
                for (const item of scalingNow.split(" ")) if (!was.includes(item)) say("scaling " + item)
                sentScaling = scalingNow
            }

            // The most the scene was seen to take; a big one (a room with a
            // dozen videos) is not run twice side by side. Far above what it
            // took once settled, a fresh renderer takes over without a gap.
            property real settledMb: 0
            property real lastMb: 0
            readonly property Process measure: Process {
                command: ["cat", "/proc/" + (run.shown ? run.shown.processId : 0) + "/statm"]
                stdout: SplitParser {
                    onRead: line => {
                        const mb = Number(line.split(" ")[1]) * 4096 / 1048576
                        if (!(mb > 0)) return
                        run.lastMb = Math.max(run.lastMb, mb)
                        if (run.settledMb <= 0) { run.settledMb = mb; return }
                        if (mb > run.settledMb + 700 && !run.next) {
                            console.info("rl-wallpaper-engine grew to", Math.round(mb), "MB, starting a fresh one")
                            run.settledMb = 0
                            const old = run.shown
                            run.shown = null
                            if (old) run.retire(old)
                            run.launch()
                        }
                    }
                }
            }
            readonly property Timer watch: Timer {
                interval: 60000
                repeat: true
                running: run.up && !run.paused
                onTriggered: run.measure.running = true
            }
            onShownChanged: settledMb = 0

            Component.onCompleted: launch()
            Component.onDestruction: {
                root.gaveUp = root.gaveUp.filter(n => !run.modelData.screens.includes(n))
                root.noteError(run.modelData.screens, 0, "")
                for (const p of [shown, next]) if (p && p.running) root.bury(p.processId)
            }
        }
        onObjectAdded: (i, o) => root.runs = root.runs.concat([o])
        onObjectRemoved: (i, o) => { root.runs = root.runs.filter(r => r !== o); root.update() }
    }
    property var runs: []
    function update() {
        drawing = runs.filter(r => r.up).reduce((all, r) => all.concat(r.modelData.screens), [])
    }
}
