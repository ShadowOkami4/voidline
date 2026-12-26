pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Finds still wallpapers (images) and live wallpapers (QML packages).
// Scanned on demand, never in the background.
Singleton {
    id: root

    readonly property string home: Quickshell.env("HOME")
    readonly property string dataDir: Config.wallpaperDir
    // Bundled wallpapers for this screen shape first, then the user's own.
    readonly property var dirs: [dataDir + "/" + Config.aspectDir(Quickshell.screens[0] ?? null), dataDir,
        home + "/Pictures/Wallpapers", home + "/Bilder/Wallpapers"]
    property var files: []

    // [{ id, dir, name, description, author, options: [...], preview }]
    property var live: []
    property bool liveScanned: false

    function refresh() { scan.running = true; liveScan.running = true }

    // ---- Steam and Wallpaper Engine ----------------------------------------------------
    // Every Steam library (other drives too) and the Wallpaper Engine
    // backgrounds in them: found is not the same as ready, see wallpaper-engine.py.
    property var steamLibraries: []
    property string enginePath: ""
    property string engineAssets: ""
    property var renderers: ({ video: false, scene: false })
    property var engineItems: []
    property bool engineScanned: false
    property bool engineScanning: engineScan.running || engineAsking
    property bool engineAsking: false
    property string engineError: ""
    // Through voidlined when it is there (it also says when backgrounds are
    // downloaded or removed); otherwise wallpaper-engine.py.
    function scanEngine() {
        if (engineScanning) return
        engineAsking = Backend.ask("engine", d => { root.engineAsking = false; if (d) root.takeEngine(d); else engineScan.running = true })
        if (!engineAsking) engineScan.running = true
    }
    function takeEngine(d) {
        try {
            steamLibraries = d.libraries
            enginePath = d.engine
            engineAssets = d.assets || ""
            renderers = d.renderers
            engineItems = d.items
            engineError = ""
        } catch (e) {
            engineError = String(e)
        }
        engineScanned = true
    }
    Connections { target: Backend; function onChanged(what) { if (what === "engine" && root.engineScanned) root.scanEngine() } }
    readonly property var engineReady: engineItems.filter(i => i.state === "ready" && !gone.includes(i.id))

    // ---- taking one away ------------------------------------------------------------------
    // Workshop items are unsubscribed (Steam then removes the files); your own
    // pictures and Wallpaper Engine projects go to the bin. What Voidline ships
    // stays: an update would put it back, or stop at it as an edit of yours.
    property var gone: []   // Workshop ids unsubscribed this session, hidden at once
    function ownFile(path) {
        return [home + "/Pictures/Wallpapers/", home + "/Bilder/Wallpapers/"].some(d => String(path).startsWith(d))
    }
    // "unsubscribe", "delete" or "" for an entry of the picker
    function removal(x) {
        if (!x) return ""
        if (x.kind === "image") return ownFile(x.still) ? "delete" : ""
        if (x.kind === "engine" && x.item) return x.item.origin === "workshop" ? "unsubscribe" : x.item.origin === "mine" ? "delete" : ""
        return ""
    }
    function remove(x) {
        const how = removal(x)
        if (how === "delete") {
            trashRun.command = ["gio", "trash", "--", x.kind === "image" ? x.still : x.item.dir]
            trashRun.running = true
        } else if (how === "unsubscribe") {
            gone = gone.concat([x.item.id])
            forget(x.item.id)
            unsubRun.id = x.item.id
            unsubRun.command = ["python3", Quickshell.shellDir + "/workshop.py", "unsubscribe", x.item.id]
            unsubRun.running = true
        }
    }
    Process {
        id: trashRun
        onExited: code => { if (code !== 0) console.warn("Could not move the wallpaper to the bin"); root.refresh(); root.scanEngine() }
    }
    Process {
        id: unsubRun
        property string id: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let d = {}
                try { d = JSON.parse(text) } catch (e) { d = { error: "network" } }
                // The key may not be allowed to: show it again and let Steam do it.
                if (!d.ok) { root.gone = root.gone.filter(i => i !== unsubRun.id); root.openInSteam(unsubRun.id) }
            }
        }
    }
    // Previews rendered with your settings (engine-preview.py), by workshop
    // id: the pictures show them instead of the workshop's own preview.
    readonly property string renderedDir: home + "/.config/voidline/previews"
    property var rendered: ({})
    function readRendered() { renderedScan.running = false; renderedScan.running = true }
    Process {
        id: renderedScan
        command: ["sh", "-c", 'cd "$1" 2>/dev/null && for f in *.png; do [ -s "$f" ] && echo "$f"; done', "sh", root.renderedDir]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const m = {}
                for (const f of text.split("\n")) if (f.endsWith(".png")) m[f.slice(0, -4)] = true
                root.rendered = m
            }
        }
    }
    Connections { target: Config; function onPreviewStampChanged() { root.readRendered() } }
    // The picture for an item: its rendered preview (the stamp makes a new
    // render show), else its workshop preview.
    function shotOf(item) {
        if (!item || !item.dir || item.kind === "video") return item ? (item.preview || "") : ""
        const id = item.dir.replace(/\/+$/, "").split("/").pop()
        return rendered[id] ? renderedDir + "/" + id + ".png?v=" + Config.previewStamp : (item.preview || "")
    }
    function engineItem(dir) { return engineItems.find(i => i.dir === dir) ?? null }

    Process {
        id: engineScan
        command: ["python3", Quickshell.shellDir + "/wallpaper-engine.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                let d
                try { d = JSON.parse(text) } catch (e) {
                    root.engineError = String(e)
                    root.engineScanned = true
                    return
                }
                root.takeEngine(d)
            }
        }
    }


    function liveInfo(id) { return live.find(w => w.id === id) ?? null }

    // Option values handed to a live wallpaper: manifest defaults overridden by
    // what the user saved, converted to the type of the default.
    function liveValues(id) {
        const info = liveInfo(id), saved = Config.liveSaved(id), out = {}
        if (!info) return out
        for (const o of info.options) {
            let v = o.default
            if (saved[o.key] !== undefined) {
                const raw = saved[o.key]
                v = typeof o.default === "boolean" ? raw === "true"
                    : (typeof o.default === "number" ? (isNaN(Number(raw)) ? o.default : Number(raw)) : raw)
            }
            out[o.key] = v
        }
        return out
    }

    // A live wallpaper is in use: its manifest is needed right at start.
    readonly property bool engineWanted: Config.loaded && (Config.wallpaper.startsWith("engine:")
        || Config.screenWallpapers.some(e => e.includes("=engine:")))
    onEngineWantedChanged: if (engineWanted && !engineScanned) Backend.soon(() => { if (!root.engineScanned) root.scanEngine() })
    readonly property bool wanted: Config.loaded && Config.liveId.length > 0
    onWantedChanged: if (wanted && !liveScanned) liveScan.running = true

    Process {
        id: scan
        command: ["find"].concat(root.dirs).concat(["-maxdepth", "1", "-type", "f",
            "(", "-iname", "*.png", "-o", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.webp", ")"])
        stdout: StdioCollector {
            onStreamFinished: root.files = text.split("\n").filter(l => l.length > 0).sort()
        }
    }

    // One line per package: "<dir>\t<manifest json on one line>"
    Process {
        id: liveScan
        command: ["sh", "-c", "for d in \"$1\"/*/; do [ -f \"$d/wallpaper.qml\" ] || continue; printf '%s\\t' \"${d%/}\"; [ -f \"$d/wallpaper.json\" ] && tr -d '\\n' < \"$d/wallpaper.json\"; echo; done", "sh", Config.liveDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = []
                for (const line of text.split("\n")) {
                    const tab = line.indexOf("\t")
                    if (tab < 0) continue
                    const dir = line.slice(0, tab), id = dir.slice(dir.lastIndexOf("/") + 1)
                    let meta = {}
                    try { meta = JSON.parse(line.slice(tab + 1) || "{}") } catch (e) { console.warn("live wallpaper", id, "has a broken wallpaper.json:", e) }
                    found.push({
                        id: id,
                        dir: dir,
                        name: meta.name || id,
                        description: meta.description || "",
                        author: meta.author || "",
                        options: Array.isArray(meta.options) ? meta.options.filter(o => o && o.key && o.default !== undefined) : [],
                        preview: dir + "/preview.png"
                    })
                }
                root.live = found.sort((a, b) => a.name.localeCompare(b.name))
                root.liveScanned = true
            }
        }
    }

    // ---- choosing: the picker (Super + W) and the Colours page -------------------------
    // What a wallpaper is saved as. c: { kind: image | live | video | engine, still,
    // live, video, dir }.
    function entryOf(c) {
        if (!c || c.kind === "none") return ""
        if (c.kind === "live") return "live:" + c.live
        if (c.kind === "video") return Config.videoEntry(c.video, c.still)
        if (c.kind === "engine") return Config.engineEntry(c.dir, c.still)
        return c.still
    }
    // A Wallpaper Engine item as something to choose.
    function engineChoice(i) {
        return { kind: i.kind === "video" ? "video" : (i.kind === "scene" || i.kind === "web" ? "engine" : "image"),
                 dir: i.dir, still: i.preview, video: i.kind === "video" ? i.file : "", title: i.title,
                 state: i.state, reason: i.state === "ready" ? "" : i.reason }
    }
    // Sets it for screens: ["*"] is every screen (their own pictures go),
    // otherwise those named keep it as their own. Live wallpapers are for
    // every screen only.
    function applyTo(screens, entry) {
        if (screens.includes("*")) {
            Config.screenWallpapers = []
            Config.wallpaper = entry
            return true
        }
        if (entry.startsWith("live:")) return false
        for (const n of screens) Config.setScreenWallpaper(n, entry)
        return true
    }

    // ---- the Steam Workshop of Wallpaper Engine -------------------------------------------
    // Searching needs a Steam Web API key, kept in the keyring by keys.py;
    // the shell only learns whether there is one.
    property bool workshopKey: false
    property bool workshopKeyRead: false
    property var workshopItems: []
    property int workshopTotal: 0
    property string workshopError: ""
    readonly property bool workshopBusy: workshopRun.running
    function checkKeys() { if (!keyCheck.running) keyCheck.running = true }
    function workshopSearch(sort, text, tags) {
        if (!workshopKey) return
        workshopRun.running = false
        workshopRun.command = ["python3", Quickshell.shellDir + "/workshop.py", "search", sort, text || ""].concat(tags || [])
        workshopRun.running = true
    }
    // ---- subscribing from the shell, then applying when Steam has it ----
    // [{ id, title, preview, apply, screens, state: subscribing | waiting |
    //    downloading | ready | applied | steam | failed, since }]
    property var pending: []
    function pendingOf(id) { return pending.find(p => p.id === id) ?? null }
    function setPending(id, changes) {
        pending = pending.map(p => p.id === id ? Object.assign({}, p, changes) : p)
    }
    // Subscribes with your key (Steam's client downloads it); with apply,
    // the wallpaper is set for those screens as soon as it is there.
    function subscribe(item, apply, screens) {
        if (!item || !item.id) return
        const known = engineItems.find(i => i.id === item.id && i.state === "ready")
        if (known) { if (apply) applyTo(screens || ["*"], entryOf(engineChoice(known))); return }
        const was = pendingOf(item.id)
        if (was) { setPending(item.id, { apply: apply || was.apply, screens: screens || was.screens }); return }
        pending = pending.concat([{ id: item.id, title: item.title || "", preview: item.preview || "", apply: !!apply,
                                    screens: screens || ["*"], state: "subscribing", since: Date.now() }])
        subQueue = subQueue.concat([item.id])
        nextSub()
    }
    function forget(id) { pending = pending.filter(p => p.id !== id) }
    property var subQueue: []
    function nextSub() {
        if (subRun.running || subQueue.length === 0) return
        subRun.id = subQueue[0]
        subQueue = subQueue.slice(1)
        subRun.command = ["python3", Quickshell.shellDir + "/workshop.py", "subscribe", subRun.id]
        subRun.running = true
    }
    Process {
        id: subRun
        property string id: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let d = {}
                try { d = JSON.parse(text) } catch (e) { d = { error: "network" } }
                if (d.ok) root.setPending(subRun.id, { state: "waiting", since: Date.now() })
                else {
                    // The key may not be allowed to subscribe: Steam does it, we still wait.
                    root.setPending(subRun.id, { state: "steam", since: Date.now(), error: d.error || "" })
                    root.openInSteam(subRun.id)
                }
                Qt.callLater(root.nextSub)
            }
        }
    }
    // Looks every few seconds until each one is downloaded.
    Timer {
        interval: 3000
        repeat: true
        running: root.pending.some(p => ["waiting", "downloading", "steam"].includes(p.state)) && !statusRun.running
        onTriggered: {
            const ids = root.pending.filter(p => ["waiting", "downloading", "steam"].includes(p.state)).map(p => p.id)
            if (!ids.length) return
            statusRun.command = ["python3", Quickshell.shellDir + "/workshop.py", "status"].concat(ids)
            statusRun.running = true
        }
    }
    Process {
        id: statusRun
        stdout: StdioCollector {
            onStreamFinished: {
                let d = {}
                try { d = JSON.parse(text).status || {} } catch (e) { return }
                let fresh = false
                for (const id in d) {
                    const p = root.pendingOf(id)
                    if (!p) continue
                    if (d[id] === "ready") { root.setPending(id, { state: "ready" }); fresh = true }
                    else if (d[id] === "downloading" && p.state !== "downloading") root.setPending(id, { state: "downloading" })
                    // Steam did not start within two minutes: it is probably not running.
                    else if (d[id] === "waiting" && p.state === "waiting" && Date.now() - p.since > 120000) root.setPending(id, { state: "failed" })
                }
                if (fresh) { root.rescanAfterDownload = true; root.scanEngine() }
            }
        }
    }
    property bool rescanAfterDownload: false
    // After a scan: apply what was waiting for it.
    onEngineItemsChanged: {
        if (!rescanAfterDownload) return
        rescanAfterDownload = false
        for (const p of pending.filter(p => p.state === "ready")) {
            const it = engineItems.find(i => i.id === p.id)
            if (!it) continue
            if (p.apply && it.state === "ready") { applyTo(p.screens, entryOf(engineChoice(it))); setPending(p.id, { state: "applied" }) }
            else setPending(p.id, { state: it.state === "ready" ? "done" : "failed" })
        }
    }

    // Opens the item in Steam, where it is subscribed to and downloaded.
    function openInSteam(id) {
        Quickshell.execDetached(["xdg-open", id ? "steam://url/CommunityFilePage/" + id : "steam://url/SteamWorkshopPage/431960"])
    }
    Process {
        id: keyCheck
        command: ["python3", Quickshell.shellDir + "/keys.py", "has", "steam-web-api"]
        stdout: StdioCollector { onStreamFinished: { root.workshopKey = text.trim() === "yes"; root.workshopKeyRead = true } }
    }
    Process {
        id: workshopRun
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    root.workshopError = d.error || ""
                    root.workshopItems = d.items || []
                    root.workshopTotal = d.total || 0
                    if (d.error === "nokey") root.workshopKey = false
                } catch (e) { root.workshopError = "network"; root.workshopItems = [] }
            }
        }
    }
}
