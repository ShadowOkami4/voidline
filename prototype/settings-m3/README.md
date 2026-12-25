# Voidline Settings – Prototyp (Material 3 Expressive)

Ein bedienbarer Test für ein neues Settings-Fenster. Er läuft als eigene
Quickshell-Instanz neben der Shell; die laufende Shell und deine
Einstellungen bleiben unberührt (private Kopie von `config.json`).

```bash
prototype/settings-m3/run.sh                    # öffnen
prototype/settings-m3/run.sh shots OUT_DIR      # Screenshots + Aufnahme
```

Version 2, von Grund auf neu nach Material 3 (Expressive): Farbrollen aus
Tonpaletten der Akzentfarbe, Typ-Skala, Form-Tokens, State-Layer,
Fokusring, Emphasized-Motion, Fade-through zwischen Seiten. Breite Fenster
(ab 1000 px) bekommen den Navigation-Drawer, schmalere die Navigation-Rail.

Gebaut sind sechs Seiten:

- **Start** – dein Hintergrund als großer Kopf mit Begrüßung und Suche,
  Vorschläge aus dem aktuellen Zustand (wegklickbar), alle Bereiche als
  Kacheln mit dem, was dort gerade eingestellt ist.
- **Hintergrund & Farben** – Desktop-Vorschau neben dem Farbschema: bis zu
  vier Schemata aus dem gewählten Hintergrund (oder eine eigene Farbe),
  Farbstil Tonal/Lebendig/Ausdrucksstark/Neutral, Galerie mit Bildern,
  Live-Hintergründen und Wallpaper-Engine-Einträgen (nur gelesen).
- **Styles** – Karussell der drei Styles (der aktive groß), Varianten als
  Segmented Button (Voidline: Leiste klein/normal/groß wie in der Shell), Farbintensität als Expressive-Slider, daneben das
  entstehende Farbschema.
- **Displays** – Anordnungs-Editor (drei Monitore, Einrasten mit Vorschau,
  Hilfslinie und Klartext, Ausrichten, Zoom, Einpassen) mit Detailbereich
  des gewählten Monitors; Anwenden fragt 15 s lang „Anordnung behalten?“.
- **Neue Gliederung:** Die 30 Seiten der heutigen Einstellungen sind zu 15
  Bereichen zusammengelegt (Tabelle `merged` in `m3/Proto.qml`):
  Fenster & Leiste (Oberfläche + Fenstermanager), Geräte (Bluetooth, Handy,
  Drucker, Laufwerke, Zeichentablett, Stream Deck), Apps (Installieren,
  Standard-Apps, Startmenü, Autostart), Tastatur & Maus (Eingabe +
  Tastenkürzel), Konto & Zeit (Benutzer, Sprache, Datum und Uhrzeit),
  Sperrbildschirm in Energie & Sperre, App-Aussehen in Hintergrund & Farben.
  Die Suche auf Start findet die alten Namen (Drucker, Zeitzone, …).
- **Widgets** – alle Widgets neu im Material-3-Expressive-Stil (Uhr mit
  gestapelten Ziffern, Speicher als Pille, CPU mit Keks-Form, Wetter mit
  Hoch/Tief-Keksen, Wiedergabe mit Wellen-Fortschritt, Termine, Monat, Netz,
  Ton, Energiemodus, Handy, Timer, Aufnahme). Die Leiste bleibt die Voidline-Leiste;
  neu gestaltet sind nur die Widgets darin (kompakte Chips).
  Mehrere Bildschirme (`m3/MultiDesk.qml`): oben stehen alle Bildschirme in
  ihrer Anordnung aus „Displays“ (Größe, hochkant, Skalierung), jeder mit
  Hintergrund, Leiste und seinen Widgets; „Alle / DP-3 / …“ zoomt auf einen.
  Jedes Widget gehört zu einem Bildschirm und hält sich an die nächste Ecke
  oder Kante (`a` = t/m/b + l/c/r, `dx`/`dy` von dort; Linien und ein Punkt
  zeigen es), darum bleibt es bei einer anderen Auflösung an seinem Platz.
  Ziehen über den Rand schiebt es auf den anderen Bildschirm. Fehlt ein
  Bildschirm (Chips „Abziehen simulieren“), leiht der Hauptbildschirm seine
  Widgets aus: rechts in der Mitte aufgereiht, mit „Wartet auf DP-2“, und
  zurück, sobald er wieder da ist. „Alle“ zeigt ein Widget auf jedem
  Bildschirm (Kopien gestrichelt). Die Karte „Bildschirm“ zeigt Bildschirm,
  Ecke und alle Bildschirme mit ihren Widgets. Bisher galt `screen: ""` als
  Hauptbildschirm und Widgets eines abgezogenen Bildschirms waren weg.
  IPC: `desk <ansicht> <getrennt,…>`, `chooseWidget <id>`.
  Jedes Widget hat 2–5 Varianten; unter dem Desktop stehen alle Varianten des
  gewählten Widgets groß nebeneinander. Die Uhr: gestapelte Ziffern, die sich
  gegenseitig ausschneiden (Nunito aus ttf-nunito, wenn installiert), Block
  (Stunden im Block, Minuten als Umriss, Datum als Abreißkalender), Zeiger,
  Schlicht. Aufnahme: Bildschirm/Bereich/Fenster über wf-recorder
  oder OBS über obs-websocket – rot nur, solange aufgenommen wird; im
  Prototyp wird nichts aufgenommen. Unter „Anzeigen“ schaltet jedes Widget seine Teile ein und aus
  (Systemlast: CPU, Speicher, Wärme – ein Widget statt drei; Uhr: Datum,
  Zweifarbig, Sekunden; Wetter: Ort, Hoch/Tief; Wiedergabe: Welle; Speicher:
  Prozent, Belegt; Aufnahme: Mikrofon, Systemton, Mauszeiger).
  Schalter erscheinen nur, wenn sie zur gewählten Variante passen.
  IPC: `pick <widget>`, `variant <id>`, `rec 1|0`, `opt <name>=1|0`.
  Die Seite zeigt die Widgets live auf deinem Hintergrund (echte Daten,
  ziehbar). Flüssigglas ist ein experimenteller Schalter.
- **Spiele** – das zuletzt gespielte Spiel als großes Titelbild mit
  „Spielen“, der Spielmodus (Aus / Bei Vollbild / Immer, einzeln abschaltbare
  Wirkungen), die Steam-Bibliothek als Cover und daneben das Startprofil des
  gewählten Spiels (GameMode, MangoHud, Gamescope, Bildgenerierung) mit
  kopierbaren Steam-Startoptionen, unten die Werkzeuge auf diesem PC.
  Bibliothek und Werkzeuge werden echt gelesen, Starten und Profile sind
  simuliert.
- **Energie & Sperre** – auf dem PC (Standard): echte Messwerte statt Akku
  (Verbrauch der Grafikkarte, CPU-Last und -Temperatur, nur gelesen),
  Schlafmodus, Aufwecken per Maus/Tastatur oder Netzwerk, Akkus kabelloser
  Geräte, Abmelden/Neu starten/Ausschalten (simuliert). Als Laptop-Vorschau:
  Akku als große Karte (Ladegrenze als Markierung,
  Vorschau Laptop/PC umschaltbar), Energiemodus als verbundene
  Button-Gruppe, eine Zeitleiste „Wenn du nichts tust“ (Sperren,
  Bildschirm aus, Ruhezustand; Reihenfolge bleibt erhalten),
  Sperrbildschirm-Vorschau mit Optionen, Akku-Pflege. Alles simuliert,
  „Jetzt sperren“ sperrt nicht.
- **Info** – Version, simulierte Update-Suche, Gerät, Speicher und
  Software, echt ausgelesen (nur lesend); „Kopieren“ legt eine
  Zusammenfassung in die Zwischenablage.

Die übrigen Einträge der Navigation zeigen nur einen Hinweis.

Bedienung: Strg+K sucht, Strg+1…9 wechselt die Seite, Tab zeigt den
Fokusring, Pfeiltasten bewegen in Listen, Segmenten, Karussell und
Monitoren, Strg+Mausrad zoomt die Anordnung, ziehen auf der leeren Fläche
verschiebt sie.

Dateien in `m3/`: `Md.qml` (Tokens, Farbschema), `Proto.qml` (Zustand),
Bausteine (`Interactive`, `Button`, `IconButton`, `Switch`, `Slider`,
`Segmented`, `Chip`, `ListItem`, `ListGroup`, `Card`, `SearchBar`,
`Dialog`, `Tooltip`, `Scroller`), `AppWindow.qml`, `NavDrawer.qml`,
`NavRail.qml`, die Seiten und `Arranger.qml`. Screenshots: `screenshots/`.

### Wallpaper-Engine-Vorschau mit deinen Einstellungen

Die Vorschau aus dem Workshop (preview.gif/jpg) zeigt nur die Standardwerte
einer Szene. `engine-preview.py` rendert die Szene einmal mit den in
`config.json` gespeicherten Eigenschaften (linux-wallpaperengine in einem
kleinen Fenster, `--screenshot`, nach etwa einer Sekunde beendet) und legt das
Bild unter `~/.config/voidline/previews/<workshop-id>.png` ab, daneben eine
`.json` mit einem Fingerabdruck der Einstellungen. Ändern sich die
Einstellungen, gilt das Bild als veraltet und die Workshop-Vorschau steht
wieder da. Videos brauchen das nicht. `config.json` wird nur gelesen.
Hintergrund & Farben zeigt, welches Bild gerade zu sehen ist, und bietet
„Vorschau rendern“; alle Seiten (Widgets, Style-Vorschauen, Farbschema)
nehmen dann dieses Bild. IPC: `capture`.

### Stream Deck und Zeichentablett

Eigene Seiten unter Geräte (mit Zurück-Pfeil; Geräte bleibt markiert).
**Stream Deck**: das Deck selbst als Bild – 15 Tasten in drei Seiten (Start,
Spielen, Aufnehmen); Taste anklicken, rechts die Aktion wählen (Voidline, Ton
& Medien, Aufnahme & OBS, Seiten). Seiten wechseln von selbst beim
Spielmodus und bei laufender Aufnahme, gesperrt ist das Deck dunkel.
StreamController bleibt die App, die das Deck steuert. Die Belegung ist ein
Vorschlag; die echte Seite in StreamController ist leer.
**Zeichentablett**: echte Werte aus OpenTabletDriver (Gaomon PD1561,
Künstler-Modus, zwei Stiftknöpfe, zehn freie Express-Tasten). Im
Künstler-Modus gibt OTD den ganzen Bereich weiter, Hyprland legt den Stift
auf einen Bildschirm (`input:tablet:output`, hier DP-2 = PD156) – die Karte
zeigt diesen Bildschirm; gewarnt wird nur, wenn keiner gesetzt ist. Druckkurve
mit Probierfläche (ein echter Stift liefert dort echten Druck), ein
gezeichneter Stift mit Linien zu seinen Knöpfen und der Spitze,
Express-Tasten mit einer Belegung zum Zeichnen. Nichts wird an OTD gesendet.

### Desktop: die drei Styles in Material 3

Neue Seite **Desktop** unter Styles („Desktop ansehen“): der gewählte Style in
echten Proportionen (aus `Style.qml`) über dem echten Hintergrund
(`m3/DesktopMock.qml`). Die Karten auf der Styles-Seite sind jetzt dieselbe
Ansicht, verkleinert (`StylePreview` zeichnet `DesktopMock` als 1200-px-Bildschirm).
- **Voidline**: Leiste und Rahmen wie bisher (NewBar + BarKit), Farben aus der Leistenpalette.
- **Windows**: Windows 11 in Material 3 – Start mit dem Voidline-Zeichen auf
  Primary-Container, Suchfeld als Pille, App-Symbole als getönte Formen, das
  aktive Fenster als Pille in Primary statt Unterstrich, Netz/Ton/Bluetooth in
  einer Pille, Uhr zweizeilig, Glocke mit Punkt. Taskleiste oder drei
  Pill-Gruppen, klein/normal/groß.
- **macOS**: Menüleiste mit Voidline-Zeichen, Arbeitsflächen mittig,
  Kontrollzentrum als Pille; schwebendes Dock mit Formen-Symbolen, laufende
  Apps als Pillen. Fensterampeln an die Akzentfarbe angeglichen (`Md.harmonize`).
- **Farbe der Leiste** (`Md.bar`): Neutral, Getönt, Akzent, Glas, dazu
  Deckkraft – entspricht `barTint` / `barOpacity` der Shell. Alles auf der
  Leiste nimmt seine Farbe daraus, so bleibt sie auf jeder Fläche lesbar.

IPC: `bar <neutral|tinted|accent|glass> <deckkraft|-1>`, `winsize <small|normal|big>`,
`seed <#hex>` (leer = vom Hintergrund).

### Panels der Styles

Jeder Style hat dieselben zwei Panels wie die echte Shell
(`panels/Launcher.qml`, `panels/QuickSettings.qml`): gleiche Teile in
gleicher Reihenfolge, nur in Material 3 Expressive aufgeräumt
(`m3/DeskPanels.qml`). Auf der Desktop-Seite öffnen die Chips „Starter“ und
„Schnelleinstellungen“ sie, oder ein Klick auf Starter-Knopf bzw.
Statussymbole in der Leiste.
- **Starter**: Suchfeld (hat den Fokus), Tabs Apps/Spiele mit Anzahl,
  App-Raster mit tonaler Markierung und Pins. Fuß ohne Benutzer-Balken:
  „Apps verwalten“ als Text-Knopf, dazu Einstellungen, Sperren, Ausschalten
  als dieselben Icon-Knöpfe wie im Kopf der Schnelleinstellungen.
  Voidline: 700 breit, 6 Spalten, hängt oben an der Leiste in deren Farbe.
  Windows: derselbe Starter, 560 breit, 5 Spalten, frei über der Taskleiste
  und umgedreht – Suche unten beim Start-Knopf, Fuß oben. Keine Kopie des
  Windows-Startmenüs mehr.
  macOS: 700 breit, Mitte des Bildschirms.
- **Schnelleinstellungen**: aus den Bausteinen der Einstellungsseiten.
  Kopf mit Uhrzeit und Datum, dazu Einstellungen, Sperren, Ausschalten als
  Icon-Knöpfe (kein Benutzer-Balken mehr). WLAN und Bluetooth als Karten wie
  auf der Startseite (geformtes Symbol, Zustand, Switch). Acht Schalter in
  4 Spalten: aus rund, an gefüllt mit eckigeren Ecken. Lautstärke und
  Helligkeit mit dem Expressive-Slider, Split-Knopf Screenshot | Aufnehmen,
  Benachrichtigungen als ListGroup. Schalter und Regler sind im Mock klickbar.
  Oben rechts, auf Windows unten rechts; 420 breit.
Angehängte Panels (Voidline) nehmen die Leistenfarbe, freie die Fläche
surfaceContainer (Schnelleinstellungen surfaceContainerLow, damit die Karten darauf abheben). IPC: `panel launcher|quick|""`.


## Bildschirme der Shell

Seite `screens` (Styles → „Bildschirme der Shell“, Energie & Sperre →
„Groß ansehen“, Spiele → „Launcher · Super + G“, Hintergrund & Farben →
„Schnellwahl · Super + W“). Jeder Bildschirm in 1920 × 1200, verkleinert,
ausgewählt über Chips in vier Gruppen. IPC: `screen <id>`.

- **Logo-Intro** (`m3/LogoIntro.qml`): das Showcase-Intro
  (`Voidline_Showcase_und_Logos/showcase/quellen/intro.html`) in QML
  nachgebaut. Das HTML selbst lässt sich hier nicht rendern (`render.mjs`
  braucht eine Engine unter einem Windows-Pfad). Alles hängt an einer Zeit
  `t` mit denselben cubic-bezier-Kurven wie im CSS, darum lässt sich jeder
  Moment zeigen und abgleichen (`ipc call proto intro 1.3`, `-1` = abspielen).
  Formenfeld mit demselben Zufalls-Seed (11) wie `scene.js`, Planet und Mond
  als Bilder aus dem Logo-SVG (`m3/intro/`, mit rsvg-convert, weil Qt die
  Masken des SVG nicht kann), die Umlaufbahn als `Shape` zum Zeichnen.
  Roboto Flex liegt nur als woff2 vor, das Qt nicht lädt; bis eine TTF
  mitkommt, steht Noto Sans ExtraCondensed Black dafür.
- **Willkommen** (`m3/WelcomeMock.qml`): erst das Intro, dann rückt das Logo
  nach oben und die vier Teile von heute steigen darunter auf: Layout (drei
  kleine Desktops), dunkles Design, Größe, „Gut zu wissen“ mit den Tasten.
  „Überspringen“ während des Intros, „Intro noch mal“ am Ende.
- **Sperrbildschirm** (`m3/LockMock.qml`): Hintergrund läuft, Uhr-Widget
  „Gestapelt“, Schloss als Keks, Passwortfeld (nur ein Bild), Statuszeile
  nur mit Anzahl, Widgets unten links und rechts.
- **Anmeldung (SDDM)** (`m3/LoginMock.qml`): feste Farben (nur `accent=` aus
  theme.conf), Hintergrund wie das Intro. Ruhend: große Zeit; Anmelden: Bild
  im drehenden Keks, Passwort, Gast/Jemand anderes. Ecken wie bisher.
  IPC: `screen welcome|lock|login`, `ask true|false`.
- **Spiele, Super + G** (`m3/GameLauncherMock.qml`, neu): bildschirmfüllend
  auf dem Bildschirm mit der Maus. Das Spiel im Fokus füllt den Hintergrund
  (Steam-Hero), links Logo, wann gespielt, Größe und das Startprofil aus
  „Spiele“, groß „Spielen“; unten die Bibliothek als Karussell, das Spiel im
  Fokus groß. Reiter Zuletzt/Alle/Steam/Andere (leere ausgeblendet), Hinweise
  für Controller (A/X/Y/B, LB/RB) und Tastatur. Bibliothek und Bilder echt
  gelesen (Games), Starten simuliert. Cover im Steam-Format 2:3
  (library_600x900), Hintergrund im Hero-Format 3840 × 1240.
  Der Bild-Knopf öffnet „Bilder für …“ (IPC `art true`): Cover, Hintergrund,
  Logo, Symbol; Steams eigenes Bild, Plätze für SteamGridDB (Stil-Filter,
  animiert, ohne NSFW) und eine eigene Datei. Gewählte Bilder kommen in
  Steams grid-Ordner (`userdata/<id>/config/grid`), Steam zeigt dann
  dieselben. Ohne API-Schlüssel erklärt eine Karte, wo es einen gibt.
  Einstellungen dazu auf der Seite Spiele unter „Bilder · SteamGridDB“
  (Schlüssel im Schlüsselbund, fehlende Bilder holen, Steam-Bilder ersetzen,
  in Steam übernehmen, bevorzugter Stil) – alles simuliert, es wird nichts
  abgerufen.
- **Hintergrund, Super + W** (`m3/WallPickerMock.qml`, neu): eine Leiste
  über dem unteren Rand, darüber zeigt der Desktop das Bild im Fokus sofort
  („Vorschau · noch nicht übernommen“). Reiter Alle/Bilder/Live/Wallpaper
  Engine, Bilder als Karussell, oben rechts die Bildschirme in ihrer
  Anordnung (einer, mehrere oder „Alle“), rechts die Farben aus dem Bild
  (eigener ColorQuantizer) und „Akzent aus dem Bild“, bei Engine-Bildern
  Ton/Bildrate. Erst „Übernehmen“ ändert etwas (simuliert). Super + G und
  Reiter „Workshop“ (IPC `walltab workshop`): der Steam Workshop von
  Wallpaper Engine in derselben Leiste – Suchfeld, Sortierung
  (Beliebt/Neu/Meiste Abos), Filter nach Typ und Tags, „Nur für Jedermann“
  und „Passt zu <Auflösung des gewählten Bildschirms>“. Oben deine Abos von
  der Platte (Bewertung und Typ aus project.json, nur gelesen; nicht für
  Jedermann freigegebene bleiben draußen), darunter Plätze für
  Suchergebnisse. Die Suche braucht einen Steam-Web-API-Schlüssel (Karte
  rechts); Abonnieren und Laden macht Steam selbst. Einstellungen dazu auf
  „Hintergrund & Farben“ unter „Steam Workshop · Wallpaper Engine“. Es wird
  nichts abgerufen. Super + G und
  Super + W sind in der Hyprland-Konfiguration frei; unter Niri belegt die
  Vorlage Mod + W (Spalte als Tabs), das müsste dort weichen.
- **Benachrichtigungen & OSD** (`m3/HintsMock.qml`): Stapel oben rechts,
  die neueste offen mit Antwortfeld und Aktionen, ältere einer App
  gefaltet; OSD als eine Pille unten in der Mitte (Keks, dicke Spur, Zahl);
  zum Vergleich Mikrofon aus, Feststelltaste, Helligkeit; der
  Neu-geladen-Hinweis als kleine Leiste unten links.
- **Dialoge** (`m3/DialogsMock.qml`): Passwortabfrage (polkit), Öffnen mit
  (die echten Apps für PDF über `gio mime`, nur gelesen), Bluetooth koppeln
  (Zahl vergleichen) – gleicher Aufbau, Passwortfeld nur ein Bild.
- **Bildschirm teilen** (`m3/ShareMock.qml`): Bildschirme in der echten
  Anordnung, Fenster als Vorschau oder ein Bereich; Ton, Mauszeiger,
  Benachrichtigungen als Schalter.
- **Fensterwechsler, Super + Tab** (`m3/SwitcherMock.qml`): Fenster nach
  Arbeitsfläche in Reihen, das im Fokus größer mit Ring und Schließen,
  minimierte blasser; Filterfeld, Tastenhinweise.
- **Menüs** (`m3/MenusMock.qml`): Arbeitsflächen- und Tray-Menü hängen an
  der Leiste (BarPanel), das WLAN-Menü schwebt, weil es in den
  Schnelleinstellungen aufgeht. Fenster anordnen (Super + Z) mit sechs
  Layouts, Arbeitsflächen-Menü mit Namensfeld, Tray-Menü, WLAN-Menü
  (Netznamen sind Beispiele).
- **Kalender, Ablage, Emoji** (`m3/PanelsMock.qml`): im Voidline-Style an
  der Leiste angehängt wie Starter und Schnelleinstellungen (`m3/BarPanel.qml`:
  Leistenfarbe, oben eckig, konkave Ecken; Kalender aus dem linken Rand unter
  der Uhr, Ablage in der Mitte, Emoji aus dem rechten Rand); Kalender Dezember 2026
  mit Feiertagen und heute als Keks, Zwischenablage (nur Beispiele, nie der
  echte Verlauf), Emoji mit Kategorien.
- **Tasten & Tastatur** (`m3/KeysMock.qml`): die echten Tastenkürzel der
  Shell (Keybinds) in drei Karten, Super + G/W als „neu“; darunter die
  Bildschirmtastatur (QWERTZ).
  Bausteine dafür: `m3/DeskBg.qml` (Hintergrund, Leiste, Abdunklung),
  `m3/MockWin.qml` (Beispielfenster ohne Inhalt).
