pragma Singleton

import Quickshell
import QtQuick

// The only place the shell talks to a window manager. Everything else uses the
// neutral model below, so supporting another compositor means writing one more
// backend file with the same properties and functions.
//
//   workspaces: [{ id, name, index, active, occupied }]
//   windows:    [{ id, appId, title, focused, minimized, workspace,
//                  handle (for live previews, may be null) }]
//   outputs:    [{ name, description, mode, scale, modes: ["WxH@R"],
//                  x, y, w, h (place and size on the desktop), mirror }]  (after refreshOutputs)
Singleton {
    id: root

    readonly property string name: Quickshell.env("NIRI_SOCKET") ? "niri"
        : (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ? "hyprland" : "none")
    readonly property bool supported: name !== "none"

    readonly property var backend: loader.item
    readonly property var workspaces: backend ? backend.workspaces : []
    readonly property var windows: backend ? backend.windows : []
    // An app is capturing the screen (a call, a recorder). Hyprland only.
    readonly property bool sharing: backend && backend.sharing === true
    readonly property var focusedWindow: windows.find(w => w.focused) ?? null
    // Name of the output with the keyboard focus, e.g. "DP-2".
    readonly property string focusedOutput: backend && backend.focusedOutput ? backend.focusedOutput : ""
    readonly property var minimizedWindows: windows.filter(w => w.minimized)

    // Name of the hidden workspace that holds minimised windows.
    readonly property string stash: "minimized"

    function focusWorkspace(ws) { if (backend) backend.focusWorkspace(ws) }
    function focusWindow(id) { if (backend) backend.focusWindow(id) }
    function closeWindow(id) { if (backend) backend.closeWindow(id) }
    function minimize(id) { if (backend) backend.minimize(id) }
    function restore(id) { if (backend) backend.restore(id) }
    function quit() { if (backend) backend.quit() }
    // ws: an entry of `workspaces`. The view stays where it is.
    function moveToWorkspace(id, ws) { if (backend && ws) backend.moveToWorkspace(id, ws) }
    // Snap layouts and "fill the screen" (Hyprland; Niri arranges by itself).
    readonly property bool canSnap: !!backend && typeof backend.snap === "function"
    function snap(id, zone) { if (canSnap) backend.snap(id, zone) }
    function tile(id) { if (canSnap) backend.tile(id) }
    function toggleMaximize(id) { if (canSnap) backend.toggleMaximize(id) }
    // Turns all screens off or on (they also wake on input).
    function screenPower(on) { if (backend) backend.screenPower(on) }

    readonly property var outputs: backend ? backend.outputs : []
    function refreshOutputs() { if (backend) backend.refreshOutputs() }
    // Applies a mode, scale, rotation (0-3, quarter turns) and HDR (true,
    // false, or undefined to leave it) right away, without saving them.
    function applyOutput(name, mode, scale, transform, hdr) { if (backend) backend.applyOutput(name, mode, scale, transform, hdr) }

    function minimizeFocused() { if (focusedWindow) minimize(focusedWindow.id) }
    function restoreLast() {
        const m = minimizedWindows
        if (m.length > 0) restore(m[m.length - 1].id)
    }

    // Taskbar / dock behaviour: focused -> minimise, minimised -> restore,
    // otherwise focus.
    function activate(win) {
        if (win.minimized) restore(win.id)
        else if (win.focused) minimize(win.id)
        else focusWindow(win.id)
    }

    Loader {
        id: loader
        source: root.name === "hyprland" ? "HyprlandBackend.qml"
            : (root.name === "niri" ? "NiriBackend.qml" : "")
    }
}
