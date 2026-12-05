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
    // Tools found: { gamemode, mangohud, gamescope }
    property var tools: ({})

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
    function refresh() { if (!scan.running) scan.running = true }

    Process {
        id: scan
        running: true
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
for t in gamemoderun mangohud gamescope; do command -v $t >/dev/null && echo "@@tool $t"; donetrue`]
        stdout: StdioCollector {
            onStreamFinished: {
                const seen = {}, games = [], tools = {}
                for (const line of text.split("\n")) {
                    if (line.startsWith("@@tool ")) { tools[line.slice(7).replace("run", "")] = true; continue }
                    if (!line.startsWith("@@game ")) continue
                    const p = line.slice(7).split("\t")
                    // Runtimes and tools are not games.
                    if (p.length < 7 || !p[0] || seen[p[0]] || /Proton|Steam Linux Runtime|Steamworks|Steam Runtime/.test(p[1])) continue
                    seen[p[0]] = true
                    games.push({ id: p[0], name: p[1], size: Number(p[2]) || 0, last: Number(p[3]) || 0, poster: p[4], hero: p[5], logo: p[6], dir: p[7] || "" })
                }
                root.steam = games.sort((a, b) => (b.last - a.last) || a.name.localeCompare(b.name))
                root.tools = tools
                root.scanned = true
            }
        }
    }
}
