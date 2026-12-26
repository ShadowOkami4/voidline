import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pam
import QtQuick
import QtQuick.Layouts
import qs.applets
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The lock screen. Uses the compositor's session-lock protocol, so nothing
// underneath is shown or takes input while locked, and the system's own
// password check (PAM, the "login" rules) to unlock. The password is handed
// to PAM and forgotten; the shell never stores or compares it.
//
// PREVIEW (Shell.lockPreview(), `qs -c voidline ipc call shell lockPreview`):
// the very same lock screen in an ordinary overlay window, for screenshots,
// demos and screen recordings. Nothing is locked, and NOTHING typed into it
// goes anywhere: no PAM, no comparison – after a short "Checking…" it plays
// the normal unlock animation and closes. Escape closes it too. The real lock
// above is untouched by this; both show the same face (LockFace.qml), as
// does the editor in Settings > Lock screen.
Scope {
    id: root

    property string pending: ""
    property string note: ""
    property bool wrong: false
    // Preview only: the pretend check (never PAM).
    property bool previewChecking: false
    readonly property bool busy: pam.active || previewChecking
    // The password was right: the screen takes a moment to wave goodbye.
    property bool leaving: false
    Timer {
        id: leave
        interval: Math.max(1, 280 * Motion.scale)
        onTriggered: {
            if (Shell.previewLock) Shell.previewLock = false
            else Shell.locked = false
            root.leaving = false
        }
    }
    Timer { id: previewCheck; interval: 700; onTriggered: { root.previewChecking = false; root.leaving = true; leave.restart() } }

    function submit(text) {
        if (busy || text.length === 0) return
        wrong = false
        note = ""
        if (Shell.previewLock && !Shell.locked) {
            // Preview: the text is thrown away right here.
            previewChecking = true
            previewCheck.restart()
            return
        }
        pending = text
        if (!pam.start()) { pending = ""; note = Lang.t("The password check could not be started.") ; wrong = true }
    }

    PamContext {
        id: pam
        config: "login"
        onPamMessage: {
            if (responseRequired) { respond(root.pending); root.pending = "" }
            else if (message.length > 0) root.note = message
        }
        onCompleted: result => {
            root.pending = ""
            if (result === PamResult.Success) { root.note = ""; root.leaving = true; leave.restart() }
            else {
                root.wrong = true
                root.note = result === PamResult.MaxTries ? Lang.t("Too many attempts. Wait a moment and try again.") : Lang.t("Wrong password")
            }
        }
        onError: error => { root.pending = ""; root.wrong = true; root.note = Lang.t("The password check failed (") + PamError.toString(error) + ")." }
    }

    // Caps lock is the classic reason for a "wrong" password.
    readonly property bool caps: LockKeys.caps

    // The real lock.
    WlSessionLock {
        id: lock
        locked: Shell.locked

        WlSessionLockSurface {
            id: surface
            color: "#000000"
            Loader { anchors.fill: parent; sourceComponent: face; property var screenRef: surface.screen }
        }
    }

    // The preview: same face, ordinary overlay window, nothing locked.
    LazyLoader {
        active: Shell.previewLock && !Shell.locked

        PanelWindow {
            id: previewWin
            screen: Shell.screen || Quickshell.screens[0]
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: "#000000"
            WlrLayershell.namespace: "voidline-lock-preview"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            Loader { anchors.fill: parent; sourceComponent: face; property var screenRef: previewWin.screen }
        }
    }

    // Everything you see on the lock screen (used by both the real lock and
    // the preview): panels/LockFace.qml.
    Component {
        id: face
        LockFace {
            ctl: root
            screenRef: parent ? parent.screenRef : null
        }
    }
}
