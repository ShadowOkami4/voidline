import QtQuick

// Willkommen, Sperrbildschirm, Anmeldung: the screens around the desktop,
// each at full size (1920 x 1200) scaled into the page, with what drives it.
Scroller {
    id: page
    maxWidth: 1600
    // the intro's clock: plays on its own, or frozen by IPC (Proto.introT)
    property real playT: 0
    readonly property real t: Proto.introT >= 0 ? Proto.introT : playT
    NumberAnimation on playT { id: play; from: 0; to: 6.2; duration: 6200; running: Proto.screen === "welcome" && Proto.introT < 0 }
    function replay() { play.restart() }
    function skip() { play.stop(); playT = 6.2 }
    // Every screen around the desktop, grouped as they are met.
    readonly property var groups: [
        { label: "Start und Sperre", items: [
            { id: "welcome", label: "Willkommen", icon: "waving_hand", file: "WelcomeMock.qml",
              text: "Beim ersten Start: das Logo-Intro aus dem Showcase, in QML nachgebaut. Danach rückt das Logo nach oben und die vier Fragen von heute kommen darunter – Layout, dunkles Design, Größe, die wichtigsten Tasten. Jede Taste oder ein Klick überspringt das Intro." },
            { id: "lock", label: "Sperrbildschirm", icon: "lock", file: "LockMock.qml",
              text: "Der Sperrbildschirm mit den Widgets aus der Widget-Seite. Das Passwortfeld ist hier nur ein Bild – im Prototyp wird nichts eingegeben." },
            { id: "login", label: "Anmeldung (SDDM)", icon: "login", file: "LoginMock.qml",
              text: "Der Anmeldebildschirm für SDDM. Er kann die Dateien der Shell nicht benutzen: Farben kommen nur aus accent= in theme.conf, Formen und Bewegung stecken im Theme selbst." } ] },
        { label: "Neu", items: [
            { id: "games", label: "Spiele", keys: "Super + G", icon: "sports_esports", file: "GameLauncherMock.qml",
              text: "Super + G öffnet die Spiele bildschirmfüllend auf dem Bildschirm mit der Maus. Das Spiel im Fokus füllt den Hintergrund, links Logo, wann zuletzt gespielt und das Startprofil aus Einstellungen › Spiele; unten die Bibliothek als Karussell. Pfeile oder Controller wählen, Enter oder A startet, Esc oder B schließt. Klick auf ein Cover holt es nach vorn. Cover im Steam-Format 2:3, Hintergrund im Hero-Format. Der Bild-Knopf öffnet die Bildauswahl: Steam, eigene Datei oder SteamGridDB (mit eigenem API-Schlüssel, auch für Spiele außerhalb von Steam)." },
            { id: "walls", label: "Hintergrund", keys: "Super + W", icon: "wallpaper", file: "WallPickerMock.qml",
              text: "Super + W legt eine Leiste über den unteren Rand, der Desktop bleibt sichtbar und zeigt den gewählten Hintergrund sofort. Oben rechts die Bildschirme in ihrer Anordnung: einer, mehrere oder alle. Rechts die Farben aus dem Bild. Klick auf ein Bild probiert es aus; erst Übernehmen ändert etwas. Der Reiter Workshop sucht im Steam Workshop von Wallpaper Engine: deine Abos von der Platte, Suche mit Steam-Web-API-Schlüssel, Abonnieren über Steam, nur Inhalte für Jedermann." } ] },
        { label: "Hinweise und Dialoge", items: [
            { id: "hints", label: "Benachrichtigungen & OSD", icon: "notifications", file: "HintsMock.qml",
              text: "Benachrichtigungen oben rechts als Stapel, gruppiert nach App, Antworten direkt in der Karte. Lautstärke, Helligkeit und Schalter (Mikrofon, Feststelltaste) als eine Pille unten in der Mitte. Der Hinweis nach dem Neuladen der Shell bleibt eine kleine Leiste unten links und landet nicht im Verlauf." },
            { id: "dialogs", label: "Dialoge", icon: "dialogs", file: "DialogsMock.qml",
              text: "Die drei Fragen des Systems im selben Aufbau: Form-Symbol, Frage, das Nötigste, zwei Knöpfe. Passwortabfrage (polkit), Öffnen mit, Bluetooth koppeln. Das Passwortfeld ist nur ein Bild." },
            { id: "share", label: "Bildschirm teilen", icon: "screen_share", file: "ShareMock.qml",
              text: "Wenn eine App den Bildschirm will: Bildschirme in ihrer echten Anordnung, Fenster als Vorschau, oder ein Bereich. Mit Ton und Mauszeiger als Schalter." } ] },
        { label: "Fenster und Panels", items: [
            { id: "switcher", label: "Fensterwechsler", keys: "Super + Tab", icon: "tab", file: "SwitcherMock.qml",
              text: "Alle Fenster aller Arbeitsflächen als Vorschau, nach Arbeitsfläche gruppiert. Tippen filtert, Entf schließt, eine Zahl schickt das Fenster auf diese Arbeitsfläche." },
            { id: "menus", label: "Menüs", icon: "menu_open", file: "MenusMock.qml",
              text: "Die kleinen Menüs am Rand: Fenster anordnen (Super + Z), Arbeitsfläche (Rechtsklick auf einen Punkt), das Menü eines Tray-Symbols und das WLAN-Menü der Schnelleinstellungen." },
            { id: "panels", label: "Kalender, Ablage, Emoji", icon: "calendar_month", file: "PanelsMock.qml",
              text: "Die Panels der Leiste: Kalender mit Terminen (Klick auf die Uhr), Zwischenablage (Super + Shift + V) und Emoji (Super + .). Alle drei mit Suchfeld oben und großen Zielen." },
            { id: "keys", label: "Tasten & Tastatur", keys: "Super + H", icon: "keyboard", file: "KeysMock.qml",
              text: "Die Tastenübersicht (Super + H) nach Themen in Karten, Tasten als Kappen. Darunter die Bildschirmtastatur: sie nimmt nie den Fokus, Fenster rücken für sie nach oben." } ] }
    ]
    readonly property var all: groups.reduce((a, gr) => a.concat(gr.items), [])
    readonly property var cur: all.find(x => x.id === Proto.screen) || all[0]

    Column {
        width: parent.width
        spacing: 24

        Rectangle {
            id: frame
            width: parent.width
            height: width * 10 / 16
            radius: Md.cornerXL
            color: "#08070c"
            layer.enabled: true
            layer.effect: RoundMask { radius: Md.cornerXL }
            Loader {
                id: mock
                width: 1920; height: 1200
                scale: frame.width / 1920
                transformOrigin: Item.TopLeft
                source: page.cur.file
                Binding { target: mock.item; property: "t"; value: page.t; when: Proto.screen === "welcome" && mock.status === Loader.Ready }
                Connections {
                    target: Proto.screen === "welcome" ? mock.item : null
                    ignoreUnknownSignals: true
                    function onSkip() { page.skip() }
                    function onReplay() { page.replay() }
                }
            }
        }

        // ---- which screen ----
        Rectangle {
            width: parent.width
            height: pick.height + 40
            radius: Md.cornerXL
            color: Md.surfaceContainerLow
            Column {
                id: pick
                x: 20; y: 20; width: parent.width - 40
                spacing: 14
                Repeater {
                    model: page.groups
                    Row {
                        required property var modelData
                        width: pick.width
                        spacing: 16
                        Txt { width: 190; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: modelData.label }
                        Flow {
                            width: parent.width - 206
                            spacing: 8
                            Repeater {
                                model: modelData.items
                                Chip {
                                    required property var modelData
                                    icon: modelData.icon
                                    text: modelData.label + (modelData.keys ? "  ·  " + modelData.keys : "")
                                    selected: Proto.screen === modelData.id
                                    onClicked: { Proto.introT = -1; Proto.screen = modelData.id; if (modelData.id === "welcome") page.replay() }
                                }
                            }
                        }
                    }
                }
            }
        }
        Row {
            spacing: 16
            visible: Proto.screen === "welcome" || Proto.screen === "login" || Proto.screen === "games" || Proto.screen === "walls"
            Button { visible: Proto.screen === "welcome"; variant: "tonal"; icon: "replay"; text: "Intro abspielen"; onClicked: { Proto.introT = -1; page.replay() } }
            Segmented {
                visible: Proto.screen === "walls"
                options: [{ id: "all", label: "Auswahl" }, { id: "workshop", label: "Workshop" }]
                value: Proto.wallTab === "workshop" ? "workshop" : "all"
                onPicked: id => Proto.wallTab = id
            }
            Segmented {
                visible: Proto.screen === "games"
                options: [{ id: false, label: "Bibliothek" }, { id: true, label: "Bilder wählen (SteamGridDB)" }]
                value: Proto.gameArt
                onPicked: id => Proto.gameArt = id
            }
            Segmented {
                visible: Proto.screen === "login"
                options: [{ id: false, label: "Ruhend" }, { id: true, label: "Anmelden" }]
                value: Proto.loginAsk
                onPicked: id => Proto.loginAsk = id
            }
        }

        // the intro's timeline, to scrub through it
        Row {
            visible: Proto.screen === "welcome"
            width: parent.width; spacing: 16
            Txt { width: 90; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: page.t.toFixed(1) + " s" }
            Slider { width: parent.width - 106; value: Math.min(1, page.t / 6.2); labelOf: v => (v * 6.2).toFixed(1) + " s"
                onMoved: v => { play.stop(); Proto.introT = -1; page.playT = v * 6.2 } }
        }

        Txt {
            width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.surfaceVariantInk
            text: page.cur.text
        }
    }
}
