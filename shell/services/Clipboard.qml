pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Clipboard history through cliphist + wl-clipboard. The shell only starts the
// watcher and reads the list; cliphist keeps the history. Pinned entries are
// the shell's own: their text is kept in ~/.local/state/voidline/
// clipboard-pins.json (only what you pinned), so they survive a "Clear".
Singleton {
    id: root

    property bool available: false
    // [{ id, text, image, kind, format, size, thumb }]
    // kind: "image" | "colour" | "link" | "command" | "text"
    property var entries: []
    // Pinned texts, newest first.
    property var pins: []

    readonly property string stateDir: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/voidline"
    readonly property string thumbDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/voidline-clip"

    // What a copied text is, for its symbol and how it is drawn.
    function kindOf(text) {
        const t = String(text).trim()
        if (/^(#[0-9a-f]{3,4}|#[0-9a-f]{6}|#[0-9a-f]{8}|rgba?\([\d\s.,%]+\)|hsla?\([\d\s.,%deg]+\))$/i.test(t)) return "colour"
        if (/^(https?:\/\/|www\.)\S+$/i.test(t) || /^[\w-]+(\.[\w-]+)+\/\S*$/.test(t)) return "link"
        if (!t.includes("\n") && (/^(sudo|cd|ls|git|cat|cp|mv|rm|mkdir|echo|grep|sed|awk|find|curl|wget|ssh|systemctl|journalctl|pacman|yay|paru|hyprctl|niri|qs|npm|pnpm|cargo|python3?|docker|flatpak|chmod|chown|tar|unzip|make|kill|pkill|ps|top|htop|nano|vim?|nvim)\b/.test(t) || /^\$ /.test(t)))
            return "command"
        return "text"
    }
    function isPinned(text) { return pins.includes(String(text)) }
    function pin(text) {
        const t = String(text)
        if (t.length === 0 || t.length > 20000) return
        pins = [t].concat(pins.filter(p => p !== t)).slice(0, 30)
        pinFile.setText(JSON.stringify(pins))
    }
    function unpin(text) {
        pins = pins.filter(p => p !== String(text))
        pinFile.setText(JSON.stringify(pins))
    }
    // A pinned text back onto the clipboard.
    function pickText(text) { Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", String(text)]) }

    FileView {
        id: pinFile
        path: root.stateDir + "/clipboard-pins.json"
        printErrors: false
        onLoaded: { try { const v = JSON.parse(text()); if (Array.isArray(v)) root.pins = v.map(String) } catch (e) {} }
        onSaveFailed: Quickshell.execDetached(["mkdir", "-p", root.stateDir])
    }

    // Small pictures of copied images, made when the list is read.
    Process {
        id: thumbs
        property var ids: []
        command: ["sh", "-c", "d=\"$1\"; shift; mkdir -p \"$d\" && chmod 700 \"$d\"; for i in \"$@\"; do [ -s \"$d/$i\" ] || cliphist decode \"$i\" > \"$d/$i\" 2>/dev/null; done; echo done", "sh", root.thumbDir].concat(ids)
        stdout: StdioCollector { onStreamFinished: { root.thumbIds = thumbs.ids.slice(); root.thumbsReady++ } }
    }
    property int thumbsReady: 0
    // Entries whose small picture is written.
    property var thumbIds: []
    function thumbOf(entry) { return entry && entry.image && thumbIds.includes(entry.id) ? entry.thumb : "" }

    function refresh() { if (available) list.running = true }
    function pick(id) {
        Quickshell.execDetached(["sh", "-c", "cliphist decode \"$1\" | wl-copy", "sh", String(id)])
    }
    function remove(id) {
        Quickshell.execDetached(["sh", "-c", "printf '%s\\t' \"$1\" | cliphist delete", "sh", String(id)])
        entries = entries.filter(e => e.id !== id)
    }
    // Pinned entries stay.
    function clear() { Quickshell.execDetached(["cliphist", "wipe"]); entries = []; Quickshell.execDetached(["sh", "-c", "rm -rf -- \"$1\"", "sh", thumbDir]) }

    Process {
        running: true
        command: ["sh", "-c", "command -v cliphist >/dev/null && command -v wl-paste >/dev/null"]
        onExited: code => root.available = code === 0
    }
    // Records everything that is copied (text and images).
    Process { running: root.available; command: Shell.solo("cliphist", ["wl-paste", "--watch", "cliphist", "store"]) }

    Process {
        id: list
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t")
                    if (tab <= 0) continue
                    const body = line.slice(tab + 1)
                    const id = line.slice(0, tab)
                    // "[[ binary data 812 KiB png 1920x1080 ]]"
                    const bin = body.match(/^\[\[ binary data (\S+ \S+) (png|jpe?g|bmp|gif|webp) ?(\d+x\d+)? ?\]\]/i)
                    out.push({ id: id, text: body, image: !!bin, kind: bin ? "image" : root.kindOf(body),
                               format: bin ? bin[2].toUpperCase() : "", size: bin && bin[3] ? bin[3].replace("x", " × ") : (bin ? bin[1] : ""),
                               thumb: bin ? "file://" + root.thumbDir + "/" + id : "" })
                    if (out.length >= 200) break
                }
                root.entries = out
                const imgs = out.filter(e => e.image && /^\d+$/.test(e.id)).slice(0, 12).map(e => e.id)
                if (imgs.length > 0 && !thumbs.running) { thumbs.ids = imgs; thumbs.running = true }
            }
        }
    }

    Connections {
        target: Shell
        function onPanelChanged() { if (Shell.panel === "clipboard") root.refresh() }
    }
}
