import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Game mode, the tools games like, and the games on this computer: the Steam
// library with its cover art, and installed apps in the "Game" category.
ColumnLayout {
    id: page
    spacing: 24

    // [{ id, name, size, last, poster, hero, logo }] from Steam's library
    // files, the one played last first.
    property var steam: []
    property bool scanned: false
    // Tools found: { gamemode, mangohud, gamescope }
    property var tools: ({})
    readonly property var latest: steam.length > 0 && steam[0].last > 0 ? steam[0] : null
    readonly property real steamBytes: steam.reduce((sum, g) => sum + g.size, 0)
    // Steam makes a shortcut for each of its games; those are already listed.
    readonly property var apps: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && (e.categories || []).includes("Game") && e.id !== "steam"
            && !String(e.execString || "").includes("steam://") && !steam.some(g => g.name === e.name))
        .sort((a, b) => a.name.localeCompare(b.name))

    function gb(bytes) {
        const g = bytes / 1073741824
        return g >= 10 ? Math.round(g) + " GB" : (g >= 1 ? g.toFixed(1) + " GB" : Math.max(1, Math.round(bytes / 1048576)) + " MB")
    }
    function ago(seconds) {
        if (!seconds) return Lang.t("Not played yet")
        const days = Math.floor((Date.now() / 1000 - seconds) / 86400)
        return days <= 0 ? Lang.t("Played today") : (days === 1 ? Lang.t("Played yesterday") : Lang.t("Played %1 days ago").arg(days))
    }
    function play(g) { Apps.openUrl("steam://rungameid/" + g.id) }

    Process {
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
            printf '@@game %s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' "$id" "$(v name)" "$(v SizeOnDisk)" "$(v LastPlayed)" "$(art 'library_600x900*.jpg' library_capsule.jpg)" "$(art library_hero.jpg library_header.jpg header.jpg)" "$(art logo.png)"
        done
    done
done
for t in gamemoderun mangohud gamescope; do command -v $t >/dev/null && echo "@@tool $t"; done
true`]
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
                    games.push({ id: p[0], name: p[1], size: Number(p[2]) || 0, last: Number(p[3]) || 0, poster: p[4], hero: p[5], logo: p[6] })
                }
                page.steam = games.sort((a, b) => (b.last - a.last) || a.name.localeCompare(b.name))
                page.tools = tools
                page.scanned = true
            }
        }
    }

    // ---- Last played: the game's own artwork ------------------------------------
    ClippingRectangle {
        visible: page.latest !== null
        Layout.fillWidth: true
        implicitHeight: 250
        radius: Theme.cornerXXL
        color: Theme.surfaceContainerHigh

        Image {
            anchors.fill: parent
            source: page.latest && page.latest.hero ? "file://" + page.latest.hero : ""
            sourceSize.width: 1400
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 0.72) }
                GradientStop { position: 0.65; color: Qt.rgba(0, 0, 0, 0.1) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        ColumnLayout {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 28
            width: Math.min(parent.width * 0.55, 420)
            spacing: 12
            Image {
                id: logo
                visible: status === Image.Ready
                Layout.preferredWidth: Math.min(implicitWidth, 300)
                Layout.preferredHeight: Math.min(96, implicitHeight * Layout.preferredWidth / Math.max(1, implicitWidth))
                source: page.latest && page.latest.logo ? "file://" + page.latest.logo : ""
                sourceSize.width: 600
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                asynchronous: true
            }
            Label {
                visible: !logo.visible
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: page.latest ? page.latest.name : ""
                font.pixelSize: 30
                font.weight: Font.Black
                color: "#FFFFFF"
            }
            RowLayout {
                spacing: 14
                Pressable {
                    implicitWidth: playRow.implicitWidth + 40
                    implicitHeight: 48
                    color: Theme.primary
                    tint: Theme.inkOnPrimary
                    onClicked: page.play(page.latest)
                    Row {
                        id: playRow
                        anchors.centerIn: parent
                        spacing: 6
                        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "play_arrow"; filled: true; size: 24; color: Theme.inkOnPrimary }
                        Label { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Play"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                    }
                }
                Label {
                    text: page.latest ? page.ago(page.latest.last) : ""
                    font.weight: Font.DemiBold
                    color: "#FFFFFF"
                    opacity: 0.85
                }
            }
        }
    }

    // ---- Game mode ------------------------------------------------------------------
    SegGroup {
        title: Lang.t("While you play")
        SegItem {
            icon: "sports_esports"
            hue: 0
            lobes: 8
            title: Lang.t("Game mode")
            description: Lang.t("Switches off blur, shadows and window animations, pauses the live wallpaper and holds back notification popups.")
            Toggle { checked: Config.gameMode; onToggled: v => Config.gameMode = v }
        }
        SegItem {
            visible: Compositor.name === "hyprland"
            icon: "autorenew"
            hue: 1
            lobes: 0
            title: Lang.t("Variable refresh rate")
            description: Lang.t("The screen follows the game's frame rate (FreeSync / G-Sync).")
            Toggle { checked: Config.hyprland.vrr; onToggled: v => Config.hyprland.vrr = v }
        }
    }

    // ---- Library ---------------------------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Label { Layout.fillWidth: true; text: Lang.t("Library"); font.weight: Font.Bold; color: Theme.primary }
            Label {
                visible: page.steam.length + page.apps.length > 0
                text: (page.steam.length + page.apps.length === 1 ? Lang.t("1 game") : Lang.t("%1 games").arg(page.steam.length + page.apps.length)) + (page.steamBytes > 0 ? "  ·  " + page.gb(page.steamBytes) : "")
                font.pixelSize: Theme.textLabel
                color: Theme.inkMuted
            }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 12
            Repeater {
                model: page.steam
                Cover {
                    required property var modelData
                    name: modelData.name
                    poster: modelData.poster
                    iconName: "steam_icon_" + modelData.id
                    detail: modelData.size > 0 ? page.gb(modelData.size) : ""
                    onClicked: page.play(modelData)
                }
            }
            Repeater {
                model: page.apps
                Cover {
                    required property var modelData
                    name: modelData.name
                    iconName: modelData.icon
                    onClicked: Apps.launch(modelData)
                }
            }
        }
        Label {
            visible: page.scanned && page.steam.length === 0 && page.apps.length === 0
            Layout.fillWidth: true
            leftPadding: 8
            wrapMode: Text.Wrap
            text: Lang.t("No games found. Games from Steam and installed game apps show up here.")
            color: Theme.inkMuted
        }
    }

    // ---- Tools ------------------------------------------------------------------------
    SegGroup {
        title: Lang.t("Tools for games")
        Repeater {
            model: [
                { key: "gamemode", pkg: "gamemode", icon: "speed", title: "GameMode",
                  text: Lang.t("Gives a game the processor's full speed while it runs. In Steam: launch options “gamemoderun %command%”.") },
                { key: "mangohud", pkg: "mangohud", icon: "monitoring", title: "MangoHud",
                  text: Lang.t("Shows frame rate, temperatures and load over the game. In Steam: “mangohud %command%”.") },
                { key: "gamescope", pkg: "gamescope", icon: "fit_screen", title: "Gamescope",
                  text: Lang.t("Runs a game in its own small compositor: fixed resolution, upscaling, frame limits.") }
            ]
            SegItem {
                id: tool
                required property var modelData
                required property int index
                readonly property bool have: page.tools[modelData.key] === true
                icon: modelData.icon
                hue: index + 2
                lobes: [5, 4, 8][index]
                title: modelData.title
                description: modelData.text
                Row {
                    spacing: 6
                    MIcon { visible: tool.have; anchors.verticalCenter: parent.verticalCenter; icon: "check_circle"; filled: true; size: 24; color: Theme.primary }
                    Label { visible: tool.have; anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Installed"); font.weight: Font.DemiBold; color: Theme.inkMuted }
                    Pressable {
                        visible: page.scanned && !tool.have
                        width: 120
                        height: 42
                        color: Theme.primary
                        tint: Theme.inkOnPrimary
                        onClicked: Shell.findApp(tool.modelData.pkg)
                        Label { anchors.centerIn: parent; text: Lang.t("Install"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                    }
                }
            }
        }
    }

    // A game as a box cover: Steam's portrait art, or the app's icon on a tile.
    component Cover: Pressable {
        id: cover
        property string name: ""
        property string poster: ""
        property string iconName: ""
        property string detail: ""
        width: 148
        height: 222 + 52
        restRadius: Theme.cornerL
        pressedRadius: Theme.cornerM

        ClippingRectangle {
            id: art
            width: parent.width
            height: 222
            radius: Theme.cornerL
            color: Theme.surfaceContainerHigh
            scale: cover.hovered ? 1.03 : 1
            Behavior on scale { Spring {} }
            Image {
                id: picture
                anchors.fill: parent
                source: cover.poster.length > 0 ? "file://" + cover.poster : ""
                sourceSize.width: 300
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            AppIcon {
                visible: picture.status !== Image.Ready
                anchors.centerIn: parent
                size: 64
                icon: cover.iconName
                name: cover.name
            }
            Item {
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 10
                width: 40
                height: 40
                scale: cover.hovered ? 1 : 0
                Behavior on scale { Spring {} }
                Blob { anchors.fill: parent; lobes: 8; fill: Theme.primary }
                MIcon { anchors.centerIn: parent; icon: "play_arrow"; filled: true; size: 24; color: Theme.inkOnPrimary }
            }
        }
        Column {
            anchors.top: art.bottom
            anchors.topMargin: 8
            width: parent.width
            Label { width: parent.width; elide: Text.ElideRight; text: cover.name; font.weight: Font.DemiBold }
            Label { width: parent.width; elide: Text.ElideRight; text: cover.detail; font.pixelSize: Theme.textLabel; color: Theme.inkMuted }
        }
    }
}
