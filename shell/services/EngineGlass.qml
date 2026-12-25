pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Glass over a Wallpaper Engine scene. The scene is drawn by
// rl-wallpaper-engine beneath the shell, which cannot see it; so the
// renderer draws the glass of desktop widgets itself, straight from the
// scene, every frame. Here the cards say where their glass is; it goes to
// <framesDir>/<screen>.glass, which the renderer looks at each frame
// (format: engine/src/glass.rs).
Singleton {
    id: root

    // { screen: { cardId: { line: "card ...", depth } } }: drawn shallow
    // first, so a control's glass lies over its widget's.
    property var cards: ({})
    // { screen: [width, height] } of the shell's window there.
    property var sizes: ({})
    // { screen: { who: mode } }: also a copy of the screen. Mode 1: small and
    // slow, for glass the renderer cannot draw (the clock's glass digits);
    // mode 2: large and quick, the lock screen playing the scene itself.
    // The largest wins.
    property var copies: ({})
    function copyMode(screen) { return Math.max(0, ...Object.values(copies[screen] || {})) }
    property var dirty: ({})
    property int nextId: 1
    // A change of the lock's rate or sharpness reaches the renderer at once.
    Connections {
        target: Config
        function onLockFpsChanged() { for (const s of Object.keys(root.copies)) root.touch(s) }
        function onLockSharpChanged() { for (const s of Object.keys(root.copies)) root.touch(s) }
    }

    function newId() { return nextId++ }

    function put(screen, id, line, depth) {
        if (!screen) return
        const c = cards[screen] || {}
        if (c[id] && c[id].line === line && c[id].depth === (depth || 0)) return
        c[id] = { line: line, depth: depth || 0 }
        cards[screen] = c
        touch(screen)
    }
    function drop(screen, id) {
        const c = cards[screen]
        if (!c || !(id in c)) return
        delete c[id]
        touch(screen)
    }
    function setSize(screen, w, h) {
        const s = sizes[screen]
        if (!screen || (s && s[0] === w && s[1] === h)) return
        sizes[screen] = [w, h]
        touch(screen)
    }
    function setCopy(screen, on, who) {
        if (!screen) return
        const mode = on === true ? 1 : (on === false ? 0 : Number(on))
        const by = copies[screen] || {}
        if ((by[who || "desktop"] || 0) === mode) return
        by[who || "desktop"] = mode
        copies[screen] = by
        touch(screen)
    }
    function touch(screen) {
        dirty[screen] = true
        Qt.callLater(flush)
    }
    function textOf(screen) {
        const s = sizes[screen] || [0, 0]
        const c = cards[screen] || {}
        return "size " + s[0] + " " + s[1] + "\ncopy " + copyMode(screen) + (copyMode(screen) === 2 ? " " + Config.lockFps + " " + Config.lockSharp : "") + "\n"
            + Object.keys(c).map(k => c[k]).sort((a, b) => a.depth - b.depth).map(e => e.line).join("\n") + "\n"
    }
    function flush() {
        const names = Object.keys(dirty)
        dirty = {}
        for (let i = 0; i < files.count; ++i) {
            const f = files.objectAt(i)
            if (f && names.includes(f.screenName)) f.setText(textOf(f.screenName))
        }
    }

    Instantiator {
        id: files
        model: Quickshell.screens
        delegate: FileView {
            required property var modelData
            readonly property string screenName: modelData.name
            path: EngineRenderer.framesDir + "/" + screenName + ".glass"
            atomicWrites: true
            printErrors: false
            Component.onCompleted: root.touch(screenName)
        }
    }
}
