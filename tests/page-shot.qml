//@ pragma UseQApplication
// Settings pages as PNG files, for design review. Loaded by tests/page-shot.sh
// in place of shell.qml, so only the Settings window runs. Sample data can be
// put on the loaded page with `set` (JSON); that is how a laptop battery or
// several monitors are shown on a desktop without them.
import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.settings

ShellRoot {
    SettingsWindow { id: win }
    IpcHandler {
        target: "shot"
        function page(id: string): void { win.page = id }
        function size(w: int, h: int): void { win.width = w; win.height = h }
        function set(prop: string, json: string): string {
            if (!win.pageItem) return "no page"
            const value = JSON.parse(Qt.atob(json))
            // A plain assignment turns arrays into objects on the way in.
            win.pageItem[prop] = Qt.binding(() => value)
            return "ok"
        }
        function call(fn: string, json: string): string {
            if (!win.pageItem || typeof win.pageItem[fn] !== "function") return "no function"
            win.pageItem[fn](...JSON.parse(Qt.atob(json)))
            return "ok"
        }
        function config(key: string, json: string): void { Config[key] = JSON.parse(Qt.atob(json)) }
        function ready(): string { return win.pageItem ? "yes" : "no" }
        // full: the whole page however long; otherwise the window as seen.
        function grab(path: string, full: bool): void {
            const item = full ? win.pageBody : win.contentItem
            item.grabToImage(r => r.saveToFile(path))
        }
    }
}
