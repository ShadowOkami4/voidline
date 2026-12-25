import QtQuick
import qs.widgets

// Stream Deck. The deck itself is the page: its 15 keys as they light up,
// in pages (Start, Spielen, Aufnehmen) that switch on their own when the
// game mode or a recording starts. Click a key, set it on the right.
// StreamController stays the app that drives the deck; Voidline brings its
// own actions (launcher, screenshot, recording, sound, do not disturb) and
// OBS scenes. Prototype: the layout is a suggestion, nothing is written.
Scroller {
    id: page
    maxWidth: 1400
    readonly property bool wide: bodyWidth >= 1000

    // What a key can do, grouped.
    readonly property var groups: [
        { id: "voidline", label: "Voidline", icon: "auto_awesome", items: [
            { i: "apps", t: "Starter", c: 0 }, { i: "screenshot_region", t: "Bereich", c: 3 }, { i: "screenshot_monitor", t: "Bildschirm", c: 3 },
            { i: "colorize", t: "Farbe", c: 4 }, { i: "do_not_disturb_on", t: "Ruhe", c: 5 }, { i: "terminal", t: "Terminal", c: 2 }, { i: "lock", t: "Sperren", c: 1 },
            { i: "sports_esports", t: "Spielmodus", c: 2 }] },
        { id: "media", label: "Ton & Medien", icon: "music_note", items: [
            { i: "play_pause", t: "Pause", c: 1 }, { i: "skip_next", t: "Weiter", c: 1 }, { i: "volume_down", t: "Leiser", c: 0 }, { i: "volume_up", t: "Lauter", c: 0 },
            { i: "volume_off", t: "Stumm", c: 0 }, { i: "mic_off", t: "Mikro", c: 5 }] },
        { id: "record", label: "Aufnahme & OBS", icon: "videocam", items: [
            { i: "radio_button_checked", t: "Aufnahme", c: -1 }, { i: "pause_circle", t: "Pause", c: -1 }, { i: "desktop_windows", t: "Szene Desktop", c: 3 },
            { i: "sports_esports", t: "Szene Spiel", c: 2 }, { i: "bookmark_add", t: "Marke", c: 4 }] },
        { id: "pages", label: "Seiten", icon: "auto_stories", items: [
            { i: "home", t: "Start", c: 0, page: "start" }, { i: "sports_esports", t: "Spielen", c: 2, page: "play" }, { i: "videocam", t: "Aufnehmen", c: -1, page: "rec" }] }
    ]
    function find(i, t) { for (const g of groups) for (const it of g.items) if (it.i === i && it.t === t) return it; return null }
    function k(i, t) { return find(i, t) || { i: i, t: t, c: 0 } }

    // Three pages of 15 keys (5 × 3). null = empty key.
    property var decks: ({
        start: [k("apps", "Starter"), k("screenshot_region", "Bereich"), k("radio_button_checked", "Aufnahme"), k("mic_off", "Mikro"), k("do_not_disturb_on", "Ruhe"),
                k("play_pause", "Pause"), k("skip_next", "Weiter"), k("volume_down", "Leiser"), k("volume_up", "Lauter"), k("volume_off", "Stumm"),
                k("colorize", "Farbe"), k("terminal", "Terminal"), null, k("sports_esports", "Spielen"), k("lock", "Sperren")],
        play: [k("sports_esports", "Spielmodus"), k("screenshot_monitor", "Bildschirm"), k("radio_button_checked", "Aufnahme"), k("mic_off", "Mikro"), k("do_not_disturb_on", "Ruhe"),
               k("volume_down", "Leiser"), k("volume_up", "Lauter"), k("play_pause", "Pause"), k("skip_next", "Weiter"), null,
               null, null, null, null, k("home", "Start")],
        rec: [k("radio_button_checked", "Aufnahme"), k("pause_circle", "Pause"), k("bookmark_add", "Marke"), k("mic_off", "Mikro"), k("volume_off", "Stumm"),
              k("desktop_windows", "Szene Desktop"), k("sports_esports", "Szene Spiel"), null, null, null,
              null, null, null, null, k("home", "Start")]
    })
    readonly property var pageList: [{ id: "start", label: "Start", icon: "home" }, { id: "play", label: "Spielen", icon: "sports_esports" }, { id: "rec", label: "Aufnehmen", icon: "videocam" }]
    property string deckPage: "start"
    property int chosen: 2
    readonly property var keys: decks[deckPage]
    readonly property var key: keys[chosen]
    property string group: "voidline"
    property real brightness: 0.7
    function keyColor(c) { return c < 0 ? Md.errorContainer : Md.accent(c) }
    function keyInk(c) { return c < 0 ? Md.errorContainerInk : Md.accentInk(c) }
    function setKey(it) {
        const d = Object.assign({}, decks)
        const list = d[deckPage].slice(); list[chosen] = it; d[deckPage] = list
        decks = d
    }

    component Key: Item {
        id: kk
        property var it: null
        property bool on: false
        property real size: 96
        width: size; height: size
        Rectangle {
            id: face
            anchors.fill: parent
            radius: kk.size * 0.2
            color: kk.it ? page.keyColor(kk.it.c) : "#101012"
            opacity: kk.it ? 0.55 + 0.45 * page.brightness : 1
            border.width: kk.on ? 4 : 0; border.color: Md.primary
            Column {
                visible: !!kk.it
                anchors.centerIn: parent
                spacing: 2
                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: kk.it ? kk.it.i : "circle"; size: kk.size * 0.38; filled: true; color: kk.it ? page.keyInk(kk.it.c) : "white" }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; width: kk.size - 10; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                    role: "labelSmall"; font.pixelSize: Math.max(9, kk.size * 0.12); text: kk.it ? kk.it.t : ""; color: kk.it ? page.keyInk(kk.it.c) : "white" }
            }
            Icon { visible: !kk.it; anchors.centerIn: parent; name: "add"; size: kk.size * 0.3; color: "#5a5a60" }
        }
        scale: kk.on ? 1.06 : 1
        Behavior on scale { NumberAnimation { duration: Md.medium2; easing.type: Easing.OutBack } }
    }

    Column {
        width: parent.width
        spacing: 28

        Hero {
            width: parent.width
            icon: "grid_view"; label: "Stream Deck MK.2"
            big: "15 Tasten, drei Seiten"
            text: "Verbunden über USB. StreamController steuert das Deck und startet beim Anmelden; Voidline bringt seine Aktionen und OBS-Szenen mit."
            sideWidth: 0.42; slotHeight: 150
            Row {
                anchors.centerIn: parent
                spacing: 10
                Repeater {
                    model: [{ i: "usb", t: "USB", s: "verbunden" }, { i: "play_circle", t: "StreamController", s: "läuft" }, { i: "auto_stories", t: "3 Seiten", s: "wechseln selbst" }]
                    Rectangle {
                        required property var modelData
                        width: 128; height: 128; radius: Md.cornerXL
                        color: Md.alpha(Md.primaryContainerInk, 0.10)
                        Column { anchors.centerIn: parent; spacing: 6
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: parent.parent.modelData.i; size: 30; filled: true; color: Md.primaryContainerInk }
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleSmall"; text: parent.parent.modelData.t; color: Md.primaryContainerInk }
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelSmall"; text: parent.parent.modelData.s; color: Md.primaryContainerInk; opacity: 0.8 } }
                    }
                }
            }
        }

        Grid {
            id: top
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 24
            readonly property real side: page.wide ? 400 : width

            // ---- the deck ----
            Column {
                width: page.wide ? top.width - top.side - top.columnSpacing : top.width
                spacing: 14
                Row {
                    spacing: 8
                    Repeater {
                        model: page.pageList
                        Chip { required property var modelData; text: modelData.label; icon: modelData.icon; selected: page.deckPage === modelData.id
                            onClicked: { page.deckPage = modelData.id; page.chosen = 0 } }
                    }
                    Chip { text: "Seite"; icon: "add" }
                }
                Rectangle {   // the device
                    id: deck
                    width: parent.width
                    height: width * 0.62
                    radius: Md.cornerXXL
                    color: "#1b1b1f"
                    border.width: 1; border.color: Md.alpha("#ffffff", 0.06)
                    Rectangle {   // the inner well
                        anchors.centerIn: parent
                        width: keyGrid.width + 40; height: keyGrid.height + 40
                        radius: Md.cornerXL
                        color: "#0c0c0e"
                        Grid {
                            id: keyGrid
                            anchors.centerIn: parent
                            columns: 5; spacing: Math.round(deck.width * 0.022)
                            readonly property real ks: (deck.width * 0.78 - spacing * 4) / 5
                            Repeater {
                                model: 15
                                Key {
                                    required property int index
                                    size: keyGrid.ks
                                    it: page.keys[index]
                                    on: page.chosen === index
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.chosen = parent.index }
                                }
                            }
                        }
                    }
                    Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 } role: "labelSmall"; color: "#6a6a70"; text: "STREAM DECK" ; font.letterSpacing: 3 }
                }
                Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: Md.surfaceVariantInk
                    text: "Rot heißt: nimmt auf. Tasten in Farben deines Farbschemas; die Helligkeit unten wirkt auch hier." }
            }

            // ---- the chosen key ----
            Card {
                width: top.side
                height: page.wide ? Math.max(ed.height + 48, deck.height + 52) : ed.height + 48
                variant: "low"
                Column {
                    id: ed
                    x: 24; y: 24; width: parent.width - 48
                    spacing: 16
                    Row {
                        spacing: 16
                        Key { it: page.key; size: 84 }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { role: "labelLarge"; color: Md.surfaceVariantInk; text: "Taste " + (page.chosen + 1) + " · " + page.pageList.find(p => p.id === page.deckPage).label }
                            Txt { role: "headlineSmall"; emphasized: true; text: page.key ? page.key.t : "Leer" }
                            Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: page.key ? (page.key.page ? "Wechselt die Seite" : "Drücken: ausführen") : "Wähle unten, was sie tut" }
                        }
                    }
                    Flow {
                        width: parent.width; spacing: 8
                        Repeater {
                            model: page.groups
                            Chip { required property var modelData; text: modelData.label; icon: modelData.icon; selected: page.group === modelData.id; onClicked: page.group = modelData.id }
                        }
                    }
                    Grid {
                        id: acts
                        width: parent.width
                        columns: 4; spacing: 8
                        Repeater {
                            model: page.groups.find(g => g.id === page.group).items
                            Interactive {
                                id: ac
                                required property var modelData
                                readonly property bool on: !!page.key && page.key.i === modelData.i && page.key.t === modelData.t
                                width: (acts.width - 24) / 4; height: 76
                                restRadius: on ? Md.cornerL : Md.cornerM; pressedRadius: Md.cornerS
                                color: on ? Md.secondaryContainer : Md.surfaceContainerHigh
                                onClicked: page.setKey(modelData)
                                Column { anchors.centerIn: parent; spacing: 4
                                    Rectangle { anchors.horizontalCenter: parent.horizontalCenter; width: 32; height: 32; radius: 9; color: page.keyColor(ac.modelData.c)
                                        Icon { anchors.centerIn: parent; name: ac.modelData.i; size: 18; filled: true; color: page.keyInk(ac.modelData.c) } }
                                    Txt { anchors.horizontalCenter: parent.horizontalCenter; width: ac.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                        role: "labelSmall"; text: ac.modelData.t; color: ac.on ? Md.secondaryContainerInk : Md.surfaceInk } }
                            }
                        }
                    }
                    ListGroup {
                        width: parent.width
                        ListItem { color: Md.surfaceContainerHigh; icon: "touch_long"; accent: 3; lobes: 6; headline: "Gedrückt halten"; supporting: "Zweite Aktion"; value: "Keine"; chevron: true }
                        ListItem { color: Md.surfaceContainerHigh; icon: "title"; accent: 1; lobes: 4; headline: "Beschriftung"; value: page.key ? page.key.t : "–"; chevron: true }
                    }
                    Row {
                        spacing: 8
                        Button { variant: "tonal"; icon: "content_copy"; text: "Befehl kopieren"; enabled: !!page.key
                            onClicked: page.Window.window.snack("Befehl für StreamController kopiert") }
                        Button { variant: "text"; icon: "delete"; text: "Leeren"; enabled: !!page.key; onClicked: page.setKey(null) }
                    }
                }
            }
        }

        // ---- switch pages by themselves ----
        Column {
            width: parent.width
            spacing: 8
            Section { title: "Seiten wechseln von selbst" }
            ListGroup {
                width: parent.width
                ListItem { icon: "sports_esports"; accent: 2; lobes: 5; headline: "Spielmodus an → Seite „Spielen“"; supporting: "Zurück zu „Start“, wenn das Spiel endet"; toggle: true; checked: true }
                ListItem { icon: "radio_button_checked"; accent: 5; lobes: 9; headline: "Aufnahme läuft → Seite „Aufnehmen“"; supporting: "Bildschirmaufnahme oder OBS"; toggle: true; checked: true }
                ListItem { icon: "lock"; accent: 1; lobes: 4; headline: "Gesperrt → Deck dunkel"; supporting: "Keine Taste wirkt, bis du entsperrst"; toggle: true; checked: true }
            }
        }

        // ---- the device ----
        Column {
            width: parent.width
            spacing: 8
            Section { title: "Gerät" }
            Rectangle {
                width: parent.width; height: 88
                radius: Md.cornerXL; color: Md.surfaceContainer
                Row {
                    x: 20; anchors.verticalCenter: parent.verticalCenter
                    spacing: 16
                    Icon { name: "brightness_6"; filled: true; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
                    Txt { role: "titleMedium"; text: "Helligkeit"; anchors.verticalCenter: parent.verticalCenter; width: 110 }
                    Slider { width: page.bodyWidth - 220; anchors.verticalCenter: parent.verticalCenter; value: page.brightness; onMoved: v => page.brightness = v }
                }
            }
            ListGroup {
                width: parent.width
                ListItem { icon: "bedtime"; accent: 3; lobes: 8; headline: "Bildschirmschoner"; supporting: "Tasten dimmen nach"; value: "15 Min"; chevron: true }
                ListItem { icon: "play_circle"; accent: 0; lobes: 6; headline: "StreamController beim Anmelden starten"; toggle: true; checked: true }
                ListItem { icon: "open_in_new"; accent: 4; lobes: 4; headline: "StreamController öffnen"; supporting: "Für Plugins, Ordner und eigene Bilder"; chevron: true }
                ListItem { icon: "verified_user"; accent: 2; lobes: 9; headline: "USB-Zugriff"; supporting: "StreamController erreicht das Deck"; value: "In Ordnung" }
            }
        }
    }
}
