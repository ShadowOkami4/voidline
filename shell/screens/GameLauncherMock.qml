import Quickshell
import QtQuick
import qs.services
import qs.widgets

// Spiele-Launcher (new, Super + G): the game library full screen on the
// screen with the mouse, made for the sofa as much as for the desk. The
// game in focus fills the background with its hero art; its logo, when it
// was played and the start profile (the one from Settings > Spiele) sit on
// the left with a large "Spielen". The library runs along the bottom as a
// carousel: the game in focus is the large item. Arrows or a controller
// move, Enter or A starts, Esc or B closes. Library and art are read from
// the system (Games service); starting a game is simulated.
Item {
    id: g
    width: 1920; height: 1200

    property string tab: "recent"
    readonly property var steam: Games.steam
    readonly property var others: Games.apps.map(e => ({ id: "app:" + e.id, name: e.name, icon: e.icon, poster: "", hero: "", logo: "", size: 0, last: 0, other: true }))
    readonly property var list: tab === "steam" ? steam : tab === "other" ? others : tab === "recent" ? steam.filter(x => x.last > 0).concat(steam.filter(x => !x.last)).slice(0, 12) : steam.concat(others)
    property int focusAt: 0
    readonly property var cur: list.length ? list[Math.min(focusAt, list.length - 1)] : null
    function playedText(x) {
        if (!x || !x.last) return Proto.t("Noch nicht gespielt")
        const d = Math.floor((Date.now() / 1000 - x.last) / 86400)
        return d <= 0 ? Proto.t("Heute gespielt") : d === 1 ? Proto.t("Gestern gespielt") : Proto.t("Vor ") + d + Proto.t(" Tagen gespielt")
    }
    function gb(b) { return b >= 1e9 ? (b / 1e9).toFixed(b >= 1e10 ? 0 : 1) + " GB" : b > 0 ? Math.round(b / 1e6) + " MB" : "" }
    property var now: new Date()
    Timer { interval: 30000; running: true; repeat: true; onTriggered: g.now = new Date() }

    // ---- background: the game in focus ----
    Rectangle { anchors.fill: parent; color: Md.surfaceContainerLowest }
    Image {
        id: hero
        width: parent.width; height: Math.round(width / 3.097)
        source: g.cur && g.cur.hero ? "file://" + g.cur.hero : g.cur && g.cur.poster ? "file://" + g.cur.poster : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1920
        asynchronous: true
        opacity: status === Image.Ready ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Md.long2 } }
    }
    Rectangle {   // darker to the left, where the text is
        width: parent.width; height: Math.round(width / 3.097)
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Md.alpha(Md.surfaceContainerLowest, 0.92) }
            GradientStop { position: 0.45; color: Md.alpha(Md.surfaceContainerLowest, 0.55) }
            GradientStop { position: 1; color: Md.alpha(Md.surfaceContainerLowest, 0.1) }
        }
    }
    Rectangle {   // and into the floor of the carousel
        y: 280; width: parent.width; height: 344
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: Md.surfaceContainerLowest }
        }
    }

    // ---- top: title, tabs, status ----
    Row {
        x: 72; y: 44
        spacing: 16
        Blob { size: 56; lobes: 9; fill: Md.primaryContainer; anchors.verticalCenter: parent.verticalCenter
            Icon { anchors.centerIn: parent; name: "sports_esports"; size: 30; filled: true; color: Md.primaryContainerInk } }
        Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineMedium"; text: Proto.t("Spiele"); rightPadding: 20 }
        Repeater {
            model: [{ id: "recent", label: Proto.t("Zuletzt"), icon: "history" }, { id: "all", label: Proto.t("Alle"), n: g.steam.length + g.others.length },
                    { id: "steam", label: "Steam", n: g.steam.length }, { id: "other", label: Proto.t("Andere"), n: g.others.length }]
            Interactive {
                id: tb
                required property var modelData
                readonly property bool on: g.tab === modelData.id
                visible: modelData.n !== 0
                anchors.verticalCenter: parent.verticalCenter
                width: tbRow.implicitWidth + 40; height: 52
                restRadius: on ? Md.cornerL : 26; pressedRadius: Md.cornerM
                color: on ? Md.secondaryContainer : Md.alpha(Md.surfaceContainerHigh, 0.7)
                onClicked: { g.tab = modelData.id; g.focusAt = 0 }
                Row {
                    id: tbRow
                    anchors.centerIn: parent
                    spacing: 10
                    Icon { visible: !!tb.modelData.icon; anchors.verticalCenter: parent.verticalCenter; name: tb.modelData.icon || ""; size: 22; color: tb.on ? Md.secondaryContainerInk : Md.surfaceInk }
                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: tb.modelData.label; color: tb.on ? Md.secondaryContainerInk : Md.surfaceInk }
                    Txt { visible: tb.modelData.n !== undefined; anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: String(tb.modelData.n); color: tb.on ? Md.secondaryContainerInk : Md.surfaceVariantInk; opacity: 0.7 }
                }
            }
        }
    }
    Row {
        anchors { right: parent.right; rightMargin: 72 }
        y: 44; height: 56
        spacing: 14
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: gm.implicitWidth + 32; height: 52; radius: 26
            color: Md.alpha(Md.tertiaryContainer, 0.9)
            Row { id: gm; anchors.centerIn: parent; spacing: 10
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "bolt"; filled: true; size: 22; color: Md.tertiaryContainerInk }
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: Md.tertiaryContainerInk; text: Proto.t("Spielmodus startet mit dem Spiel") } }
        }
        Interactive {
            anchors.verticalCenter: parent.verticalCenter
            width: 52; height: 52; restRadius: 26; pressedRadius: Md.cornerM
            color: Md.alpha(Md.surfaceContainerHigh, 0.8)
            Icon { anchors.centerIn: parent; name: "search"; size: 26 }
        }
        Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineSmall"; text: Qt.formatTime(g.now, "HH:mm"); leftPadding: 8; rightPadding: 8 }
        Interactive {
            anchors.verticalCenter: parent.verticalCenter
            width: 52; height: 52; restRadius: 26; pressedRadius: Md.cornerM
            color: Md.alpha(Md.surfaceContainerHigh, 0.8)
            Icon { anchors.centerIn: parent; name: "close"; size: 26 }
        }
    }

    // ---- the game in focus ----
    Column {
        x: 120; y: 150
        width: 820
        spacing: 22
        Rectangle {
            width: tag.implicitWidth + 28; height: 36; radius: 18
            color: Md.alpha(Md.surfaceContainerHighest, 0.85)
            Txt { id: tag; anchors.centerIn: parent; role: "labelLarge"; color: Md.surfaceVariantInk
                text: !g.cur ? "" : g.cur.other ? Proto.t("Aus deinen Apps") : g.focusAt === 0 && g.tab === "recent" && g.cur.last ? Proto.t("Weiterspielen") : "Steam" }
        }
        Item {
            width: parent.width; height: 170
            Image {
                id: logo
                anchors.left: parent.left; anchors.bottom: parent.bottom
                width: Math.min(640, parent.width); height: parent.height
                source: g.cur && g.cur.logo ? "file://" + g.cur.logo : ""
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                verticalAlignment: Image.AlignBottom
                sourceSize.width: 1280
                asynchronous: true
            }
            Txt {
                visible: logo.status !== Image.Ready
                anchors.bottom: parent.bottom
                width: parent.width
                wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                font.pixelSize: 88; font.weight: Font.Bold; lineHeight: 0.95
                text: g.cur ? g.cur.name : Proto.t("Keine Spiele gefunden")
            }
        }
        Txt {
            role: "titleLarge"; color: Md.surfaceVariantInk
            text: !g.cur ? "" : [g.playedText(g.cur), g.gb(g.cur.size), g.cur.other ? "" : "Steam"].filter(x => x).join("  ·  ")
        }
        // the start profile, as set in Settings > Spiele
        Row {
            spacing: 10
            Repeater {
                model: [{ i: "sports_esports", t: "GameMode", on: true }, { i: "monitoring", t: "MangoHud", on: true }, { i: "fit_screen", t: "Gamescope", on: false }, { i: "auto_awesome", t: Proto.t("Bildgenerierung 2×"), on: true }]
                Rectangle {
                    required property var modelData
                    height: 44; radius: 22
                    width: pr.implicitWidth + 32
                    color: modelData.on ? Md.alpha(Md.secondaryContainer, 0.95) : "transparent"
                    border.width: modelData.on ? 0 : 2; border.color: Md.alpha(Md.outline, 0.8)
                    Row { id: pr; anchors.centerIn: parent; spacing: 8
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: modelData.on ? modelData.i : "block"; size: 20; color: modelData.on ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: modelData.t; color: modelData.on ? Md.secondaryContainerInk : Md.surfaceVariantInk } }
                }
            }
        }
        Item { width: 1; height: 6 }
        Row {
            spacing: 14
            Interactive {   // the main action
                width: playRow.implicitWidth + 72; height: 84
                restRadius: 42; pressedRadius: Md.cornerL
                color: Md.primary; ink: Md.primaryInk
                Row { id: playRow; anchors.centerIn: parent; spacing: 14
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "play_arrow"; filled: true; size: 40; color: Md.primaryInk }
                    Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 30; font.weight: Font.DemiBold; color: Md.primaryInk; text: Proto.t("Spielen") } }
            }
            Interactive {
                width: tuneRow.implicitWidth + 56; height: 84
                restRadius: 42; pressedRadius: Md.cornerL
                color: Md.alpha(Md.secondaryContainer, 0.95)
                Row { id: tuneRow; anchors.centerIn: parent; spacing: 12
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "tune"; size: 30; color: Md.secondaryContainerInk }
                    Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 24; font.weight: Font.Medium; color: Md.secondaryContainerInk; text: Proto.t("Startprofil") } }
            }
            Repeater {
                model: ["favorite", "folder_open", "imagesmode"]
                Interactive {
                    required property string modelData
                    width: 84; height: 84; restRadius: 42; pressedRadius: Md.cornerL
                    color: Md.alpha(Md.surfaceContainerHighest, 0.85)
                    Icon { anchors.centerIn: parent; name: modelData; size: 32 }
                }
            }
        }
    }

    // ---- the library: a carousel, the game in focus as the large item ----
    Txt { x: 120; y: 690; role: "titleLarge"; text: ({ recent: Proto.t("Zuletzt gespielt"), all: Proto.t("Alle Spiele"), steam: "Steam", other: Proto.t("Aus deinen Apps") })[g.tab] }
    Txt { anchors.right: parent.right; anchors.rightMargin: 120; y: 694; role: "titleMedium"; color: Md.surfaceVariantInk
        text: g.list.length ? (Math.min(g.focusAt, g.list.length - 1) + 1) + Proto.t(" von ") + g.list.length : "" }
    Item {
        id: lane
        x: 0; y: 744; width: parent.width; height: 384
        clip: true
        readonly property real small: 184
        readonly property real big: 252
        readonly property real gap: 18
        Row {
            id: strip
            spacing: lane.gap
            height: parent.height
            x: 120 - g.focusAt * (lane.small + lane.gap)
            Behavior on x { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate } }
            Repeater {
                model: g.list
                Interactive {
                    id: cv
                    required property var modelData
                    required property int index
                    readonly property bool on: index === g.focusAt
                    width: on ? lane.big : lane.small
                    height: width * 1.5   // Steam's library capsule, 600 × 900
                    anchors.bottom: parent.bottom
                    restRadius: on ? Md.cornerXXL : Md.cornerXL
                    pressedRadius: Md.cornerL
                    color: Md.surfaceContainerHigh
                    opacity: index < g.focusAt ? 0.35 : 1
                    Behavior on width { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate } }
                    Behavior on restRadius { NumberAnimation { duration: Md.medium4 } }
                    Behavior on opacity { NumberAnimation { duration: Md.medium4 } }
                    onClicked: g.focusAt = index
                    Item {
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: RoundMask { radius: cv.radius }
                        Image {
                            anchors.fill: parent
                            source: cv.modelData.poster ? "file://" + cv.modelData.poster : ""
                            fillMode: Image.PreserveAspectCrop
                            sourceSize.width: 400
                            asynchronous: true
                        }
                        Column {
                            visible: !cv.modelData.poster
                            anchors.centerIn: parent
                            width: parent.width - 32
                            spacing: 14
                            Image { anchors.horizontalCenter: parent.horizontalCenter; width: 72; height: 72; sourceSize: Qt.size(144, 144)
                                source: cv.modelData.icon ? Quickshell.iconPath(cv.modelData.icon, true) : "" }
                            Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "titleMedium"; text: cv.modelData.name }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -8
                        radius: cv.radius + 8
                        color: "transparent"
                        border.width: cv.on ? 5 : 0
                        border.color: Md.primary
                    }
                }
            }
        }
    }

    // ---- what the buttons do ----
    Row {
        x: 120; y: 1136
        spacing: 28
        Repeater {
            model: [{ k: "A", t: Proto.t("Spielen") }, { k: "X", t: Proto.t("Startprofil") }, { k: "Y", t: Proto.t("Suchen") }, { k: "B", t: Proto.t("Schließen") }, { k: "LB RB", t: Proto.t("Reiter") }]
            Row {
                required property var modelData
                spacing: 10
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(36, kk.implicitWidth + 18); height: 36; radius: 18
                    color: Md.surfaceContainerHighest
                    Txt { id: kk; anchors.centerIn: parent; role: "labelLarge"; text: modelData.k }
                }
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: Md.surfaceVariantInk; text: modelData.t }
            }
        }
    }
    Txt {
        anchors.right: parent.right; anchors.rightMargin: 120; y: 1142
        role: "titleSmall"; color: Md.surfaceVariantInk
        text: Proto.t("← → wählen  ·  Enter spielen  ·  Tab Reiter  ·  Esc schließen")
    }

    // ---- choosing art (the picture button): Steam, your own, SteamGridDB ----
    // Order a picture is taken in: your choice (kept in Steam's grid folder,
    // so Steam shows the same) > Steam's own > SteamGridDB for what is
    // missing. Without a key the SteamGridDB slots say how to get one.
    property string artKind: "cover"
    Rectangle { anchors.fill: parent; color: Md.scrim; opacity: Proto.gameArt ? 0.55 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: Md.medium4 } } }
    Rectangle {
        id: art
        visible: Proto.gameArt
        x: 120; y: 300
        width: parent.width - 240; height: 840
        radius: 44
        color: Md.surfaceContainerLow
        readonly property var kinds: ({
            cover: { w: 200, h: 300, label: "Cover", src: g.cur ? g.cur.poster : "", size: "600 × 900" },
            hero: { w: 520, h: 168, label: Proto.t("Hintergrund"), src: g.cur ? g.cur.hero : "", size: "3840 × 1240" },
            logo: { w: 320, h: 170, label: "Logo", src: g.cur ? g.cur.logo : "", size: Proto.t("frei, transparent") },
            icon: { w: 160, h: 160, label: Proto.t("Symbol"), src: "", size: "256 × 256" }
        })
        readonly property var k: kinds[g.artKind]
        Row {
            x: 40; y: 36
            spacing: 16
            Blob { size: 56; lobes: 6; fill: Md.secondaryContainer; anchors.verticalCenter: parent.verticalCenter
                Icon { anchors.centerIn: parent; name: "imagesmode"; size: 28; color: Md.secondaryContainerInk } }
            Column { anchors.verticalCenter: parent.verticalCenter
                Txt { role: "headlineSmall"; text: Proto.t("Bilder für ") + (g.cur ? g.cur.name : "") }
                Txt { role: "bodyLarge"; color: Md.surfaceVariantInk; text: Proto.t("Steam, deine eigenen oder aus der Community von SteamGridDB") } }
        }
        Segmented {
            anchors.right: parent.right; anchors.rightMargin: 40; y: 44
            value: g.artKind
            options: [{ id: "cover", label: "Cover", icon: "crop_portrait" }, { id: "hero", label: Proto.t("Hintergrund"), icon: "panorama" }, { id: "logo", label: "Logo", icon: "title" }, { id: "icon", label: Proto.t("Symbol"), icon: "apps" }]
            onPicked: id => g.artKind = id
        }
        Flow {
            x: 40; y: 128; width: parent.width - 80
            spacing: 8
            Chip { text: Proto.t("Alle Stile"); selected: true }
            Chip { text: Proto.t("Offiziell") }
            Chip { text: Proto.t("Alternativ") }
            Chip { text: "Material" }
            Chip { text: Proto.t("Ohne Logo") }
            Chip { icon: "animation"; text: Proto.t("Animiert") }
            Chip { icon: "visibility_off"; text: Proto.t("Ohne NSFW"); selected: true }
        }
        Flow {
            id: opts
            x: 40; y: 196; width: parent.width - 80 - 460
            spacing: 20
            // what Steam has
            Column {
                spacing: 10
                Item {
                    width: art.k.w; height: art.k.h
                    Rectangle { anchors.fill: parent; anchors.margins: -8; radius: Md.cornerXL + 8; color: "transparent"; border.width: 5; border.color: Md.primary }
                    Rectangle {
                        anchors.fill: parent; radius: Md.cornerXL; color: Md.surfaceContainerHigh
                        layer.enabled: true; layer.effect: RoundMask { radius: Md.cornerXL }
                        Image { anchors.fill: parent; source: art.k.src ? "file://" + art.k.src : ""; fillMode: g.artKind === "logo" ? Image.PreserveAspectFit : Image.PreserveAspectCrop; sourceSize.width: 1200; asynchronous: true }
                        Icon { visible: !art.k.src; anchors.centerIn: parent; name: "image_not_supported"; size: 40; color: Md.surfaceVariantInk }
                    }
                }
                Row { spacing: 6
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 18; color: Md.primary }
                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: art.k.src ? "Steam" : Proto.t("Steam hat keins") } }
            }
            // SteamGridDB: not set up yet
            Repeater {
                model: g.artKind === "icon" ? 4 : g.artKind === "cover" ? 3 : 2
                Column {
                    spacing: 10
                    Rectangle {
                        width: art.k.w; height: art.k.h
                        radius: Md.cornerXL
                        color: Md.surfaceContainer
                        Canvas {   // dashed outline: an empty slot
                            anchors.fill: parent
                            onPaint: {
                                const c = getContext("2d"); c.reset(); c.setLineDash([10, 8]); c.lineWidth = 2
                                c.strokeStyle = Md.outline; c.beginPath(); c.roundedRect(1, 1, width - 2, height - 2, 28, 28); c.stroke()
                            }
                        }
                        Icon { anchors.centerIn: parent; name: "cloud_download"; size: 36; color: Md.surfaceVariantInk; opacity: 0.7 }
                    }
                    Txt { role: "titleSmall"; color: Md.surfaceVariantInk; text: "SteamGridDB" }
                }
            }
            // your own file
            Column {
                spacing: 10
                Rectangle {
                    width: art.k.w; height: art.k.h
                    radius: Md.cornerXL
                    color: Md.surfaceContainerHigh
                    Column { anchors.centerIn: parent; spacing: 8
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "upload_file"; size: 36; color: Md.primary }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; color: Md.primary; text: Proto.t("Eigene Datei") } }
                }
                Txt { role: "titleSmall"; color: Md.surfaceVariantInk; text: art.k.size }
            }
        }
        // set up SteamGridDB
        Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 40; y: 196
            width: 420; height: setup.height + 56
            radius: Md.cornerXL
            color: Md.tertiaryContainer
            Column {
                id: setup
                x: 28; y: 28; width: parent.width - 56
                spacing: 14
                Blob { size: 56; lobes: 9; fill: Md.tertiary
                    Icon { anchors.centerIn: parent; name: "key"; size: 28; color: Md.tertiaryInk } }
                Txt { role: "titleLarge"; color: Md.tertiaryContainerInk; text: Proto.t("SteamGridDB einrichten") }
                Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.tertiaryContainerInk
                    text: Proto.t("Ein kostenloser API-Schlüssel (steamgriddb.com › Profil › Einstellungen › API) bringt hier Cover, Hintergründe, Logos und Symbole aus der Community – auch für Spiele außerhalb von Steam.") }
                Button { variant: "filled"; icon: "settings"; text: Proto.t("In Einstellungen › Spiele") }
            }
        }
        Txt {
            x: 40; anchors.bottom: parent.bottom; anchors.bottomMargin: 48
            width: parent.width - 560; wrapMode: Text.WordWrap
            role: "bodyMedium"; color: Md.surfaceVariantInk
            text: Proto.t("Gewählte Bilder kommen in Steams eigenen grid-Ordner – Steam zeigt dann dieselben.")
        }
        Row {
            anchors { right: parent.right; rightMargin: 40; bottom: parent.bottom; bottomMargin: 36 }
            spacing: 10
            Button { variant: "text"; text: Proto.t("Auf Steam zurücksetzen"); size: "medium" }
            Button { variant: "filled"; icon: "check"; text: Proto.t("Übernehmen"); size: "medium" }
        }
    }
}
