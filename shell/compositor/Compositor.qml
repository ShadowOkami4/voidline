pragma Singleton

import Quickshell
import QtQuick
import qs.core
import "Tasks.js" as Tasks

// The only place the shell talks to a window manager. Everything else uses the
// neutral model below, so supporting another compositor means writing one more
// backend file with the same properties and functions.
//
//   workspaces: [{ id, name, index, active, occupied }]
//   windows:    [{ id, appId, title, focused, minimized, workspace,
//                  fullscreen, floating, handle (for live previews, may be null) }]
//   covered(output): a window that is not floating is on that screen's
//                  workspace in view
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
    // Unmapped XWayland helpers are not tasks. Missing metadata is normal
    // on Niri and while a new client is being populated.
    readonly property var taskWindows: Tasks.usable(windows, name === "hyprland" && backend ? backend.mapping : undefined)
    function task(id) { return taskWindows.find(w => w.id === id) ?? null }
    // An app is capturing the screen (a call, a recorder). Hyprland only.
    readonly property bool sharing: backend && backend.sharing === true
    readonly property var focusedWindow: windows.find(w => w.focused) ?? null
    function covered(output) { return !!backend && typeof backend.covered === "function" && backend.covered(output) }
    // Name of the output with the keyboard focus, e.g. "DP-2".
    readonly property string focusedOutput: backend && backend.focusedOutput ? backend.focusedOutput : ""
    readonly property var minimizedWindows: windows.filter(w => w.minimized)

    // Name of the hidden workspace that holds minimised windows.
    readonly property string stash: "minimized"

    function focusWorkspace(ws) { if (backend) backend.focusWorkspace(ws) }
    function focusWindow(id) { if (backend) backend.focusWindow(id) }
    function closeWindow(id) { if (backend) backend.closeWindow(id) }
    function minimize(id) { if (Config.experimentalMinimize && backend) backend.minimize(id) }
    function restore(id) { if (backend) backend.restore(id) }
    function quit() { if (backend) backend.quit() }
    // ws: an entry of `workspaces`. The view stays where it is.
    function moveToWorkspace(id, ws) { if (backend && ws) backend.moveToWorkspace(id, ws) }
    // Snap layouts and "fill the screen" (Hyprland; Niri arranges by itself).
    readonly property bool canSnap: !!backend && typeof backend.snap === "function"
    function snap(id, zone) { if (canSnap) backend.snap(id, zone) }
    function tile(id) { if (canSnap) backend.tile(id) }
    function toggleMaximize(id) { if (canSnap) backend.toggleMaximize(id) }
    // Onto another screen (its workspace in view), the view stays.
    readonly property bool canMoveToScreen: !!backend && typeof backend.moveToScreen === "function"
    function moveToScreen(id, output) { if (canMoveToScreen && output) backend.moveToScreen(id, output) }
    function ensureFullscreen() {
        const win = focusedWindow
        if (!win || win.minimized || win.fullscreen) return
        if (backend && typeof backend.ensureFullscreen === "function") backend.ensureFullscreen(win.id)
    }
    // Turns all screens off or on (they also wake on input).
    function screenPower(on) { if (backend) backend.screenPower(on) }

    readonly property var outputs: backend ? backend.outputs : []
    function refreshOutputs() { if (backend) backend.refreshOutputs() }
    // Applies a mode, scale, rotation (0-3, quarter turns) and HDR (true,
    // false, or undefined to leave it) right away, without saving them.
    function applyOutput(name, mode, scale, transform, hdr) { if (backend) backend.applyOutput(name, mode, scale, transform, hdr) }

    // Visit an empty workspace on this output. No window is moved or
    // minimised. A deliberate workspace change abandons the return trip.
    property var desktopTrip: null
    // After arrival, changing output/workspace ends the trip. Ignore the
    // initial snapshots while the compositor is still switching.
    property bool desktopArrived: false
    function trackDesktop() {
        const trip = desktopTrip
        if (!trip) return
        const here = workspaces.find(w => w.active)
        if (!here) return
        if (trip.output === focusedOutput && trip.empty === here.id) desktopArrived = true
        else if (desktopArrived) desktopTrip = null
    }
    onWorkspacesChanged: Qt.callLater(trackDesktop)
    onFocusedOutputChanged: Qt.callLater(trackDesktop)
    function showDesktop() {
        const here = workspaces.find(w => w.active)
        if (!here) return
        const trip = desktopTrip
        desktopTrip = null
        if (trip && trip.output === focusedOutput && trip.empty === here.id) {
            const origin = workspaces.find(w => w.id === trip.origin)
            const remaining = windows.filter(w => w.workspace === trip.origin && trip.ids.includes(w.id))
            if (origin && remaining.some(w => w.id === trip.focus)) focusWindow(trip.focus)
            else if (origin && remaining.length) focusWorkspace(origin)
            return
        }
        if (!here.occupied) return
        const empty = name === "hyprland" ? backend.unusedWorkspace()
            : workspaces.slice().reverse().find(w => !w.occupied && !w.active)
        if (!empty) return
        desktopArrived = false
        desktopTrip = {focus: focusedWindow?.id, output: focusedOutput, origin: here.id, empty: empty.id,
            ids: windows.filter(w => w.workspace === here.id).map(w => w.id)}
        focusWorkspace(empty)
    }

    // A second press restores the parked ID even if the compositor refocused.
    // This is a global two-press operation, even across a focus/output change.
    property var toggleId: null
    property bool restorePending: false
    function toggleMinimize() {
        const parked = taskWindows.find(w => w.id === toggleId)
        if (parked && (parked.minimized || toggleTimeout.running)) {
            if (parked.minimized) {
                toggleId = null
                restorePending = false
                toggleTimeout.stop()
                restore(parked.id)
            } else restorePending = true
            return
        }
        if (!Config.experimentalMinimize) return
        const target = taskWindows.find(w => w.focused && !w.minimized)
        if (target) { restorePending = false; toggleId = target.id; minimize(target.id); toggleTimeout.restart() }
    }
    property Timer toggleTimeout: Timer {
        interval: 1800
        onTriggered: if (!root.taskWindows.some(w => w.id === root.toggleId && w.minimized)) root.toggleId = null
    }
    onTaskWindowsChanged: {
        if (toggleId === null) return
        const parked = taskWindows.find(w => w.id === toggleId)
        if (parked?.minimized) {
            toggleTimeout.stop()
            if (restorePending) {
                restorePending = false
                toggleId = null
                restore(parked.id)
            }
        } else if (!toggleTimeout.running) toggleId = null
    }
    function minimizeFocused() { if (focusedWindow) minimize(focusedWindow.id) }
    function restoreLast() {
        const m = minimizedWindows
        if (m.length > 0) restore(m[m.length - 1].id)
    }

    // Taskbar / dock behaviour: focused -> minimise, minimised -> restore,
    // otherwise focus.
    function activate(win) {
        win = task(win?.id)
        if (!win) return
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
