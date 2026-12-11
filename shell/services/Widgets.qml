pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Widgets on the desktop and in the bar. Kept in a hidden file next to the
// config, ~/.config/voidline/.widgets.json, which can be edited by hand:
//
//   {
//     "desktop": [ { "id": "system-1", "kind": "system", "screen": "", "x": 40, "y": 90 } ],
//     "bar": [ "power", "phone" ]
//   }
//
// Desktop widgets sit at x, y (logical pixels from the top left corner of
// their screen, "" = the main screen; a negative x or y counts from the
// right or bottom edge instead). The bar shows its widgets in the
// order of the list, next to the tray, in every style.
Singleton {
    id: root

    readonly property string path: Config.dir + "/.widgets.json"
    property bool loaded: false

    // What there is to add; w and h are about the size of the card on the
    // desktop (for the little map in Settings).
    readonly property var kinds: [
        { kind: "system", icon: "monitoring", lobes: 8, label: Lang.t("System load"), hint: Lang.t("Processor, memory and heat"), w: 356, h: 160 },
        { kind: "power", icon: "bolt", lobes: 5, label: Lang.t("Power mode"), hint: Lang.t("Power saver, balanced or performance"), w: 336, h: 118 },
        { kind: "phone", icon: "smartphone", lobes: 4, label: Lang.t("Phone"), hint: Lang.t("Battery, ring it, send the clipboard"), w: 336, h: 76 }
    ]
    function info(kind) { return kinds.find(k => k.kind === kind) ?? null }

    // Only known kinds, so a typo in the file does not draw an empty card.
    readonly property var desktop: (store.desktop || []).filter(w => w && info(w.kind) && typeof w.id === "string")
    readonly property var bar: (store.bar || []).filter((k, i, all) => info(k) && all.indexOf(k) === i)

    // ---- desktop -------------------------------------------------------------------------
    function addDesktop(kind, screenName) {
        if (!info(kind)) return
        let n = 1
        while (desktop.some(w => w.id === kind + "-" + n)) n += 1
        // New ones start at the right edge, away from the desktop icons, and
        // step down a little, so two added in a row do not hide each other.
        const step = desktop.length % 6
        store.desktop = desktop.concat([{ id: kind + "-" + n, kind: kind, screen: screenName || "", x: -48 - step * 28, y: 96 + step * 28 }])
    }
    function removeDesktop(id) { store.desktop = desktop.filter(w => w.id !== id) }
    function moveDesktop(id, x, y) {
        store.desktop = desktop.map(w => w.id === id ? Object.assign({}, w, { x: Math.round(x), y: Math.round(y) }) : w)
    }
    function setScreen(id, name) {
        store.desktop = desktop.map(w => w.id === id ? Object.assign({}, w, { screen: name }) : w)
    }

    // ---- bar -----------------------------------------------------------------------------
    function addBar(kind) { if (info(kind) && !bar.includes(kind)) store.bar = bar.concat([kind]) }
    function removeBar(kind) { store.bar = bar.filter(k => k !== kind) }
    // One place to the left (-1) or right (+1).
    function shiftBar(kind, by) {
        const list = bar.slice()
        const i = list.indexOf(kind), j = i + by
        if (i < 0 || j < 0 || j >= list.length) return
        list[i] = list[j]
        list[j] = kind
        store.bar = list
    }

    // For scripts and keybinds:
    //   qs -c voidline ipc call widgets open power     the bar widget's panel
    //   qs -c voidline ipc call widgets add system     on the desktop
    //   qs -c voidline ipc call widgets list
    IpcHandler {
        target: "widgets"
        function open(kind: string): void { if (root.info(kind)) Shell.openWidget(kind, null) }
        function add(kind: string): void { root.addDesktop(kind, "") }
        function addBar(kind: string): void { root.addBar(kind) }
        function list(): string {
            return root.desktop.map(w => w.id + " " + (w.screen || "main") + " " + w.x + "," + w.y).concat(["bar: " + root.bar.join(" ")]).join("\n")
        }
    }

    FileView {
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.loaded = true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) { writeAdapter(); root.loaded = true } }

        JsonAdapter {
            id: store
            property var desktop: []
            property list<string> bar: []
        }
    }
}
