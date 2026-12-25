import Quickshell
import QtQuick
import qs.core
import qs.services
import qs.widgets

// Home: search first (it finds single settings, not only pages), three
// ways in as large coloured cards, then a few settings right here.
Scroller {
    id: page
    function focusSearch() { search.input.forceActiveFocus(); search.input.selectAll() }
    function query(text) { search.text = text; search.input.forceActiveFocus() }
    readonly property bool wide: bodyWidth >= 720

    readonly property var index: [
        { label: "Monitore anordnen", sub: "Displays · ziehen, einrasten, ausrichten", icon: "monitor", accent: 3, page: "displays", words: "monitor bildschirm display anordnen anordnung position verschieben layout" },
        { label: "Hauptbildschirm", sub: "Displays · " + (Proto.monitors.find(m => m.primary)?.name ?? ""), icon: "star", accent: 3, page: "displays", words: "haupt primär primary bildschirm monitor" },
        { label: "Skalierung", sub: "Displays · Text und Fenster größer", icon: "zoom_in", accent: 3, page: "displays", words: "skalierung zoom größe scale dpi" },
        { label: "Bildschirm drehen", sub: "Displays · quer oder hochkant", icon: "screen_rotation", accent: 3, page: "displays", words: "drehen ausrichtung hochkant quer portrait rotation" },
        { label: "Style wechseln", sub: "Styles · Voidline, Windows oder macOS", icon: "dashboard_customize", accent: 1, page: "styles", words: "style stil layout windows macos voidline taskleiste dock leiste" },
        { label: "Taskleiste als Pill-Gruppen", sub: "Styles · Windows: links, mittig, rechts", icon: "view_week", accent: 1, page: "styles", words: "pill pills gruppen taskleiste windows insel", act: () => { Proto.style = "windows"; Proto.setVariant("windows", "pills") } },
        { label: "Farbintensität", sub: "Styles · " + Proto.intensityName(Proto.intensity), icon: "contrast", accent: 2, page: "styles", words: "farbe farben intensität kräftig dezent sättigung bunt" },
        { label: "Dunkles Design", sub: Proto.dark ? "An" : "Aus", icon: "dark_mode", accent: 4, page: "", words: "dunkel hell dark light modus design", act: () => Proto.dark = !Proto.dark },
        { label: "Systeminformationen", sub: "Info · Prozessor, Grafik, Speicher", icon: "info", accent: 5, page: "about", words: "info system version prozessor cpu grafik gpu ram speicher kernel über" },
        { label: "Nach Updates suchen", sub: "Info · Voidline " + Proto.version + " " + Proto.codename, icon: "system_update", accent: 5, page: "about", words: "update aktualisieren version neu" },
        { label: "Hintergrundbild", sub: "Hintergrund & Farben · Bilder, Live, Wallpaper Engine", icon: "wallpaper", accent: 2, page: "colours", words: "hintergrund wallpaper bild live engine video" },
        { label: "Farbschema", sub: "Hintergrund & Farben · aus dem Hintergrund oder eigene Farbe", icon: "palette", accent: 2, page: "colours", words: "farbe farben akzent schema tonal lebendig neutral" },
        { label: "Sperren nach", sub: "Energie & Sperre · " + Proto.minutesName(Proto.lockAfter), icon: "lock", accent: 4, page: "power", words: "sperren sperre lock bildschirm aus ruhezustand zeit akku energie" },
        { label: "Spielmodus", sub: "Spiele · bei Vollbild automatisch", icon: "sports_esports", accent: 3, page: "games", words: "spiel spiele game gaming spielmodus vollbild steam" },
        { label: "Startoptionen für Steam", sub: "Spiele · MangoHud, GameMode, Gamescope, Bildgenerierung", icon: "rocket_launch", accent: 3, page: "games", words: "startoptionen launch steam mangohud gamemode gamescope lsfg lossless fps" },
        { label: "Bluetooth", sub: "Geräte · Kopfhörer, Mäuse, Controller", icon: "bluetooth", accent: 0, page: "devices", words: "bluetooth kopfhörer koppeln headset maus controller" },
        { label: "Handy verbinden", sub: "Geräte · KDE Connect", icon: "smartphone", accent: 0, page: "devices", words: "handy telefon phone smartphone kde connect sms" },
        { label: "Drucker und Scanner", sub: "Geräte · hinzufügen, drucken", icon: "print", accent: 0, page: "devices", words: "drucker drucken scanner scannen cups" },
        { label: "Laufwerke und Speicherplatz", sub: "Geräte · frei, USB-Sticks", icon: "hard_drive", accent: 0, page: "devices", words: "laufwerk festplatte speicher platz usb stick auswerfen" },
        { label: "Zeichentablett", sub: "Geräte", icon: "stylus", accent: 0, page: "tablet", words: "tablett zeichentablett stift wacom gaomon huion druck express tasten stiftdisplay" },
        { label: "Stream Deck", sub: "Geräte", icon: "grid_view", accent: 2, page: "streamdeck", words: "stream deck elgato tasten streamcontroller makro obs" },
        { label: "Netzwerk", sub: "WLAN und LAN", icon: "wifi", accent: 2, page: "network", words: "netzwerk wlan wifi internet lan vpn hotspot dns proxy" },
        { label: "Lautstärke und Ausgabe", sub: "Ton · Kopfhörer, Lautsprecher, Mikrofon", icon: "volume_up", accent: 5, page: "sound", words: "ton laut lautstärke audio kopfhörer lautsprecher mikrofon" },
        { label: "Fensterabstand und Ecken", sub: "Fenster & Leiste", icon: "select_window", accent: 1, page: "windows", words: "fenster abstand gaps ecken rundung rahmen unschärfe blur schatten animation hyprland niri" },
        { label: "Uhr in der Leiste", sub: "Fenster & Leiste · Position und Aufbau", icon: "schedule", accent: 1, page: "windows", words: "uhr leiste bar position arbeitsflächen workspaces oberfläche größe" },
        { label: "Apps installieren", sub: "Apps · finden, installieren, aktualisieren", icon: "download", accent: 2, page: "apps", words: "installieren install app programm software update aktualisieren flatpak pacman" },
        { label: "Standard-Apps", sub: "Apps · Browser, Dateien, Terminal", icon: "star", accent: 2, page: "apps", words: "standard default browser dateien terminal öffnen mit" },
        { label: "Startmenü bearbeiten", sub: "Apps · umbenennen, ausblenden", icon: "list_alt", accent: 2, page: "apps", words: "startmenü menü eintrag umbenennen ausblenden symbol" },
        { label: "Autostart", sub: "Apps · beim Anmelden starten", icon: "rocket_launch", accent: 2, page: "apps", words: "autostart start anmelden hintergrund" },
        { label: "Bitte nicht stören", sub: "Benachrichtigungen", icon: "do_not_disturb_on", accent: 4, page: "notifications", words: "benachrichtigung nicht stören dnd popup still nacht" },
        { label: "Tastenkürzel", sub: "Tastatur & Maus", icon: "keyboard", accent: 3, page: "input", words: "tastenkürzel kürzel shortcut hotkey taste tastatur" },
        { label: "Tastaturlayout", sub: "Tastatur & Maus · Deutsch", icon: "language", accent: 3, page: "input", words: "layout tastatur qwertz sprache" },
        { label: "Maus und Zeiger", sub: "Tastatur & Maus · Tempo, Scrollen", icon: "mouse", accent: 3, page: "input", words: "maus zeiger tempo scrollen touchpad gesten" },
        { label: "Textgröße", sub: "Barrierefreiheit · Sehen", icon: "format_size", accent: 4, page: "access", words: "text größe schrift groß barrierefreiheit kontrast lupe farbfilter bildschirmleser" },
        { label: "Passwort ändern", sub: "Konto & Zeit", icon: "password", accent: 5, page: "account", words: "passwort konto benutzer user schlüsselbund" },
        { label: "Zeitzone und Uhrzeit", sub: "Konto & Zeit", icon: "public", accent: 5, page: "account", words: "zeit uhrzeit datum zeitzone 24 stunden sekunden weltuhr wecker kalender wetter" },
        { label: "Sprache", sub: "Konto & Zeit · Deutsch", icon: "translate", accent: 5, page: "account", words: "sprache language region format" }
    ]
    readonly property var hits: {
        const q = search.text.trim().toLowerCase()
        if (!q) return []
        const parts = q.split(/\s+/)
        return index.map(e => {
            const hay = (e.label + " " + e.words).toLowerCase()
            if (!parts.every(p => hay.includes(p))) return null
            return { e: e, s: e.label.toLowerCase().startsWith(q) ? 0 : e.label.toLowerCase().includes(q) ? 1 : 2 }
        }).filter(x => x).sort((a, b) => a.s - b.s).map(x => x.e)
    }
    function open(e) { if (e.act) e.act(); if (e.page) Proto.page = e.page }

    readonly property string greeting: ({ 0: "Gute Nacht", 1: "Guten Morgen", 2: "Guten Tag", 3: "Guten Abend" })[[0,0,0,0,0,1,1,1,1,1,1,2,2,2,2,2,2,2,3,3,3,3,3,0][new Date().getHours()]]
    // Every area with what is set there now, so the overview already answers
    // most "how is it set?" questions without opening anything.
    readonly property var areas: [
        { id: "styles", icon: "dashboard_customize", title: "Styles", now: Proto.styleNames[Proto.style] + " · " + ({ small: "Klein", normal: "Normal", big: "Groß", taskbar: "Taskleiste", pills: "Pill-Gruppen", dock: "Dock", hidden: "Dock aus" })[Proto.variantOf(Proto.style)], accent: 1, lobes: 8 },
        { id: "colours", icon: "palette", title: "Hintergrund & Farben", now: Proto.wallpaperName + " · " + Proto.schemeStyles.find(s => s.id === Proto.schemeStyle).label, accent: 2, lobes: 5, swatch: true },
        { id: "windows", icon: "select_window", title: "Fenster & Leiste", now: "Teilen · Sanfte Bewegung", accent: 1, lobes: 4 },
        { id: "widgets", icon: "widgets", title: "Widgets", now: "3 auf dem Desktop, 3 in der Leiste", accent: 0, lobes: 4 },
        { id: "network", icon: "lan", title: "Netzwerk", now: "Kabel verbunden", accent: 2, lobes: 4 },
        { id: "devices", icon: "devices_other", title: "Geräte", now: "ULT WEAR · Maus fast leer", accent: 0, lobes: 9 },
        { id: "sound", icon: "volume_up", title: "Ton", now: "ULT WEAR · 100 %", accent: 5, lobes: 9 },
        { id: "displays", icon: "monitor", title: "Displays", now: Proto.monitors.length + " Bildschirme · " + (Proto.monitors.find(m => m.primary)?.name ?? ""), accent: 3, lobes: 0 },
        { id: "apps", icon: "apps", title: "Apps", now: "12 Updates bereit", accent: 2, lobes: 8 },
        { id: "games", icon: "sports_esports", title: "Spiele", now: Games.steam.length + " Spiele · Spielmodus bei Vollbild", accent: 3, lobes: 9 },
        { id: "notifications", icon: "notifications", title: "Benachrichtigungen", now: "Popups an · nachts still", accent: 4, lobes: 5 },
        { id: "input", icon: "keyboard", title: "Tastatur & Maus", now: "Deutsch · 12 Tastenkürzel", accent: 3, lobes: 8 },
        { id: "access", icon: "accessibility_new", title: "Barrierefreiheit", now: "Nichts an", accent: 1, lobes: 5 },
        { id: "power", icon: "bolt", title: "Energie & Sperre", now: ({ saver: "Sparen", balanced: "Ausgewogen", performance: "Leistung" })[Proto.powerMode] + " · Sperren " + (Proto.lockAfter ? "nach " + Proto.minutesName(Proto.lockAfter) : "nie"), accent: 4, lobes: 8 },
        { id: "account", icon: "person", title: "Konto & Zeit", now: (Quickshell.env("USER") || "") + " · Europa/Berlin", accent: 5, lobes: 4 },
        { id: "about", icon: "info", title: "Info", now: "Voidline " + Proto.version + " · ✦ " + Proto.codename, accent: 5, lobes: 0 }
    ]
    // Suggestions come from the current state; dismissed ones stay gone.
    property var dismissed: []
    readonly property var tips: [
        { id: "screen", icon: "desktop_access_disabled", title: "Bildschirm geht nie aus", text: "Ohne Zeitlimit bleibt der Monitor an, wenn du weg bist.", action: "Zeiten festlegen", go: "power", show: Proto.screenOffAfter === 0, accent: 4 },
        { id: "colours", icon: "palette", title: "Farben aus deinem Hintergrund", text: Proto.wallColors.length + " Schemata gefunden. Probier eins aus.", action: "Ansehen", go: "colours", show: Proto.wallColors.length > 1, accent: 2 },
        { id: "displays", icon: "monitor", title: Proto.monitors.length + " Bildschirme erkannt", text: "Ziehe sie so, wie sie auf deinem Tisch stehen.", action: "Anordnen", go: "displays", show: Proto.monitors.length > 1, accent: 3 }
    ].filter(t => t.show && !dismissed.includes(t.id))

    Column {
        width: parent.width
        spacing: 32

        // ---- hero: your wallpaper, the greeting and search on it ----
        Rectangle {
            id: hero
            width: parent.width
            height: page.wide ? 280 : 240
            radius: Md.cornerXXL
            color: Md.primaryContainer
            layer.enabled: true
            layer.effect: RoundMask { radius: hero.radius }
            Image {
                anchors.fill: parent
                source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""
                sourceSize.width: 1400
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: Md.alpha(Md.scrim, 0.15) }
                    GradientStop { position: 1; color: Md.alpha(Md.scrim, 0.7) }
                }
            }
            Column {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 28 }
                spacing: 20
                Column {
                    Txt { role: "displayMedium"; emphasized: true; text: page.greeting; color: "#FFFFFF" }
                    Txt { role: "titleMedium"; text: "Was möchtest du einstellen?"; color: "#FFFFFF"; opacity: 0.85 }
                }
                SearchBar {
                    id: search
                    width: Math.min(parent.width, 720)
                    placeholder: "Suchen, z. B. Monitor, Pill, Sperren, Farbe"
                    onAccepted: if (page.hits.length) page.open(page.hits[0])
                    onDown: if (results.count) results.itemAt(0).forceActiveFocus()
                }
            }
        }

        ListGroup {
            width: parent.width
            visible: search.text !== ""
            title: page.hits.length ? page.hits.length + " Treffer · Enter öffnet den ersten" : "Nichts gefunden"
            Repeater {
                id: results
                model: page.hits
                ListItem {
                    required property var modelData
                    required property int index
                    icon: modelData.icon; accent: modelData.accent; lobes: 4
                    headline: modelData.label; supporting: modelData.sub
                    toggle: modelData.label === "Dunkles Design"; checked: Proto.dark
                    chevron: !toggle
                    onClicked: page.open(modelData)
                    Keys.onUpPressed: index === 0 ? search.input.forceActiveFocus() : results.itemAt(index - 1).forceActiveFocus()
                    Keys.onDownPressed: if (index < results.count - 1) results.itemAt(index + 1).forceActiveFocus()
                }
            }
        }

        // ---- suggestions ----
        Column {
            visible: search.text === "" && page.tips.length > 0
            width: parent.width
            spacing: 12
            Txt { x: 4; role: "titleMedium"; text: "Vorschläge für dich" }
            Flow {
                id: tipFlow
                width: parent.width
                spacing: 12
                readonly property int cols: page.wide ? Math.min(3, page.tips.length) : 1
                Repeater {
                    model: page.tips
                    Rectangle {
                        id: tc
                        required property var modelData
                        required property int index
                        width: (tipFlow.width - tipFlow.spacing * (tipFlow.cols - 1)) / tipFlow.cols
                        height: 196
                        radius: Md.cornerXL
                        color: index === 0 ? Md.tertiaryContainer : Md.surfaceContainerHigh
                        readonly property color ink: index === 0 ? Md.tertiaryContainerInk : Md.surfaceInk
                        Blob { x: 20; y: 20; size: 44; lobes: [8, 5, 4][tc.index % 3]; fill: tc.index === 0 ? Md.tertiary : Md.accent(tc.modelData.accent)
                            Icon { anchors.centerIn: parent; name: tc.modelData.icon; size: 22; filled: true; color: tc.index === 0 ? Md.tertiaryInk : Md.accentInk(tc.modelData.accent) } }
                        IconButton { anchors { right: parent.right; top: parent.top; margins: 12 } icon: "close"; tip: "Ausblenden"; content: tc.ink
                            onClicked: page.dismissed = page.dismissed.concat([tc.modelData.id]) }
                        Column {
                            x: 20; y: 72
                            width: parent.width - 40
                            Txt { width: parent.width; role: "titleMedium"; emphasized: true; text: tc.modelData.title; color: tc.ink; elide: Text.ElideRight }
                            Txt { width: parent.width; role: "bodyMedium"; text: tc.modelData.text; color: tc.ink; opacity: 0.85; wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight }
                        }
                        Button { anchors { left: parent.left; bottom: parent.bottom; leftMargin: 20; bottomMargin: 16 } variant: tc.index === 0 ? "filled" : "tonal"; text: tc.modelData.action
                            onClicked: Proto.page = tc.modelData.go }
                    }
                }
            }
        }

        // ---- every area with its current state ----
        Column {
            visible: search.text === ""
            width: parent.width
            spacing: 12
            Txt { x: 4; role: "titleMedium"; text: "Alle Bereiche" }
            Grid {
                id: areaGrid
                width: parent.width
                columns: page.bodyWidth >= 1100 ? 4 : page.bodyWidth >= 640 ? 2 : 1
                spacing: 8
                Repeater {
                    id: areaRep
                    model: page.areas
                    Interactive {
                        id: at
                        required property var modelData
                        required property int index
                        readonly property int col: index % areaGrid.columns
                        readonly property int row: Math.floor(index / areaGrid.columns)
                        readonly property int rows: Math.ceil(page.areas.length / areaGrid.columns)
                        width: (areaGrid.width - areaGrid.spacing * (areaGrid.columns - 1)) / areaGrid.columns
                        height: 88
                        // Outer corners of the whole grid round large, inner ones small.
                        restRadius: Md.cornerS
                        pressedRadius: Md.cornerS
                        topLeftRadius: hovered ? Md.cornerXL : (row === 0 && col === 0 ? Md.cornerXL : Md.cornerS)
                        topRightRadius: hovered ? Md.cornerXL : (row === 0 && col === areaGrid.columns - 1 ? Md.cornerXL : Md.cornerS)
                        bottomLeftRadius: hovered ? Md.cornerXL : (row === rows - 1 && col === 0 ? Md.cornerXL : Md.cornerS)
                        bottomRightRadius: hovered ? Md.cornerXL : ((row === rows - 1 && col === areaGrid.columns - 1) || index === page.areas.length - 1 ? Md.cornerXL : Md.cornerS)
                        Behavior on topLeftRadius { NumberAnimation { duration: Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                        Behavior on topRightRadius { NumberAnimation { duration: Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                        Behavior on bottomLeftRadius { NumberAnimation { duration: Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                        Behavior on bottomRightRadius { NumberAnimation { duration: Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                        color: Md.surfaceContainer
                        ink: Md.surfaceInk
                        onClicked: Proto.page = modelData.id
                        Keys.onRightPressed: if (index < page.areas.length - 1) areaRep.itemAt(index + 1).forceActiveFocus()
                        Keys.onLeftPressed: if (index > 0) areaRep.itemAt(index - 1).forceActiveFocus()
                        Keys.onDownPressed: if (index + areaGrid.columns < page.areas.length) areaRep.itemAt(index + areaGrid.columns).forceActiveFocus()
                        Keys.onUpPressed: if (index - areaGrid.columns >= 0) areaRep.itemAt(index - areaGrid.columns).forceActiveFocus()
                        Blob { x: 20; anchors.verticalCenter: parent.verticalCenter; size: 48; lobes: at.modelData.lobes; fill: Md.accent(at.modelData.accent)
                            Icon { anchors.centerIn: parent; name: at.modelData.icon; size: 24; filled: true; color: Md.accentInk(at.modelData.accent) } }
                        Column {
                            x: 84
                            width: parent.width - 84 - 48
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { width: parent.width; role: "titleMedium"; text: at.modelData.title; elide: Text.ElideRight }
                            Row {
                                width: parent.width
                                spacing: 6
                                Row {   // colour areas show the scheme itself
                                    visible: !!at.modelData.swatch
                                    spacing: -4
                                    anchors.verticalCenter: parent.verticalCenter
                                    Repeater { model: [Md.primary, Md.secondary, Md.tertiary]
                                        Rectangle { required property color modelData; width: 14; height: 14; radius: 7; color: modelData; border.width: 2; border.color: Md.surfaceContainer } }
                                }
                                Txt { width: parent.width - 40; role: "bodyMedium"; color: Md.surfaceVariantInk; text: at.modelData.now; elide: Text.ElideRight }
                            }
                        }
                        Icon { anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter; name: "chevron_right"; color: Md.surfaceVariantInk
                            opacity: at.hovered ? 1 : 0.5 }
                    }
                }
            }
        }
    }
}
