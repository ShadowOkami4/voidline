pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Synced lyrics for what plays (any MPRIS player: Spotify, browsers, mpv),
// from LRCLIB (https://lrclib.net, free, no account). Only asks while a
// widget shows lyrics: views count up `users`. What is sent: the title,
// artist, album and length of the track, nothing else. Each track is
// asked once per session.
Singleton {
    id: root

    property int users: 0
    // "" (nothing asked), "loading", "ready", "none" (no synced lyrics),
    // "instrumental", "error" (no answer).
    property string status: ""
    // [{ t: seconds, text }], in order.
    property var lines: []
    property real position: 0

    readonly property string key: Media.available && Media.title ? Media.artist + "\n" + Media.title : ""
    property var cache: ({})

    readonly property int index: {
        let i = -1
        for (let j = 0; j < lines.length; j++) {
            if (lines[j].t <= position + 0.3) i = j
            else break
        }
        return i
    }
    readonly property string current: index >= 0 ? lines[index].text : ""
    readonly property string next: index + 1 < lines.length ? lines[index + 1].text : ""

    onKeyChanged: fetch()
    onUsersChanged: if (users > 0 && status === "") fetch()

    // Players do not announce every moment; ask while lyrics are shown.
    Timer {
        interval: 200; repeat: true
        running: root.users > 0 && root.status === "ready" && !!Media.player
        onTriggered: { Media.player.positionChanged(); root.position = Media.player.position }
    }

    function apply(r) {
        status = r.status
        lines = r.lines
        position = Media.player ? Media.player.position : 0
    }
    function fetch() {
        if (users <= 0 || !key) { status = ""; lines = []; return }
        if (cache[key]) { apply(cache[key]); return }
        status = "loading"
        lines = []
        const p = Media.player
        ask.asked = key
        ask.command = ["sh", "-c", `ua="Voidline desktop shell"
curl -sfG -m 10 -A "$ua" --data-urlencode "track_name=$1" --data-urlencode "artist_name=$2" --data-urlencode "album_name=$3" --data-urlencode "duration=$4" https://lrclib.net/api/get \
 || curl -sfG -m 10 -A "$ua" --data-urlencode "track_name=$1" --data-urlencode "artist_name=$2" https://lrclib.net/api/search`,
            "sh", Media.title, Media.artist, p && p.trackAlbum ? p.trackAlbum : "", String(p && p.lengthSupported ? Math.round(p.length) : 0)]
        ask.running = true
    }
    // "[01:23.45] words" -> { t: 83.45, text: "words" }
    function parse(lrc) {
        const out = []
        for (const l of String(lrc).split("\n")) {
            const m = l.match(/^\[(\d+):(\d+(?:\.\d+)?)\]\s*(.*)$/)
            if (m) out.push({ t: Number(m[1]) * 60 + Number(m[2]), text: m[3].trim() })
        }
        return out.sort((a, b) => a.t - b.t)
    }

    Process {
        id: ask
        property string asked: ""
        stdout: StdioCollector {
            onStreamFinished: {
                let r = { status: "error", lines: [] }
                try {
                    let d = JSON.parse(text)
                    if (Array.isArray(d)) d = d.find(x => x.syncedLyrics) || d.find(x => x.instrumental) || null
                    if (!d) r = { status: "none", lines: [] }
                    else if (d.instrumental) r = { status: "instrumental", lines: [] }
                    else if (d.syncedLyrics) {
                        const lines = root.parse(d.syncedLyrics)
                        r = lines.length ? { status: "ready", lines: lines } : { status: "none", lines: [] }
                    } else r = { status: "none", lines: [] }
                } catch (e) {}
                // Only a real answer is kept; a failed one is asked again next time.
                if (r.status !== "error") { const c = root.cache; c[ask.asked] = r; root.cache = c }
                if (ask.asked === root.key) root.apply(r)
            }
        }
        onExited: code => { if (code !== 0 && ask.asked === root.key) root.status = code === 22 ? "none" : "error" }
    }
}
