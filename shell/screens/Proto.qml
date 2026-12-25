pragma Singleton

// The state the gallery pictures read (copied from the Settings prototype,
// prototype/settings-m3/m3/Proto.qml), without anything that runs programs.

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.services

// State of the settings prototype. Nothing is written back to Config: the
// style, variant, intensity and the monitor layout are chosen here only.
Singleton {
    id: p

    // ---- language ----
    // The pictures were drawn in German. Every visible string goes through
    // t(): German as written when the shell runs in German, English from
    // this table otherwise (a string missing here stays German).
    readonly property bool german: Lang.code === "de"
    readonly property var locale: Qt.locale(german ? "de_DE" : "en_GB")
    function t(s) { return german ? s : (en[s] ?? s) }
    readonly property var en: ({
        "78 GB frei": "78 GB free",
        "Termin": "Event",
        "Voidline 0.4.2 „Starlight“": "Voidline 0.4.2 “Starlight”",
        "Keine Termine": "No events",
        "Dateien": "Files",
        "Musik": "Music",
        "Fotos": "Photos",
        "Einstellungen": "Settings",
        "Rechner": "Calculator",
        "Kalender": "Calendar",
        "Karten": "Maps",
        "Uhr": "Clock",
        "Kamera": "Camera",
        "Notizen": "Notes",
        "Apps, Einstellungen, Dateien – oder rechnen": "Apps, settings, files – or do maths",
        "Spiele": "Games",
        "Apps verwalten": "Manage apps",
        "Sperren": "Lock",
        "Ausschalten": "Shut down",
        "Freitag, 18. Dezember": "Friday, 18 December",
        "Verbunden": "Connected",
        "Headset verbunden": "Headset connected",
        "Aus": "Off",
        "Nicht stören": "Do not disturb",
        "Dunkel": "Dark",
        "Nachtlicht": "Night light",
        "Wach bleiben": "Stay awake",
        "Mikrofon": "Microphone",
        "Spielmodus": "Game mode",
        "Farbpipette": "Colour picker",
        "Tastatur": "Keyboard",
        "Lautstärke · Headset": "Volume · Headset",
        "Helligkeit · PD156": "Brightness · PD156",
        "Aufnehmen": "Record",
        "Benachrichtigungen": "Notifications",
        "Alle löschen": "Clear all",
        "Updates bereit": "Updates ready",
        "System · 12 Pakete": "System · 12 packages",
        "5 Min.": "5 min",
        "Download fertig": "Download complete",
        "18 Min.": "18 min",
        "Persönlich": "Home",
        "Dokumente": "Documents",
        "Bilder": "Pictures",
        "Projekte": "Projects",
        "Urlaub.png": "Holiday.png",
        "Suchen": "Search",
        "Bewölkt": "Cloudy",
        "Ablage": "File",
        "Bearbeiten": "Edit",
        "Darstellung": "View",
        "Gehe zu": "Go",
        "Fenster": "Window",
        "Hilfe": "Help",
        "Fr. 18. Dez.  18:42": "Fri 18 Dec  18:42",
        "Administratorrechte nötig": "Administrator rights needed",
        "„Einstellungen“ möchte die Systemzeit ändern.": "“Settings” wants to change the system time.",
        "Benutzer": "User",
        "Passwort": "Password",
        "Geht direkt an die Prüfung des Systems, wird nie gespeichert.": "Goes straight to the system's check, never stored.",
        "Abbrechen": "Cancel",
        "Bestätigen": "Confirm",
        "Öffnen mit": "Open with",
        "Dokument.pdf": "Document.pdf",
        "PDF-Dokument": "PDF document",
        "Keine App für PDF gefunden": "No app found for PDF",
        "Nur diesmal": "Just once",
        "Immer für PDF": "Always for PDF",
        "Öffnen": "Open",
        "Gerät koppeln": "Pair device",
        "Steht auf dem Gerät dieselbe Zahl?": "Does the device show the same number?",
        "Will sich koppeln": "Wants to pair",
        "Stimmt nicht": "Doesn't match",
        "Koppeln": "Pair",
        "Noch nicht gespielt": "Not played yet",
        "Heute gespielt": "Played today",
        "Gestern gespielt": "Played yesterday",
        "Vor ": "Played ",
        " Tagen gespielt": " days ago",
        "Zuletzt": "Recent",
        "Alle": "All",
        "Andere": "Other",
        "Spielmodus startet mit dem Spiel": "Game mode starts with the game",
        "Aus deinen Apps": "From your apps",
        "Weiterspielen": "Continue playing",
        "Keine Spiele gefunden": "No games found",
        "Bildgenerierung 2×": "Frame generation 2×",
        "Spielen": "Play",
        "Startprofil": "Launch profile",
        "Zuletzt gespielt": "Recently played",
        "Alle Spiele": "All games",
        " von ": " of ",
        "Schließen": "Close",
        "Reiter": "Tabs",
        "← → wählen  ·  Enter spielen  ·  Tab Reiter  ·  Esc schließen": "← → choose  ·  Enter play  ·  Tab tabs  ·  Esc close",
        "Hintergrund": "Background",
        "frei, transparent": "free, transparent",
        "Symbol": "Icon",
        "Bilder für ": "Pictures for ",
        "Steam, deine eigenen oder aus der Community von SteamGridDB": "Steam, your own or from the SteamGridDB community",
        "Alle Stile": "All styles",
        "Offiziell": "Official",
        "Alternativ": "Alternate",
        "Ohne Logo": "No logo",
        "Animiert": "Animated",
        "Ohne NSFW": "No NSFW",
        "Steam hat keins": "Steam has none",
        "Eigene Datei": "Own file",
        "SteamGridDB einrichten": "Set up SteamGridDB",
        "Ein kostenloser API-Schlüssel (steamgriddb.com › Profil › Einstellungen › API) bringt hier Cover, Hintergründe, Logos und Symbole aus der Community – auch für Spiele außerhalb von Steam.": "A free API key (steamgriddb.com › Profile › Preferences › API) brings covers, backgrounds, logos and icons from the community here – also for games outside Steam.",
        "In Einstellungen › Spiele": "In Settings › Games",
        "Gewählte Bilder kommen in Steams eigenen grid-Ordner – Steam zeigt dann dieselben.": "Chosen pictures go into Steam's own grid folder – Steam then shows the same.",
        "Auf Steam zurücksetzen": "Reset to Steam",
        "Übernehmen": "Apply",
        "Nachrichten": "Messages",
        "jetzt": "now",
        "Neue Nachricht": "New message",
        "Bist du heute Abend online? Wir wollten um acht anfangen.": "Are you online tonight? We wanted to start at eight.",
        "Antworten …": "Reply …",
        "Als gelesen markieren": "Mark as read",
        "Stumm für 1 Std.": "Mute for 1 hr",
        "vor 2 Min.": "2 min ago",
        "Im Ordner zeigen": "Show in folder",
        "3 Benachrichtigungen": "3 notifications",
        "Weitere Anzeigen (zum Vergleich)": "Other indicators (for comparison)",
        "Mikrofon aus": "Microphone off",
        "Feststelltaste an": "Caps Lock on",
        "Shell neu geladen · 2 Warnungen": "Shell reloaded · 2 warnings",
        "Log ansehen": "View log",
        "Starter": "Launcher",
        "Super Leertaste": "Super Space",
        "Schnelleinstellungen": "Quick settings",
        "Zwischenablage": "Clipboard",
        "Fensterwechsler": "Window switcher",
        "Anordnen": "Arrange",
        "Minimieren": "Minimise",
        "Zurückholen": "Restore",
        "Minimierte zeigen": "Show minimised",
        "Super Strg N": "Super Ctrl N",
        "Vollbild zurück": "Leave fullscreen",
        "Nächster Style": "Next style",
        "Bildschirmfoto": "Screenshot",
        "Druck": "Print",
        "Bereich": "Area",
        "Shift Druck": "Shift Print",
        "Aufnahme": "Recording",
        "Farbe aufnehmen": "Pick colour",
        "Lupe": "Magnifier",
        "Diese Übersicht": "This overview",
        "neu": "new",
        "Tastenkürzel": "Keyboard shortcuts",
        "Was willst du tun?": "What do you want to do?",
        "Leertaste": "Space",
        "Deutsch (QWERTZ)": "German (QWERTZ)",
        "Strg": "Ctrl",
        "Hintergrund läuft weiter": "Wallpaper keeps running",
        "Standbild": "Still picture",
        "3 Benachrichtigungen · Inhalt verborgen": "3 notifications · content hidden",
        "Enter entsperrt · Esc leert das Feld": "Enter unlocks · Esc clears the field",
        "Deutsch": "German",
        "Taste drücken oder klicken": "Press a key or click",
        "Gast": "Guest",
        "Jemand anderes": "Someone else",
        "Arbeit": "Work",
        "Aktives Fenster hierher holen": "Bring active window here",
        "Fenster hier": "Windows here",
        "Fenster anordnen": "Arrange windows",
        "Zurück in die Kacheln": "Back into the tiles",
        "Auf DP-2 schieben": "Move to DP-2",
        "Bibliothek": "Library",
        "Shop": "Store",
        "Freunde": "Friends",
        "Beenden": "Quit",
        "Heimnetz": "Home network",
        "Verbunden · 5 GHz": "Connected · 5 GHz",
        "Gespeichert": "Saved",
        "Heimnetz Gast": "Home network Guest",
        "Verbinden": "Connect",
        "In der Nähe": "Nearby",
        "Offenes Netz": "Open network",
        "ungesichert": "unsecured",
        "WLAN-Einstellungen": "Wi-Fi settings",
        "WLAN": "Wi-Fi",
        "Dezember": "December",
        "2026 · KW 51": "2026 · Week 51",
        "Di": "Tu",
        "Mi": "We",
        "Do": "Th",
        "So": "Su",
        "Nichts geplant": "Nothing planned",
        "Mo 21.": "Mon 21",
        "Winteranfang": "Winter solstice",
        "Do 24.": "Thu 24",
        "Heiligabend": "Christmas Eve",
        "Fr 25.": "Fri 25",
        "1. Weihnachtstag": "Christmas Day",
        "Termin hinzufügen": "Add event",
        "Verlauf durchsuchen": "Search history",
        "Angeheftet": "Pinned",
        "Bild": "Image",
        "Einkaufen: Milch, Brot, Kaffee": "Shopping: milk, bread, coffee",
        "Beispiele · 30 Einträge, 1 angeheftet": "Examples · 30 entries, 1 pinned",
        "Leeren": "Clear",
        "Emoji suchen": "Search emoji",
        "Smileys & Gefühle": "Smileys & emotion",
        "Ringplanet": "Ringed planet",
        "Enter kopiert · Strg + V fügt ein": "Enter copies · Ctrl + V pastes",
        "Dezent": "Subtle",
        "Sanft": "Soft",
        "Satt": "Rich",
        "Kräftig": "Strong",
        "Aussehen": "Appearance",
        "Hintergrund & Farben": "Wallpaper & colours",
        "Fenster & Leiste": "Windows & bar",
        "Netzwerk": "Network",
        "Geräte": "Devices",
        "Ton": "Sound",
        "Bedienen": "Controls",
        "Tastatur & Maus": "Keyboard & mouse",
        "Barrierefreiheit": "Accessibility",
        "Energie & Sperre": "Power & lock",
        "Konto & Zeit": "Account & time",
        "Aktueller Hintergrund": "Current wallpaper",
        "Ruhig, eine Farbe in Abstufungen": "Calm, one colour in shades",
        "Lebendig": "Vibrant",
        "Kräftige Akzente, nahe Farbtöne": "Strong accents, close hues",
        "Ausdrucksstark": "Expressive",
        "Kontrastfarbe als dritte Farbe": "Contrast colour as the third",
        "Fast grau, Farbe nur als Hauch": "Almost grey, colour only as a hint",
        "Nie": "Never",
        "1 Std": "1 hr",
        " Min": " min",
        "Zeichentablett": "Drawing tablet",
        "Bildschirme der Shell": "Shell screens",
        "Was möchtest du teilen?": "What do you want to share?",
        "Eine App möchte deinen Bildschirm aufnehmen.": "An app wants to record your screen.",
        "Bildschirm": "Screen",
        " · hochkant": " · portrait",
        "Bereich aufziehen": "Drag an area",
        "Nach „Teilen“ einen Rahmen auf dem Bildschirm ziehen.": "After “Share”, drag a frame on the screen.",
        "Ton mitteilen": "Share audio",
        "Mauszeiger zeigen": "Show pointer",
        "Benachrichtigungen ausblenden": "Hide notifications",
        "Teilen": "Share",
        "Tippen zum Filtern": "Type to filter",
        "6 Fenster": "6 windows",
        "minimiert": "minimised",
        "Arbeitsfläche ": "Workspace ",
        "weiter": "next",
        "wechseln": "switch",
        "Entf": "Del",
        "schließen": "close",
        "auf Arbeitsfläche": "to workspace",
        "zurück": "back",
        "Der Tag gehört dir": "The day is yours",
        "Nichts läuft gerade": "Nothing playing",
        "Hoch": "High",
        "Tief": "Low",
        "Heute": "Today",
        "Morgen": "Tomorrow",
        "Danach": "After",
        "Vorschau · noch nicht übernommen": "Preview · not applied yet",
        "Für": "For",
        "Ohne Namen": "Untitled",
        "Farben aus dem Bild": "Colours from the picture",
        "Akzent aus dem Bild": "Accent from the picture",
        "Ton aus": "Sound off",
        "Bildrate frei": "Uncapped frame rate",
        "Mehr": "More",
        "Für alle Bildschirme.": "For all screens.",
        "Nur für ": "Only for ",
        " und ": " and ",
        "; die anderen behalten ihr Bild.": "; the others keep their picture.",
        "Im Workshop suchen": "Search the Workshop",
        "Beliebt": "Popular",
        "Neu": "New",
        "Meiste Abos": "Most subscribed",
        "Szene": "Scene",
        "Natur": "Nature",
        "Technik": "Tech",
        "Abstrakt": "Abstract",
        "Nur für Jedermann": "Everyone only",
        "Passt zu ": "Fits ",
        "Abonniert": "Subscribed",
        "Abonnieren": "Subscribe",
        "Abonniert · ": "Subscribed · ",
        "Im Workshop · Beliebt": "In the Workshop · Popular",
        "Ergebnis der Suche": "Search results",
        "Workshop-Suche einrichten": "Set up Workshop search",
        "Zum Suchen braucht Voidline einen Steam-Web-API-Schlüssel (steamcommunity.com/dev/apikey). Deine Abos oben kommen ohne ihn aus.": "To search, Voidline needs a Steam Web API key (steamcommunity.com/dev/apikey). Your subscriptions above work without it.",
        "In Hintergrund & Farben": "In Wallpaper & colours",
        "Abonnieren und Herunterladen macht Steam selbst. Sobald Steam ein Paket geladen hat, steht es oben unter „Abonniert“ und lässt sich wie jeder Hintergrund übernehmen.": "Steam does the subscribing and downloading itself. Once Steam has fetched an item, it shows up above under “Subscribed” and can be applied like any wallpaper.",
        "In Steam öffnen": "Open in Steam",
        "Tippen sucht  ·  Enter abonniert  ·  Tab Bildschirm  ·  Esc zurück": "Type to search  ·  Enter subscribes  ·  Tab screen  ·  Esc back",
        "← → wählen  ·  Enter übernehmen  ·  Tab Bildschirm  ·  Esc zurück": "← → choose  ·  Enter apply  ·  Tab screen  ·  Esc back",
        "Willkommen bei Voidline": "Welcome to Voidline",
        "Ein Desktop für Hyprland und Niri. Such dir aus, wie er aussehen soll – alles lässt sich später in den Einstellungen ändern.": "A desktop for Hyprland and Niri. Pick how it should look – everything can be changed later in Settings.",
        "Eine Leiste, die in einen Rahmen fließt": "A bar that flows into a frame",
        "Taskleiste unten mit deinen Fenstern": "Taskbar at the bottom with your windows",
        "Schmale Leiste oben, Dock unten": "Slim bar on top, dock at the bottom",
        "Dunkles Design": "Dark theme",
        "An": "On",
        "Größe": "Size",
        "Klein": "Small",
        "Groß": "Large",
        "Riesig": "Huge",
        "Gut zu wissen": "Good to know",
        "Intro noch mal": "Replay intro",
        "Los geht's": "Let's go",
        "Überspringen": "Skip",
        "ddd dd.MM.": "ddd dd/MM",
        "dddd, d. MMMM": "dddd, d MMMM",
        "dddd  d. MMMM": "dddd  d MMMM",
        "ddd d. MMM": "ddd d MMM"
    })

    // This redesign is Voidline 0.4.2 "Starlight" (the shell itself still
    // reports Shell.version until it ships).
    readonly property string version: "0.4.2"
    readonly property string codename: "Starlight"
    property string page: "home"
    property string query: ""
    property string style: ["voidline", "windows", "macos"].includes(Config.style) ? Config.style : "voidline"
    property var variants: ({ voidline: ["small", "normal", "big"].includes(Config.voidSize) ? Config.voidSize : "normal", windows: Config.winVariant === "pills" ? "pills" : "taskbar", macos: "dock" })
    function variantOf(s) { return variants[s] }
    function setVariant(s, v) { const o = Object.assign({}, variants); o[s] = v; variants = o }
    property real intensity: Config.colorIntensity
    property bool dark: Config.dark
    function intensityName(i) { return i < 0.2 ? t("Dezent") : i < 0.4 ? t("Sanft") : i <= 0.6 ? "Standard" : i <= 0.8 ? t("Satt") : t("Kräftig") }
    readonly property var styleNames: ({ voidline: "Voidline", windows: "Windows", macos: "macOS" })

    // Destinations grouped by task. The redesign folds the 30 pages of the
    // current settings into 15 (see `merged` for where each one went).
    readonly property var groups: [
        { title: "", items: [{ id: "home", icon: "home", label: "Start" }] },
        { title: t("Aussehen"), items: [
            { id: "styles", icon: "dashboard_customize", label: "Styles" },
            { id: "colours", icon: "palette", label: t("Hintergrund & Farben") },
            { id: "windows", icon: "select_window", label: t("Fenster & Leiste") },
            { id: "widgets", icon: "widgets", label: "Widgets" }] },
        { title: t("Verbinden"), items: [
            { id: "network", icon: "lan", label: t("Netzwerk") },
            { id: "devices", icon: "devices_other", label: t("Geräte") },
            { id: "sound", icon: "volume_up", label: t("Ton") },
            { id: "displays", icon: "monitor", label: "Displays" }] },
        { title: "Apps", items: [
            { id: "apps", icon: "apps", label: "Apps" },
            { id: "games", icon: "sports_esports", label: t("Spiele") },
            { id: "notifications", icon: "notifications", label: t("Benachrichtigungen") }] },
        { title: t("Bedienen"), items: [
            { id: "input", icon: "keyboard", label: t("Tastatur & Maus") },
            { id: "access", icon: "accessibility_new", label: t("Barrierefreiheit") }] },
        { title: "System", items: [
            { id: "power", icon: "bolt", label: t("Energie & Sperre") },
            { id: "account", icon: "person", label: t("Konto & Zeit") },
            { id: "about", icon: "info", label: "Info" }] }
    ]
    readonly property var built: ["home", "styles", "colours", "windows", "widgets", "network", "devices", "streamdeck", "tablet", "desktop", "screens", "sound", "displays",
        "apps", "games", "notifications", "input", "access", "power", "account", "about"]
    // Old page (shell/settings/Pages.qml) → new page. Every old id is here.
    readonly property var merged: ({
        home: "home", style: "styles", colours: "colours", appslook: "colours", interface: "windows", wm: "windows",
        widgets: "widgets", lockscreen: "power", network: "network", bluetooth: "devices", phone: "devices",
        printers: "devices", drives: "devices", tablet: "tablet", streamdeck: "streamdeck", sound: "sound",
        display: "displays", install: "apps", apps: "apps", menu: "apps", notifications: "notifications",
        games: "games", shortcuts: "input", access: "access", power: "power", users: "account",
        datetime: "account", about: "about"
    })

    // ---- widgets (preview only) ----
    // expressive: solid tonal surfaces (the default); frosted: see-through;
    // liquid: glass with a light rim, only while the experimental flag is on.
    property string widgetLook: "expressive"
    // ---- desktop (Config.barTint / barOpacity / winSize) ----
    property string barTone: "neutral"          // neutral | tinted | accent | glass
    property real barAlpha: -1                  // -1 = the style's own
    // Willkommen / Sperrbildschirm / Anmeldung (SDDM) on the screens page.
    property string screen: "welcome"           // welcome | lock | login
    property real introT: -1                    // >= 0 freezes the intro at that second
    property bool loginAsk: false               // login: resting or asking
    // Widgets page: zoom on one screen ("" = all), unplugged screens (simulated).
    property string deskView: ""
    property var deskGone: []
    // Game launcher: the art chooser (SteamGridDB) open.
    property bool gameArt: false
    // Wallpaper picker tab: all | image | live | engine | workshop
    property string wallTab: "all"
    property string deskPanel: ""               // "" | "launcher" | "quick" on the desktop page
    property string winSize: ["small", "normal", "big"].includes(Config.winSize) ? Config.winSize : "normal"
    // Rounded heavy numerals like the reference need Nunito (package
    // ttf-nunito); without it Inter Display stands in.
    readonly property bool roundFont: Qt.fontFamilies().indexOf("Nunito") >= 0
    readonly property string displayFont: roundFont ? "Nunito" : "Inter Display"
    // Recording (simulated): screen via wf-recorder, or OBS via obs-websocket.
    property string widgetPick: ""
    property string widgetOpt: ""
    property string widgetVar: ""     // "id=1" / "id=0" from IPC
    property bool recording: false
    property string recSource: "screen"         // screen | obs
    property real recSince: 0
    property bool glassLab: false
    onGlassLabChanged: if (!glassLab && widgetLook === "liquid") widgetLook = "expressive"

    // ---- wallpaper and colours (preview only; Config is not written) ----
    property string wallpaper: Config.wallpaperPath
    property string wallpaperName: t("Aktueller Hintergrund")
    // What was picked in the gallery: a Wallpaper Engine folder or a picture.
    property string wallpaperKey: ""

    // ---- Wallpaper Engine previews that fit your settings ----
    // engine-preview.py renders a scene once with its saved properties and
    // keeps the picture in ~/.config/voidline/previews; the workshop's own
    // preview only shows the defaults. Every page that shows the wallpaper
    // (this, the widgets desk, the style previews) uses that picture.
    readonly property string realConf: Quickshell.env("HOME") + "/.config/voidline"
    // Wallpaper Engine items as the shell last found them (no scan from here).
    readonly property var engineItems: Wallpapers.engineItems.filter(i => i.kind === "scene" || i.kind === "web" || i.kind === "video")
        .map(i => ({ kind: "engine", dir: i.dir, name: i.title || "", thumb: i.preview || "" }))
    property string capturing: ""          // the folder being rendered
    readonly property string currentEngine: Config.wallpaper.startsWith("engine:") ? Config.wallpaper.slice(7).split("|")[0] : ""
    function engineShown(it) { return it.shot && it.fresh ? it.shot : it.thumb }
    function engineOf(dir) { return engineItems.find(i => i.dir === dir) || null }
    // The gallery never renders engine scenes.
    function captureEngine(dir) {}
    property string colorSource: "wallpaper"     // wallpaper | custom
    property int wallPick: 0
    property color accent: Config.accent
    property string schemeStyle: "tonal"        // tonal | vibrant | expressive | neutral
    readonly property var schemeStyles: [
        { id: "tonal", label: "Tonal", text: t("Ruhig, eine Farbe in Abstufungen") },
        { id: "vibrant", label: t("Lebendig"), text: t("Kräftige Akzente, nahe Farbtöne") },
        { id: "expressive", label: t("Ausdrucksstark"), text: t("Kontrastfarbe als dritte Farbe") },
        { id: "neutral", label: "Neutral", text: t("Fast grau, Farbe nur als Hauch") }
    ]
    // Up to four distinct seeds from the wallpaper: colourful first, each
    // hue at least 30° from the ones already taken.
    readonly property var wallColors: {
        const cs = quant.colors.map(c => ({ c: c, l: Md.lchOf(c) })).filter(x => x.l.l > 12 && x.l.l < 94 && x.l.c > 10)
        cs.sort((a, b) => b.l.c - a.l.c)
        const out = []
        for (const x of cs) {
            if (out.every(o => { const d = Math.abs(o.l.h - x.l.h); return Math.min(d, 360 - d) > 30 })) out.push(x)
            if (out.length === 4) break
        }
        // Fewer than four: fill up with turns of the strongest hue, as
        // Android does, so there is always a choice.
        const res = out.map(x => x.c)
        if (out.length) for (const turn of [60, 180, 300]) {
            if (res.length >= 4) break
            const b = out[0].l
            res.push(Md.tone({ h: (b.h + turn) % 360, c: Math.max(b.c, 30) }, Math.max(40, Math.min(70, b.l))))
        }
        return res
    }
    readonly property color seed: colorSource === "wallpaper" && wallColors.length ? wallColors[Math.min(wallPick, wallColors.length - 1)] : accent
    property ColorQuantizer quant: ColorQuantizer {
        source: p.wallpaper ? "file://" + p.wallpaper : ""
        depth: 4
        rescaleSize: 96
    }

    // Energy and lock (simulated; nothing here reaches the system). This
    // PC has no battery: the PC design is the default, the laptop a preview.
    property bool laptop: false
    property var battery: ({ percent: 72, charging: false, left: 223 })
    property string powerMode: "balanced"
    // Example times: the real config may have every step off, which would
    // leave the timeline empty in a design preview.
    property int lockAfter: 5
    property int screenOffAfter: 10
    property int sleepAfter: 30
    property bool lockOnSleep: Config.lockOnSleep
    property bool lockLive: true
    property int lockFps: Config.lockFps
    property bool chargeLimit: true
    property bool batteryWarnings: Config.batteryWarnings
    readonly property var minuteSteps: [0, 1, 2, 5, 10, 15, 30, 60]
    function minutesName(m) { return m === 0 ? t("Nie") : m === 60 ? t("1 Std") : m + t(" Min") }
    // Detail pages under a destination: reached from it, shown with a back
    // arrow, its destination stays marked in the navigation.
    readonly property var subpages: ({
        streamdeck: { id: "streamdeck", label: "Stream Deck", icon: "grid_view", parent: "devices" },
        tablet: { id: "tablet", label: t("Zeichentablett"), icon: "stylus", parent: "devices" },
        desktop: { id: "desktop", label: "Desktop", icon: "desktop_windows", parent: "styles" },
        screens: { id: "screens", label: t("Bildschirme der Shell"), icon: "wallpaper", parent: "styles" }
    })
    function parentOf(id) { return subpages[id] ? subpages[id].parent : id }
    function itemOf(id) {
        for (const g of groups) for (const it of g.items) if (it.id === id) return it
        return subpages[id] || null
    }

    // Simulated displays. Logical size = pixels / scale, swapped when turned.
    property var monitors: [
        { name: "DP-3", model: "27\" QHD", w: 2560, h: 1440, hz: 165, scale: 1.0, turn: 0, x: 0, y: 0, primary: true },
        { name: "DP-2", model: "24\" Full HD", w: 1920, h: 1080, hz: 144, scale: 1.0, turn: 0, x: 2560, y: 360, primary: false },
        { name: "HDMI-A-1", model: "22\" Full HD", w: 1920, h: 1080, hz: 60, scale: 1.25, turn: 90, x: -864, y: -96, primary: false }
    ]
    property var applied: JSON.parse(JSON.stringify(monitors))
    readonly property bool dirty: JSON.stringify(monitors) !== JSON.stringify(applied)
    property int selected: 0
    function size(m) {
        const t = m.turn % 180 !== 0
        return { w: Math.round((t ? m.h : m.w) / m.scale), h: Math.round((t ? m.w : m.h) / m.scale) }
    }
    function update(i, change) {
        const list = monitors.map(m => Object.assign({}, m))
        Object.assign(list[i], change)
        monitors = list
    }
}
