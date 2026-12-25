import Quickshell
import QtQuick
import qs.core
import qs.services
import qs.widgets

// Spiele. One idea per band:
//  1. The game you played last as a hero, ready to start, with the profile
//     it starts with shown as chips.
//  2. Game mode as three choices with what it does spelled out as chips you
//     can switch one by one.
//  3. The library as cover art beside a supporting pane: the chosen game's
//     start profile (MangoHud, GameMode, Gamescope, frame generation), built
//     into Steam launch options you can copy.
//  4. The tools on this computer as status tiles.
// Library and tools are read from the system (Games service); starting a
// game and every setting are simulated.
Scroller {
    id: page
    maxWidth: 1400
    readonly property bool wide: bodyWidth >= 980
    readonly property var games: Games.steam
    readonly property var last: games.length ? games[0] : null
    property var chosen: last
    property string source: "all"
    property bool expanded: false
    readonly property var shown: source === "steam" ? games : source === "other" ? [] : games
    // Profiles per game id (simulated): { gamemode, mangohud, gamescope, lsfg, mult }
    property var profiles: ({})
    function profileOf(g) { return (g && profiles[g.id]) || { gamemode: true, mangohud: false, gamescope: false, lsfg: false, mult: 2 } }
    function setProfile(g, change) { const p = Object.assign({}, profiles); p[g.id] = Object.assign({}, profileOf(g), change); profiles = p }
    readonly property bool lsfgReady: Games.tools.lsfg === true && Games.lsfgVersion === 2 && Games.losslessDll.length > 0
    function launchOf(g) {
        const pr = profileOf(g), parts = []
        if (pr.gamemode && Games.tools.gamemode) parts.push("gamemoderun")
        if (pr.gamescope && Games.tools.gamescope) parts.push("gamescope", "-f", "--")
        if (pr.lsfg && lsfgReady) parts.push("env", "LSFGVK_ENV=1", "LSFGVK_MULTIPLIER=" + pr.mult, "LSFGVK_DLL_PATH='" + Games.losslessDll + "'")
        if (pr.mangohud && Games.tools.mangohud) parts.push("mangohud")
        parts.push("%command%")
        return parts.join(" ")
    }
    function playedText(g) {
        if (!g || !g.last) return "Noch nicht gespielt"
        const d = Math.floor((Date.now() / 1000 - g.last) / 86400)
        return d <= 0 ? "Heute gespielt" : d === 1 ? "Gestern gespielt" : "Vor " + d + " Tagen gespielt"
    }
    function gb(b) { return b >= 1e9 ? (b / 1e9).toFixed(b >= 1e10 ? 0 : 1) + " GB" : Math.round(b / 1e6) + " MB" }
    // Game mode (simulated): when, and what it switches off.
    property string modePolicy: "fullscreen"
    // SteamGridDB (simulated): where cover art comes from when Steam has none.
    property var sgdb: ({ missing: true, replace: false, steam: true, style: "official", animated: false })
    property var effects: ({ blur: true, anim: true, wallpaper: true, notifs: true, widgets: true, cpu: true })
    function toggleEffect(k) { const e = Object.assign({}, effects); e[k] = !e[k]; effects = e }

    Column {
        width: parent.width
        spacing: 32

        // ---- 1. hero: last played ----
        Rectangle {
            id: hero
            width: parent.width
            height: page.wide ? 320 : 260
            radius: Md.cornerXXL
            color: Md.surfaceContainerHigh
            layer.enabled: true
            layer.effect: RoundMask { radius: hero.radius }
            Image {
                anchors.fill: parent
                source: page.last && page.last.hero ? "file://" + page.last.hero : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 1600
                asynchronous: true
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Md.alpha(Md.scrim, 0.82) }
                    GradientStop { position: 0.6; color: Md.alpha(Md.scrim, 0.25) }
                    GradientStop { position: 1; color: "transparent" }
                }
            }
            Column {
                anchors { left: parent.left; bottom: parent.bottom; margins: 32 }
                width: Math.min(parent.width * 0.6, 560)
                spacing: 14
                Row {
                    spacing: 8
                    Icon { name: "history"; size: 18; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
                    Txt { role: "labelLarge"; text: "Zuletzt gespielt · " + page.playedText(page.last); color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
                }
                Image {
                    visible: !!(page.last && page.last.logo)
                    source: page.last && page.last.logo ? "file://" + page.last.logo : ""
                    width: Math.min(parent.width, 360); height: 110
                    fillMode: Image.PreserveAspectFit
                    horizontalAlignment: Image.AlignLeft
                    sourceSize.height: 220
                    asynchronous: true
                }
                Txt { visible: !(page.last && page.last.logo); role: "displaySmall"; emphasized: true; text: page.last ? page.last.name : "Keine Spiele gefunden"; color: "#FFFFFF"; width: parent.width; wrapMode: Text.WordWrap }
                Row {
                    spacing: 12
                    // Play: a large FAB-like button that morphs when pressed.
                    Interactive {
                        width: playRow.implicitWidth + 48; height: 56
                        restRadius: Md.cornerL; pressedRadius: Md.cornerM
                        color: Md.primary; ink: Md.primaryInk
                        onClicked: page.Window.window.snack(page.last ? page.last.name + " würde jetzt starten (Prototyp)" : "")
                        Row { id: playRow; anchors.centerIn: parent; spacing: 10
                            Icon { name: "play_arrow"; size: 28; filled: true; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                            Txt { role: "titleMedium"; emphasized: true; text: "Spielen"; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter } }
                    }
                    // The profile it starts with.
                    Flow {
                        width: 300
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 6
                        Repeater {
                            model: {
                                const p = page.profileOf(page.last), out = []
                                if (p.gamemode) out.push({ i: "rocket_launch", t: "GameMode" })
                                if (p.mangohud) out.push({ i: "monitoring", t: "MangoHud" })
                                if (p.gamescope) out.push({ i: "fit_screen", t: "Gamescope" })
                                if (p.lsfg) out.push({ i: "animation", t: p.mult + "× Frames" })
                                return out
                            }
                            Rectangle {
                                required property var modelData
                                height: 28; width: hc.implicitWidth + 16; radius: 14
                                color: Md.alpha("#000000", 0.45); border.width: 1; border.color: Md.alpha("#FFFFFF", 0.3)
                                Row { id: hc; anchors.centerIn: parent; spacing: 4
                                    Icon { name: modelData.i; size: 14; filled: true; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
                                    Txt { role: "labelMedium"; text: modelData.t; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter } }
                            }
                        }
                    }
                }
            }
        }

        // ---- 2. game mode ----
        Rectangle {
            width: parent.width
            height: gm.height + 48
            radius: Md.cornerXL
            color: Md.surfaceContainer
            Grid {
                id: gm
                x: 24; y: 24
                width: parent.width - 48
                columns: page.wide ? 2 : 1
                columnSpacing: 32; rowSpacing: 20
                readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width
                Column {
                    width: gm.colW
                    spacing: 16
                    Row {
                        spacing: 12
                        Blob { size: 48; lobes: 8; fill: page.modePolicy === "off" ? Md.surfaceContainerHighest : Md.tertiaryContainer
                            Icon { anchors.centerIn: parent; name: "sports_esports"; filled: true; color: page.modePolicy === "off" ? Md.surfaceVariantInk : Md.tertiaryContainerInk } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { role: "titleLarge"; text: "Spielmodus" }
                            Txt { role: "bodyMedium"; color: Md.surfaceVariantInk
                                text: ({ off: "Aus – alles bleibt, wie es ist", fullscreen: "Schaltet sich ein, sobald ein Spiel im Vollbild läuft", always: "Immer an, auch ohne Spiel" })[page.modePolicy] }
                        }
                    }
                    Segmented {
                        width: parent.width; fill: true
                        options: [{ id: "off", label: "Aus", icon: "block" }, { id: "fullscreen", label: "Bei Vollbild", icon: "fullscreen" }, { id: "always", label: "Immer", icon: "bolt" }]
                        value: page.modePolicy
                        onPicked: id => page.modePolicy = id
                    }
                    Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: Md.surfaceVariantInk
                        text: "Tipp: Super + Umschalt + F11 holt ein Spiel zurück ins Vollbild." }
                }
                Column {
                    width: gm.colW
                    spacing: 12
                    opacity: page.modePolicy === "off" ? 0.45 : 1
                    Behavior on opacity { NumberAnimation { duration: Md.medium2 } }
                    Txt { role: "titleSmall"; text: "Was der Spielmodus tut"; color: Md.primary }
                    Flow {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: [
                                { k: "blur", i: "blur_off", t: "Unschärfe und Schatten aus" },
                                { k: "anim", i: "animation", t: "Fenster-Animationen aus" },
                                { k: "wallpaper", i: "pause_circle", t: "Live-Hintergrund pausieren" },
                                { k: "notifs", i: "notifications_paused", t: "Benachrichtigungen zurückhalten" },
                                { k: "widgets", i: "widgets", t: "Widgets anhalten" },
                                { k: "cpu", i: "speed", t: "Volle Prozessorleistung" }
                            ]
                            Chip {
                                required property var modelData
                                text: modelData.t
                                icon: modelData.i
                                selected: page.effects[modelData.k]
                                onClicked: if (page.modePolicy !== "off") page.toggleEffect(modelData.k)
                            }
                        }
                    }
                }
            }
        }

        // ---- 3. library + start profile ----
        Grid {
            id: lib
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 24
            readonly property real side: page.wide ? 380 : width
            readonly property real main: page.wide ? width - side - columnSpacing : width

            Column {
                width: lib.main
                spacing: 12
                Item {
                    width: parent.width; height: 40
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 12
                        Txt { role: "titleLarge"; text: "Bibliothek"; anchors.verticalCenter: parent.verticalCenter }
                        Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter
                            text: page.games.length + " Spiele · " + page.gb(page.games.reduce((a, g) => a + g.size, 0)) }
                    }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Chip { text: "Alle"; selected: page.source === "all"; onClicked: page.source = "all" }
                        Chip { text: "Steam"; icon: "cloud"; selected: page.source === "steam"; onClicked: page.source = "steam" }
                        Chip { text: "Andere " + Games.apps.length; icon: "apps"; selected: page.source === "other"; onClicked: page.source = "other" }
                        Button { variant: "tonal"; icon: "fullscreen"; text: "Launcher · Super + G"; onClicked: { Proto.screen = "games"; Proto.page = "screens" } }
                    }
                }
                Flow {
                    id: covers
                    width: parent.width
                    spacing: 12
                    readonly property int cols: Math.max(3, Math.floor((width + spacing) / (150 + spacing)))
                    readonly property real cw: (width - spacing * (cols - 1)) / cols
                    Repeater {
                        model: { const all = page.source === "other" ? Games.apps.map(e => ({ id: "app:" + e.id, name: e.name, icon: e.icon, size: 0, last: 0 })) : page.shown; return page.expanded ? all : all.slice(0, covers.cols * 2) }
                        Interactive {
                            id: cv
                            required property var modelData
                            readonly property bool on: page.chosen && page.chosen.id === modelData.id
                            width: covers.cw; height: width * 1.5
                            restRadius: on ? Md.cornerXL : Md.cornerL
                            pressedRadius: Md.cornerM
                            color: Md.surfaceContainerHigh
                            ink: Md.surfaceInk
                            Behavior on restRadius { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                            onClicked: page.chosen = modelData
                            Item {
                                id: art
                                anchors.fill: parent
                                layer.enabled: true
                                layer.effect: RoundMask { radius: cv.radius }
                                Image {
                                    anchors.fill: parent
                                    source: cv.modelData.poster ? "file://" + cv.modelData.poster : ""
                                    fillMode: Image.PreserveAspectCrop
                                    sourceSize.width: 300
                                    asynchronous: true
                                    scale: cv.hovered ? 1.05 : 1
                                    Behavior on scale { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                                }
                                Column {   // no poster: icon and name
                                    visible: !cv.modelData.poster
                                    anchors.centerIn: parent
                                    width: parent.width - 24
                                    spacing: 10
                                    Image { anchors.horizontalCenter: parent.horizontalCenter; width: 56; height: 56; sourceSize: Qt.size(112, 112)
                                        source: cv.modelData.icon ? Quickshell.iconPath(cv.modelData.icon, true) : "" }
                                    Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "titleSmall"; text: cv.modelData.name }
                                }
                                Rectangle {   // hover: when played
                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                    height: 40
                                    opacity: cv.hovered || cv.on ? 1 : 0
                                    Behavior on opacity { NumberAnimation { duration: Md.short4 } }
                                    gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: Md.alpha(Md.scrim, 0.85) } }
                                    Txt { x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; role: "labelSmall"; color: "#FFFFFF"; text: page.playedText(cv.modelData) }
                                }
                            }
                            Rectangle {   // selection ring
                                anchors.fill: parent
                                radius: cv.radius
                                color: "transparent"
                                border.width: cv.on ? 3 : 0
                                border.color: Md.primary
                            }
                        }
                    }
                }
                Button {
                    visible: !page.expanded && page.shown.length > covers.cols * 2
                    anchors.horizontalCenter: parent.horizontalCenter
                    variant: "tonal"; icon: "expand_more"
                    text: "Alle " + page.shown.length + " Spiele anzeigen"
                    onClicked: page.expanded = true
                }
            }

            // ---- supporting pane: the chosen game's start profile ----
            Card {
                width: lib.side
                height: prof.height + 48
                variant: "low"
                radius: Md.cornerXL
                Column {
                    id: prof
                    x: 24; y: 24
                    width: parent.width - 48
                    spacing: 16
                    Row {
                        spacing: 14
                        Rectangle {
                            width: 64; height: 96; radius: Md.cornerS
                            color: Md.surfaceContainerHighest
                            layer.enabled: true
                            layer.effect: RoundMask { radius: Md.cornerS }
                            Image { anchors.fill: parent; source: page.chosen && page.chosen.poster ? "file://" + page.chosen.poster : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 128; asynchronous: true }
                        }
                        Column {
                            width: prof.width - 78
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { width: parent.width; role: "titleLarge"; text: page.chosen ? page.chosen.name : "Kein Spiel gewählt"; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                            Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; text: page.chosen ? page.playedText(page.chosen) + (page.chosen.size ? " · " + page.gb(page.chosen.size) : "") : "" }
                        }
                    }
                    Txt { role: "titleSmall"; text: "Startprofil"; color: Md.primary }
                    Column {
                        width: parent.width
                        spacing: 2
                        Repeater {
                            model: [
                                { k: "gamemode", i: "rocket_launch", t: "GameMode", s: "Volle Prozessorleistung", ok: Games.tools.gamemode },
                                { k: "mangohud", i: "monitoring", t: "MangoHud", s: "FPS und Temperaturen im Spiel", ok: Games.tools.mangohud },
                                { k: "gamescope", i: "fit_screen", t: "Gamescope", s: "Eigene Auflösung, Bildraten-Grenze", ok: Games.tools.gamescope },
                                { k: "lsfg", i: "animation", t: "Bildgenerierung", s: page.lsfgReady ? "Lossless Scaling (LSFG-VK 2)" : "LSFG-VK 2 fehlt", ok: page.lsfgReady }
                            ]
                            ListItem {
                                required property var modelData
                                required property int index
                                width: prof.width
                                first: index === 0; last: index === 3
                                color: Md.surfaceContainerHigh
                                icon: modelData.i; accent: index; lobes: [8, 4, 5, 9][index]
                                headline: modelData.t; supporting: modelData.ok ? modelData.s : "Nicht installiert"
                                toggle: true
                                checked: page.profileOf(page.chosen)[modelData.k] && modelData.ok
                                enabled: !!page.chosen && modelData.ok
                                onClicked: if (page.chosen && modelData.ok) page.setProfile(page.chosen, { [modelData.k]: !page.profileOf(page.chosen)[modelData.k] })
                            }
                        }
                    }
                    Segmented {
                        visible: page.profileOf(page.chosen).lsfg
                        width: parent.width; fill: true
                        options: [2, 3, 4].map(m => ({ id: m, label: m + "× Bilder" }))
                        value: page.profileOf(page.chosen).mult
                        onPicked: id => page.setProfile(page.chosen, { mult: id })
                    }
                    // The resulting Steam launch options, ready to copy.
                    Rectangle {
                        width: parent.width
                        height: opt.implicitHeight + 24
                        radius: Md.cornerM
                        color: Md.surfaceContainerLowest
                        border.width: 1; border.color: Md.outlineVariant
                        Text {
                            id: opt
                            x: 12; y: 12
                            width: parent.width - 24 - 40
                            text: page.launchOf(page.chosen)
                            wrapMode: Text.WrapAnywhere
                            font.family: "monospace"; font.pixelSize: 12
                            color: Md.surfaceInk
                        }
                        IconButton { anchors { right: parent.right; top: parent.top; margins: 4 } icon: "content_copy"; tip: "Kopieren"
                            onClicked: { Quickshell.clipboardText = page.launchOf(page.chosen); page.Window.window.snack("Startoptionen kopiert – in Steam unter Eigenschaften → Startoptionen einfügen") } }
                    }
                }
            }
        }

        // ---- cover art: Steam, your own, SteamGridDB ----
        Column {
            width: parent.width
            spacing: 12
            Item {
                width: parent.width; height: 40
                Txt { x: 4; anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: "Bilder · SteamGridDB" }
                Button { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; variant: "text"; icon: "imagesmode"; text: "Bilder wählen ansehen"
                    onClicked: { Proto.gameArt = true; Proto.screen = "games"; Proto.page = "screens" } }
            }
            ListGroup {
                width: parent.width
                ListItem { icon: "key"; accent: 3; lobes: 6; headline: "API-Schlüssel"
                    supporting: "Kostenlos auf steamgriddb.com › Profil › Einstellungen › API. Wird im Schlüsselbund gespeichert, nie in der Konfiguration."
                    value: "Nicht eingerichtet"; chevron: true
                    onClicked: page.Window.window.snack("Eingabe des Schlüssels (im Prototyp nicht verbunden)") }
                ListItem { icon: "add_photo_alternate"; accent: 1; lobes: 9; headline: "Fehlende Bilder holen"
                    supporting: "Für Spiele ohne Cover – vor allem die außerhalb von Steam"; toggle: true; checked: page.sgdb.missing
                    onClicked: page.sgdb = Object.assign({}, page.sgdb, { missing: !page.sgdb.missing }) }
                ListItem { icon: "swap_horiz"; accent: 2; lobes: 5; headline: "Auch Steam-Bilder ersetzen"
                    supporting: "Sonst nur, wenn du ein Bild selbst wählst"; toggle: true; checked: page.sgdb.replace
                    onClicked: page.sgdb = Object.assign({}, page.sgdb, { replace: !page.sgdb.replace }) }
                ListItem { icon: "sync_alt"; accent: 4; lobes: 7; headline: "In Steam übernehmen"
                    supporting: "Gewählte Bilder landen in Steams grid-Ordner, Steam zeigt dann dieselben"; toggle: true; checked: page.sgdb.steam
                    onClicked: page.sgdb = Object.assign({}, page.sgdb, { steam: !page.sgdb.steam }) }
            }
            Flow {
                width: parent.width; spacing: 8
                Txt { role: "labelLarge"; text: "Bevorzugt:"; height: 32; verticalAlignment: Text.AlignVCenter; rightPadding: 4 }
                Repeater {
                    model: [{ id: "official", l: "Offiziell" }, { id: "alternate", l: "Alternativ" }, { id: "material", l: "Material" }, { id: "white_logo", l: "Weißes Logo" }, { id: "no_logo", l: "Ohne Logo" }]
                    Chip { required property var modelData; text: modelData.l; selected: page.sgdb.style === modelData.id
                        onClicked: page.sgdb = Object.assign({}, page.sgdb, { style: modelData.id }) }
                }
                Chip { icon: "animation"; text: "Animierte"; selected: page.sgdb.animated; onClicked: page.sgdb = Object.assign({}, page.sgdb, { animated: !page.sgdb.animated }) }
                Chip { icon: "visibility_off"; text: "Ohne NSFW"; selected: true }
            }
        }

        // ---- 4. tools ----
        Column {
            width: parent.width
            spacing: 12
            Txt { x: 4; role: "titleMedium"; text: "Werkzeuge auf diesem PC" }
            Grid {
                id: tools
                width: parent.width
                columns: page.wide ? 4 : 2
                spacing: 8
                Repeater {
                    model: [
                        { k: "gamemode", i: "rocket_launch", t: "GameMode", s: "Prozessor auf voller Leistung" },
                        { k: "mangohud", i: "monitoring", t: "MangoHud", s: "Leistungsanzeige im Spiel" },
                        { k: "gamescope", i: "fit_screen", t: "Gamescope", s: "Kompositor für Spiele" },
                        { k: "lsfg", i: "animation", t: "LSFG-VK " + (Games.lsfgVersion || ""), s: page.lsfgReady ? "Lossless Scaling gefunden" : "Lossless Scaling fehlt" }
                    ]
                    Rectangle {
                        id: tt
                        required property var modelData
                        required property int index
                        readonly property bool ok: modelData.k === "lsfg" ? page.lsfgReady : Games.tools[modelData.k] === true
                        width: (tools.width - tools.spacing * (tools.columns - 1)) / tools.columns
                        height: 120
                        radius: Md.cornerL
                        color: tt.ok ? Md.surfaceContainer : Md.errorContainer
                        Blob { x: 16; y: 16; size: 40; lobes: [8, 4, 5, 9][tt.index]; fill: tt.ok ? Md.accent(tt.index) : Md.error
                            Icon { anchors.centerIn: parent; name: tt.modelData.i; size: 20; filled: true; color: tt.ok ? Md.accentInk(tt.index) : Md.errorInk } }
                        Icon { anchors { right: parent.right; top: parent.top; margins: 16 } name: tt.ok ? "check_circle" : "error"; size: 20; filled: true; color: tt.ok ? Md.primary : Md.error }
                        Column {
                            x: 16; anchors.bottom: parent.bottom; anchors.bottomMargin: 14
                            Txt { role: "titleSmall"; text: tt.modelData.t; color: tt.ok ? Md.surfaceInk : Md.errorContainerInk }
                            Txt { role: "bodySmall"; text: tt.ok ? tt.modelData.s : "Nicht installiert"; color: tt.ok ? Md.surfaceVariantInk : Md.errorContainerInk }
                        }
                    }
                }
            }
        }
    }
}
