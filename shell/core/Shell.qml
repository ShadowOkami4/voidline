pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Transient UI state: which panel is open and on which screen.
Singleton {
    id: root

    // "" | "launcher" | "quick" | "calendar" | "clipboard" | "switcher" | "emoji" | "tray" | "snap" | "keys" | "workspace" | "widget"
    property string panel: ""

    // A program that runs for as long as the shell does (a monitor, an
    // audio filter, the pairing agent), started so that there is only ever
    // one: it notes its process (id and start time) under `name`, and ends
    // one left over from an earlier start of this same shell. Such leftovers
    // happened: after a reload the old ones sometimes kept running, and an
    // audio filter then ran twice. Other shells (another config folder)
    // keep their own.
    readonly property string soloKey: Qt.md5(Quickshell.shellDir).slice(0, 10)
    function solo(name, argv) {
        return ["sh", "-c", `d="\${XDG_RUNTIME_DIR:-/tmp}/voidline-solo"; f="$d/$1-$2"; shift 2
mkdir -p "$d"
born() { sed 's/.*) //' "/proc/$1/stat" 2>/dev/null | cut -d' ' -f20; }
if [ -f "$f" ] && read -r old t < "$f" && [ -n "$old" ] && [ "$old" != "$$" ] && [ "$(born "$old")" = "$t" ]; then kill "$old" 2>/dev/null; fi
echo "$$ $(born $$)" > "$f"
# Ends with the shell, even when the shell is killed.
command -v setpriv >/dev/null && exec setpriv --pdeathsig TERM -- "$@"
exec "$@"`, "solo", soloKey, name].concat(argv)
    }
    property var screen: null
    // The output with the keyboard focus, set from the compositor (shell.qml).
    property string focusedOutput: ""
    readonly property var mainScreen: Quickshell.screens.find(s => s.name === Config.mainScreen) ?? Quickshell.screens[0] ?? null
    // Where something opened from the keyboard should appear: the screen you
    // are working on.
    function here() { return Quickshell.screens.find(s => s.name === focusedOutput) ?? mainScreen }
    // Keep navigation across a soft reload. Never persist authentication state.
    property PersistentProperties navigation: PersistentProperties {
        id: navigationState
        reloadableId: "voidline-settings"
        property bool opened: false
        property string page: "home"
    }
    property alias settingsOpen: navigationState.opened
    readonly property string version: "0.4.2"
    // Every release from 0.4.2 on has a name; the About page shows it.
    readonly property string codename: "Starlight"

    // Exclusive zone for windows that must cover the whole screen, bars and
    // all (wallpaper, lock, dialogs). The protocol wants exactly -1, but the
    // value is multiplied by the UI scale and cut off on its way out, so
    // ExclusionMode.Ignore turns into 0 at scales below 1. This survives it.
    readonly property int coverZone: -Math.ceil(1 / Math.max(0.5, parseFloat(Quickshell.env("QT_SCALE_FACTOR") || "1") || 1))

    // Session lock. Set through lock(); only a correct password clears it.
    property bool locked: false
    function lock() { panel = ""; locked = true }

    // Lock screen PREVIEW for screenshots, demos and recordings: the same lock
    // screen in a normal overlay window. Nothing is locked and nothing typed
    // into it is checked or kept (see panels/LockScreen.qml). Never set while
    // really locked.
    property bool previewLock: false
    // The screen the pointer was last on while locked ("" = not known yet).
    property string lockPointer: ""
    // The wallpaper picker's trial: { still, screens: ["*"] or names }.
    // Shown only while the picker is open, never saved; closing drops it.
    property var wallPreview: null
    function wallPreviewOn(name) {
        const p = panel === "walls" ? wallPreview : null
        return !!p && !!p.still && (p.screens.includes("*") || p.screens.includes(name))
    }
    function lockPreview() { if (!locked) { panel = ""; previewLock = true } }
    // The welcome screen once more (Settings, `ipc call shell welcome`).
    property bool welcomeAgain: false
    // Settings > Shell screens: which picture to show when it opens.
    property string screensPick: ""
    function showScreen(id) { screensPick = id; openSettings("screens") }
    function welcome() { if (!locked) { panel = ""; welcomeAgain = true } }

    // A shell that goes down while locked (a crash, an update, a restart)
    // takes its lock screen with it. A marker in the session's private
    // folder remembers the lock, and the next shell locks again at once.
    readonly property string lockMark: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/voidline-locked"
    property bool lockKnown: false
    onLockedChanged: if (lockKnown) Quickshell.execDetached(locked ? ["touch", lockMark] : ["rm", "-f", lockMark])
    property Process lockCheck: Process {
        running: true
        command: ["test", "-e", root.lockMark]
        onExited: code => { if (code === 0) root.lock(); root.lockKnown = true; if (root.locked) Quickshell.execDetached(["touch", root.lockMark]) }
    }

    property alias settingsPage: navigationState.page
    // What the page for installing apps should search for when it opens.
    property string installQuery: ""
    function findApp(text) { installQuery = String(text).trim(); openSettings("install") }
    function openSettings(page) {
        if (page !== undefined) settingsPage = page
        panel = ""
        settingsOpen = true
    }
    // Scroll the open settings page, 0 to 1 (top to bottom): for scripts and tests.
    signal settingsScrollAsked(real where)

    function toggle(name, onScreen) {
        if (panel === name) { panel = ""; return }
        screen = onScreen || here()
        panel = name
    }
    function close() { panel = "" }

    // File the "Open with" dialog is asking about; empty = closed.
    property string openWithPath: ""
    function openWith(path) { openWithPath = String(path).replace(/^file:\/\//, "") }

    // An app asked to share the screen: { answer (file the choice goes to),
    // windows: [{ id, app, title, address }] }. Null when nobody is asking.
    property var shareRequest: null
    function sharePick(answer, list) {
        // Only ever a file of our own in the session's private folder.
        if (!/^\/[\w\/.-]*\/voidline-share-\d+$/.test(answer) || answer.includes("..")) return
        if (shareRequest) shareAnswer("")
        const windows = []
        for (const part of String(list).split("[HA>]")) {
            // id, class, title, then the window's address (newer portals)
            const m = part.match(/^(\d+)\[HC>\]([\s\S]*?)\[HT>\]([\s\S]*?)\[HE>\](\d*)/)
            if (m) windows.push({ id: m[1], app: m[2], title: m[3], address: m[4] ? "0x" + Number(m[4]).toString(16) : "" })
        }
        panel = ""
        shareRequest = { answer: answer, windows: windows }
    }
    // text: "[SELECTION]/screen:eDP-1" and the like; "" = do not share.
    function shareAnswer(text) {
        if (!shareRequest) return
        const file = shareRequest.answer
        shareRequest = null
        // Choice and file name go in as data, never as part of the command.
        // "Do not share" leaves the file empty.
        Quickshell.execDetached(["sh", "-c", "[ -n \"$1\" ] && printf '%s\\n' \"$1\" > \"$2\" || : > \"$2\"", "sh", String(text).replace(/[\r\n]/g, ""), file])
    }

    // Tray icon whose menu is open.
    property var trayItem: null
    // Where the icon or widget that opened a panel sits: x on its screen
    // (-1: not known). Its panel opens there.
    property real openedAt: -1
    function openTray(item, onScreen, atX) {
        if (panel === "tray" && trayItem === item) { panel = ""; return }
        trayItem = item
        openedAt = atX ?? -1
        screen = onScreen || here()
        panel = "tray"
    }

    // Workspace whose menu is open (an entry of Compositor.workspaces).
    property var workspaceTarget: null
    function openWorkspace(ws, onScreen) {
        if (!ws) return
        if (panel === "workspace" && workspaceTarget && workspaceTarget.id === ws.id) { panel = ""; return }
        workspaceTarget = ws
        screen = onScreen || here()
        panel = "workspace"
    }

    // Bar widget whose full view is open ("system", "power", "phone").
    property string widgetKind: ""
    // The desktop widget Settings > Widgets opens with (its right-click menu).
    property string widgetEdit: ""
    // Opened with a right click: the panel also offers the widget settings.
    property bool widgetSettings: false
    // Asked from outside (IPC): the chip of that kind in the bar of the
    // focused screen opens its panel, right at itself, as a click would.
    signal widgetAsked(string kind, bool withSettings)
    function openWidget(kind, onScreen, withSettings, atX) {
        const extra = withSettings === true
        if (panel === "widget" && widgetKind === kind && widgetSettings === extra) { panel = ""; return }
        widgetKind = kind
        openedAt = atX ?? -1
        widgetSettings = extra
        screen = onScreen || here()
        panel = "widget"
    }

    // Window switcher: the first call opens it, further calls move on.
    signal switcherStep()
    function switcher() {
        if (panel === "switcher") switcherStep()
        else { screen = here(); panel = "switcher" }
    }
}
