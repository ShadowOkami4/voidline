pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// The games on this computer, for the launcher's Games tab and Settings >
// Games: the Steam library with its cover art (every library folder, native
// and Flatpak Steam), and installed apps in the "Game" category, which is
// where Heroic, Lutris, Bottles, itch and games with their own installer
// put their shortcuts.
Singleton {
    id: root

    // [{ id, name, size, last, poster, hero, logo }], the one played last first.
    property var steam: []
    property bool scanned: false
    // Native tools and the LSFG Vulkan layer detected on this computer.
    property var tools: ({})
    property bool toolsScanned: false
    property int lsfgVersion: 0
    property string losslessDll: ""
    property string toolError: ""
    // ---- the start profile as Steam launch options --------------------------------
    // Built from Config.gameProfile and what is installed; the same text the
    // settings copy and the game screen writes into Steam (launchopts.py).
    readonly property bool lsfgReady: tools.lsfg === true && lsfgVersion === 2 && losslessDll.length > 0
    function shellQuote(value) { return "'" + String(value).replace(/'/g, "'\\''") + "'" }
    readonly property string profileOptions: {
        const p = Config.gameProfile, parts = []
        if (p.includes("gamemode") && tools.gamemode) parts.push("gamemoderun")
        if (p.includes("gamescope") && tools.gamescope) parts.push("gamescope", "-f", "--")
        if (p.includes("lsfg") && lsfgReady) parts.push("env", "LSFGVK_ENV=1", "LSFGVK_MULTIPLIER=" + Config.gameMultiplier, "LSFGVK_DLL_PATH=" + shellQuote(losslessDll))
        if (p.includes("mangohud") && tools.mangohud) parts.push("mangohud")
        parts.push("%command%")
        return parts.join(" ")
    }

    function checkTools(path = "") {
        if (toolScan.running) return
        toolScan.command = ["python3", Quickshell.shellDir + "/gaming-tools.py", path]
        toolScan.running = true
    }
    Process {
        id: toolScan
        running: true
        command: ["python3", Quickshell.shellDir + "/gaming-tools.py"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const result = JSON.parse(text)
                    root.tools = result.tools
                    root.lsfgVersion = result.version
                    root.losslessDll = result.dll
                    root.toolError = result.error
                    root.toolsScanned = true
                } catch (_) { root.toolError = "Could not check installed gaming tools." }
            }
        }
        onExited: (code, status) => {
            if (code !== 0) root.toolError = "Could not check installed gaming tools."
        }
    }

    // Steam makes a shortcut for each of its games; those are already listed.
    readonly property var apps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && (e.categories || []).includes("Game") && e.id !== "steam"
            && !String(e.execString || "").includes("steam://") && !steam.some(g => g.name === e.name))
        .sort((a, b) => a.name.localeCompare(b.name))

    // Everything in one list for the launcher: { key, kind, name, poster, last, entry, game, hidden }.
    // A game is hidden from this list by a right click in the launcher.
    readonly property var everything: steam.map(g => ({ key: "steam:" + g.id, kind: "steam", name: g.name, poster: g.poster, icon: "", last: g.last, game: g, entry: null,
            hidden: Apps.hiddenGames.includes("steam:" + g.id) }))
        .concat(apps.map(e => ({ key: "app:" + e.id, kind: "app", name: e.name, poster: "", icon: e.icon || "", last: 0, game: null, entry: e,
            hidden: Apps.hiddenGames.includes("app:" + e.id) })))
    readonly property var all: everything.filter(g => !g.hidden)
    readonly property int hiddenCount: everything.length - all.length

    // Shown in the Games tab, so the Apps tab can leave it out: Steam's game
    // shortcuts and everything listed under apps above.
    readonly property var appIds: apps.map(e => e.id)
    function isGame(e) { return !!e && (String(e.execString || "").includes("steam://rungameid") || appIds.includes(e.id)) }

    function play(g) { Apps.openUrl("steam://rungameid/" + g.id) }
    function start(item) {
        if (!item) return
        if (item.kind === "steam") play(item.game)
        else { Apps.used(item.entry); Apps.launch(item.entry) }
    }
    // New games show up the next time the list is wanted.
    function refresh() { scanSteam(); checkTools(); refreshGrid() }
    // Through voidlined when it is there (and it says when the library
    // changes); otherwise the scan below.
    property bool asking: false
    function scanSteam() {
        if (asking || scan.running) return
        asking = Backend.ask("steam", rows => { root.asking = false; if (rows) root.takeSteam(rows); else scan.running = true })
        if (!asking) scan.running = true
    }
    // [[id, name, size, last played, poster, hero, logo, folder], ...]
    function takeSteam(rows) {
        const seen = {}, games = []
        for (const p of rows) {
            // Runtimes and tools are not games.
            if (p.length < 7 || !p[0] || seen[p[0]] || /Proton|Steam Linux Runtime|Steamworks|Steam Runtime/.test(p[1])) continue
            seen[p[0]] = true
            games.push({ id: p[0], name: p[1], size: Number(p[2]) || 0, last: Number(p[3]) || 0, poster: p[4], hero: p[5], logo: p[6], dir: p[7] || "" })
        }
        games.sort((a, b) => (b.last - a.last) || a.name.localeCompare(b.name))
        // Unchanged: keep the list, so nothing on screen is built again.
        if (JSON.stringify(games) !== JSON.stringify(steam)) steam = games
        scanned = true
    }
    Connections {
        target: Backend
        function onChanged(what) {
            if (what === "steam" && root.scanned) root.scanSteam()
            // Voidline's own art changes read the grid already.
            else if (what === "grid" && Date.now() - root.gridRead > 5000) root.refreshGrid()
        }
    }
    Component.onCompleted: Backend.soon(() => { root.scanSteam(); root.refreshGrid() })

    // ---- art: Steam's grid folder first (what you chose, Steam shows it too) ----
    // { appid: { cover, hero, logo, icon } }, and which of them Voidline wrote.
    property var grid: ({})
    property var gridMine: ({})
    property string gridDir: ""
    // Changes when the grid is read again: a picture replaced under the same name loads anew.
    property int gridStamp: 0
    property bool gridAsking: false
    property double gridRead: 0
    function refreshGrid() {
        if (gridAsking || gridScan.running) return
        gridAsking = Backend.ask("grid", d => { root.gridAsking = false; if (d) root.takeGrid(d); else gridScan.running = true })
        if (!gridAsking) gridScan.running = true
    }
    function takeGrid(d) { grid = d.art || {}; gridMine = d.mine || {}; gridDir = d.grid || ""; gridStamp++; gridRead = Date.now() }
    function art(g) {
        const c = grid[g.id] || {}
        return { poster: c.cover || g.poster, hero: c.hero || g.hero, logo: c.logo || g.logo, icon: c.icon || "" }
    }
    // A Steam game with its art and the shell's own marks, for the game screen.
    readonly property var library: steam.map(g => Object.assign({}, g, art(g), { key: "steam:" + g.id, kind: "steam",
            fav: Apps.favGames.includes("steam:" + g.id), custom: gridMine[g.id] || [] }))
        .filter(g => !Apps.hiddenGames.includes(g.key))
    readonly property var others: apps.map(e => ({ key: "app:" + e.id, kind: "app", id: e.id, name: e.name, icon: e.icon || "", entry: e,
            poster: "", hero: "", logo: "", size: 0, last: 0, dir: "", fav: Apps.favGames.includes("app:" + e.id), custom: [] }))
        .filter(g => !Apps.hiddenGames.includes(g.key))
    Process {
        id: gridScan
        command: ["python3", Quickshell.shellDir + "/gridart.py", "grid"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { root.takeGrid(JSON.parse(text)) } catch (e) {}
            }
        }
    }

    Process {
        id: scan
        command: ["sh", "-c", `
for root in "$HOME/.local/share/Steam" "$HOME/.steam/steam" "$HOME/.var/app/com.valvesoftware.Steam/data/Steam"; do
    [ -d "$root/steamapps" ] || continue
    cache="$root/appcache/librarycache"
    { echo "$root/steamapps"; sed -nE 's|^[[:space:]]*"path"[[:space:]]*"(.*)"|\\1/steamapps|p' "$root/steamapps/libraryfolders.vdf" 2>/dev/null; } | sort -u | while read -r lib; do
        for f in "$lib"/appmanifest_*.acf; do
            [ -f "$f" ] || continue
            v() { sed -nE "s|^[[:space:]]*\\"$1\\"[[:space:]]*\\"(.*)\\"|\\\\1|p" "$f" | head -n 1; }
            id=$(v appid)
            art() { for n in "$@"; do p=$(find "$cache/$id" -name "$n" 2>/dev/null | head -n 1); [ -n "$p" ] && { echo "$p"; return; }; done; }
            dir="$lib/common/$(v installdir)"; [ -d "$dir" ] || dir=""
            printf '@@game %s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' "$id" "$(v name)" "$(v SizeOnDisk)" "$(v LastPlayed)" "$(art 'library_600x900*.jpg' library_capsule.jpg)" "$(art library_hero.jpg library_header.jpg header.jpg)" "$(art logo.png)" "$dir"
        done
    done
done
true`]
        stdout: StdioCollector {
            onStreamFinished: root.takeSteam(text.split("\n").filter(l => l.startsWith("@@game ")).map(l => l.slice(7).split("\t")))
        }
    }
}
