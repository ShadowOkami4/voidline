import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.widgets

// Hintergrund & Farben. The desktop preview and the colour choice sit side
// by side, since one changes the other: picking a wallpaper re-derives up
// to four colour seeds from it, picking a seed or a scheme style recolours
// the whole window at once. Below, the gallery (images, live, Wallpaper
// Engine) and a few options. Nothing is written to the real config.
Scroller {
    id: page
    maxWidth: 1400
    readonly property bool wide: bodyWidth >= 980
    property var files: []
    // Wallpaper Engine items come from Proto (engine-preview.py): each with
    // the workshop preview and, once rendered, a picture with your settings.
    readonly property var walls: files.concat(Proto.engineItems)
    function keyOf(w) { return w.dir || w.thumb }
    function shownOf(w) { return w.kind === "engine" ? Proto.engineShown(w) : w.thumb }
    readonly property var picked: Proto.engineOf(Proto.wallpaperKey)
    property string filter: "all"
    // Steam Workshop (simulated)
    property var ws: ({ everyone: true, fit: true })
    readonly property var shown: walls.filter(w => filter === "all" || w.kind === filter)
    readonly property var presets: ["#8E6BFF", "#4F7CFF", "#00A4B4", "#3FA34D", "#E0A100", "#F2622E", "#E8457A", "#8A8F98"]

    // Read-only scan: bundled images, Voidline live wallpapers, Wallpaper
    // Engine workshop items (title and preview from project.json).
    Process {
        running: true
        command: ["python3", "-I", "-c", `
import json, os, glob
home = os.path.expanduser("~/.local/share/voidline/wallpapers")
for f in sorted(glob.glob(home + "/16x9/*.png")):
    print(json.dumps({"kind": "image", "name": os.path.basename(f)[9:-4].capitalize(), "thumb": f}))
for d in sorted(glob.glob(home + "/live/*/")):
    try: name = json.load(open(d + "wallpaper.json")).get("name", "")
    except Exception: name = os.path.basename(d[:-1])
    if os.path.exists(d + "preview.png"): print(json.dumps({"kind": "live", "name": name, "thumb": d + "preview.png"}))
`]
        stdout: StdioCollector { onStreamFinished: page.files = text.split("\n").filter(l => l).map(l => JSON.parse(l)) }
    }

    Column {
        width: parent.width
        spacing: 32

        Grid {
            id: top
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 24
            readonly property real side: page.wide ? Math.min(460, width * 0.38) : width
            readonly property real main: page.wide ? width - side - columnSpacing : width

            // ---- preview ----
            Column {
                width: top.main
                spacing: 12
                Rectangle {
                    width: parent.width
                    height: width * 10 / 16
                    radius: Md.cornerXL
                    color: "transparent"
                    StylePreview { anchors.fill: parent; radius: Md.cornerXL; style: Proto.style; variant: Proto.variantOf(Proto.style) }
                }
                // A Wallpaper Engine scene: which picture the preview shows,
                // and the button to render it with your settings.
                Rectangle {
                    id: info
                    visible: !!page.picked && page.picked.type !== "video"
                    width: parent.width; height: 76
                    radius: Md.cornerL
                    color: page.picked && page.picked.fresh ? Md.surfaceContainer : Md.tertiaryContainer
                    readonly property var it: page.picked || ({})
                    readonly property bool busy: Proto.capturing !== "" && Proto.capturing === it.dir
                    Row {
                        x: 10; anchors.verticalCenter: parent.verticalCenter
                        spacing: 12
                        Rectangle {   // the other picture, small: workshop default or yours
                            width: 96; height: 54; radius: Md.cornerS
                            color: Md.surfaceContainerHigh
                            layer.enabled: true; layer.effect: RoundMask { radius: Md.cornerS }
                            Image { anchors.fill: parent; fillMode: Image.PreserveAspectCrop; sourceSize.width: 200; asynchronous: true; cache: false
                                source: info.it.thumb ? "file://" + info.it.thumb : "" }
                            Rectangle { anchors { left: parent.left; bottom: parent.bottom; margins: 4 } width: dl.implicitWidth + 10; height: 18; radius: 9; color: Md.alpha(Md.inverseSurface, 0.85)
                                Txt { id: dl; anchors.centerIn: parent; role: "labelSmall"; font.pixelSize: 10; color: Md.inverseSurfaceInk; text: "Standard" } }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { role: "titleSmall"; color: info.it.fresh ? Md.surfaceInk : Md.tertiaryContainerInk
                                text: info.busy ? "Wird mit deinen Einstellungen gerendert …"
                                    : info.it.fresh ? "Vorschau mit deinen Einstellungen"
                                    : info.it.shot ? "Einstellungen geändert – Vorschau veraltet"
                                    : info.it.changed > 0 ? "Zeigt die Standard-Vorschau" : "Noch nicht gerendert" }
                            Txt { role: "bodySmall"; color: info.it.fresh ? Md.surfaceVariantInk : Md.tertiaryContainerInk
                                text: info.it.fresh ? "Gespeichert in ~/.config/voidline/previews · " + Qt.formatDateTime(new Date(info.it.taken * 1000), "dd.MM. HH:mm")
                                    : info.it.changed > 0 ? info.it.changed + (info.it.changed === 1 ? " Einstellung weicht" : " Einstellungen weichen") + " vom Standard ab" : "Einmal rendern zeigt genau, was auf dem Desktop läuft" }
                        }
                    }
                    Button {
                        anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
                        variant: info.it.fresh ? "tonal" : "filled"
                        icon: info.busy ? "hourglass_top" : "photo_camera"
                        text: info.busy ? "Rendert …" : info.it.fresh ? "Neu rendern" : "Vorschau rendern"
                        enabled: !info.busy
                        onClicked: Proto.captureEngine(info.it.dir)
                    }
                }
                Row {
                    spacing: 12
                    Txt { role: "titleMedium"; text: Proto.wallpaperName; anchors.verticalCenter: parent.verticalCenter }
                    Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter
                        text: "Vorschau im Style " + Proto.styleNames[Proto.style] }
                }
            }

            // ---- colour ----
            Card {
                width: top.side
                height: colourCol.height + 48
                variant: "low"
                radius: Md.cornerXL
                Column {
                    id: colourCol
                    x: 24; y: 24
                    width: parent.width - 48
                    spacing: 20
                    Column {
                        width: parent.width
                        Txt { role: "titleLarge"; text: "Farbschema" }
                        Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.surfaceVariantInk
                            text: Proto.colorSource === "wallpaper" ? "Aus deinem Hintergrund gewählt. Jeder Kreis ist ein Schema." : "Eine feste Farbe, egal welcher Hintergrund." }
                    }
                    Segmented {
                        width: parent.width; fill: true
                        options: [{ id: "wallpaper", label: "Hintergrund", icon: "wallpaper" }, { id: "custom", label: "Eigene Farbe", icon: "colorize" }]
                        value: Proto.colorSource
                        onPicked: id => Proto.colorSource = id
                    }
                    // Seeds as Material-style scheme circles: four quarters
                    // (primary, secondary, tertiary, surface); the chosen one
                    // turns into a scalloped shape with a check.
                    Flow {
                        width: parent.width
                        spacing: 12
                        Repeater {
                            model: Proto.colorSource === "wallpaper" ? Proto.wallColors : page.presets
                            Interactive {
                                id: sw
                                required property var modelData
                                required property int index
                                readonly property bool on: Proto.colorSource === "wallpaper" ? Proto.wallPick === index : Qt.colorEqual(Proto.accent, modelData)
                                readonly property var q: Md.swatch(modelData, Proto.schemeStyle)
                                readonly property real d: Proto.colorSource === "wallpaper" ? 76 : (colourCol.width - 36) / 4
                                width: d; height: d
                                restRadius: on ? Md.cornerXL : d / 2
                                pressedRadius: Md.cornerL
                                color: Md.surfaceContainerHigh
                                ink: Md.surfaceInk
                                tip: Proto.colorSource === "wallpaper" ? "Schema " + (index + 1) : String(modelData).toUpperCase()
                                Behavior on restRadius { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                                onClicked: { if (Proto.colorSource === "wallpaper") Proto.wallPick = index; else Proto.accent = modelData }
                                Item {
                                    anchors.fill: parent; anchors.margins: 8
                                    Rectangle { id: disc; anchors.fill: parent; radius: width / 2; color: sw.q[0]; layer.enabled: true; layer.effect: RoundMask { radius: disc.radius }
                                        Rectangle { x: parent.width / 2; y: 0; width: parent.width / 2; height: parent.height / 2; color: sw.q[2] }
                                        Rectangle { x: 0; y: parent.height / 2; width: parent.width; height: parent.height / 2; color: sw.q[1] }
                                        Rectangle { x: parent.width / 2; y: parent.height / 2; width: parent.width / 2; height: parent.height / 2; color: sw.q[3] }
                                    }
                                }
                                Rectangle {
                                    visible: sw.on
                                    anchors.centerIn: parent
                                    width: 28; height: 28; radius: 14
                                    color: Md.primary
                                    Icon { anchors.centerIn: parent; name: "check"; size: 18; color: Md.primaryInk }
                                }
                            }
                        }
                    }
                    Txt { visible: Proto.colorSource === "wallpaper" && Proto.wallColors.length === 0; role: "bodyMedium"; color: Md.surfaceVariantInk; text: "Keine Farben im Hintergrund gefunden – nimm eine eigene." }

                    // Scheme style: four mini palettes.
                    Column {
                        width: parent.width
                        spacing: 8
                        Txt { role: "titleSmall"; text: "Farbstil"; color: Md.primary }
                        Grid {
                            width: parent.width
                            columns: 2
                            spacing: 8
                            Repeater {
                                model: Proto.schemeStyles
                                Interactive {
                                    id: ss
                                    required property var modelData
                                    readonly property bool on: Proto.schemeStyle === modelData.id
                                    readonly property var q: Md.accents(Proto.seed, modelData.id)
                                    width: (colourCol.width - 8) / 2
                                    height: 76
                                    restRadius: on ? Md.cornerL : Md.cornerM
                                    pressedRadius: Md.cornerS
                                    color: on ? Md.secondaryContainer : Md.surfaceContainerHigh
                                    ink: on ? Md.secondaryContainerInk : Md.surfaceInk
                                    border.width: on ? 0 : 1
                                    border.color: Md.outlineVariant
                                    onClicked: Proto.schemeStyle = modelData.id
                                    Row {
                                        x: 12; y: 12
                                        spacing: -6
                                        Repeater { model: ss.q
                                            Rectangle { required property color modelData; width: 22; height: 22; radius: 11; color: modelData; border.width: 2; border.color: ss.color } }
                                    }
                                    Icon { visible: ss.on; anchors { right: parent.right; top: parent.top; margins: 10 } name: "check_circle"; size: 20; filled: true; color: Md.primary }
                                    Txt { x: 12; anchors.bottom: parent.bottom; anchors.bottomMargin: 10; role: "labelLarge"; emphasized: ss.on; text: ss.modelData.label; color: ss.ink }
                                }
                            }
                        }
                        Txt { width: parent.width; role: "bodySmall"; color: Md.surfaceVariantInk; text: Proto.schemeStyles.find(s => s.id === Proto.schemeStyle).text + " · Intensität " + Proto.intensityName(Proto.intensity) }
                    }
                }
            }
        }

        // ---- gallery ----
        Column {
            width: parent.width
            spacing: 12
            Item {
                width: parent.width; height: 40
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Repeater {
                        model: [{ id: "all", label: "Alle", icon: "" }, { id: "image", label: "Bilder", icon: "image" }, { id: "live", label: "Live", icon: "motion_photos_on" }, { id: "engine", label: "Wallpaper Engine", icon: "movie" }]
                        Chip {
                            required property var modelData
                            text: modelData.label + "  " + page.walls.filter(w => modelData.id === "all" || w.kind === modelData.id).length
                            icon: modelData.icon
                            selected: page.filter === modelData.id
                            onClicked: page.filter = modelData.id
                        }
                    }
                }
                Row {
                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    Button { variant: "text"; icon: "wallpaper"; text: "Schnellwahl · Super + W"; onClicked: { Proto.screen = "walls"; Proto.page = "screens" } }
                    Button { variant: "tonal"; icon: "add_photo_alternate"; text: "Hinzufügen"
                        onClicked: page.Window.window.snack("Dateiauswahl öffnen (im Prototyp nicht verbunden)") }
                }
            }
            Flow {
                id: gallery
                width: parent.width
                spacing: 12
                readonly property int cols: Math.max(2, Math.floor((width + spacing) / (236 + spacing)))
                readonly property real tileW: (width - spacing * (cols - 1)) / cols
                Repeater {
                    model: page.shown
                    Interactive {
                        id: wt
                        required property var modelData
                        readonly property bool on: Proto.wallpaperKey ? Proto.wallpaperKey === page.keyOf(modelData) : Proto.wallpaper === modelData.thumb
                        width: gallery.tileW
                        height: width * 9 / 16 + 40
                        restRadius: on ? Md.cornerXL : Md.cornerL
                        pressedRadius: Md.cornerM
                        color: on ? Md.primaryContainer : "transparent"
                        ink: Md.surfaceInk
                        showLayer: false
                        Behavior on restRadius { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                        onClicked: { Proto.wallpaper = page.shownOf(modelData); Proto.wallpaperKey = page.keyOf(modelData); Proto.wallpaperName = modelData.name; Proto.wallPick = 0 }
                        Rectangle {
                            id: thumb
                            x: wt.on ? 6 : 0; y: x
                            width: parent.width - 2 * x
                            height: (parent.width - 2 * x) * 9 / 16
                            radius: wt.on ? Md.cornerL : Md.cornerL
                            color: Md.surfaceContainerHigh
                            layer.enabled: true
                            layer.effect: RoundMask { radius: thumb.radius }
                            Image {
                                anchors.fill: parent
                                source: "file://" + page.shownOf(wt.modelData)
                                sourceSize.width: 400
                                cache: false
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                scale: wt.hovered ? 1.06 : 1
                                Behavior on scale { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                            }
                            Rectangle { anchors.fill: parent; color: Md.surfaceInk; opacity: wt.pressed ? 0.12 : wt.hovered ? 0.06 : 0 }
                            Rectangle {   // kind badge
                                visible: wt.modelData.kind !== "image"
                                anchors { left: parent.left; top: parent.top; margins: 8 }
                                width: kb.implicitWidth + 16; height: 24; radius: 12
                                color: Md.alpha(Md.inverseSurface, 0.85)
                                Row { id: kb; anchors.centerIn: parent; spacing: 4
                                    Icon { name: wt.modelData.kind === "live" ? "motion_photos_on" : "movie"; size: 14; filled: true; color: Md.inverseSurfaceInk; anchors.verticalCenter: parent.verticalCenter }
                                    Txt { role: "labelSmall"; color: Md.inverseSurfaceInk; anchors.verticalCenter: parent.verticalCenter
                                        text: (wt.modelData.kind === "live" ? "Live" : wt.modelData.type === "scene" ? "Szene" : wt.modelData.type === "video" ? "Video" : "Engine")
                                            + (wt.modelData.kind === "engine" && wt.modelData.changed > 0 ? " · angepasst" : "") } }
                            }
                            Rectangle {
                                visible: wt.on
                                anchors { right: parent.right; top: parent.top; margins: 8 }
                                width: 28; height: 28; radius: 14; color: Md.primary
                                Icon { anchors.centerIn: parent; name: "check"; size: 18; color: Md.primaryInk }
                            }
                        }
                        Txt {
                            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12; bottomMargin: 10 }
                            role: "labelLarge"; emphasized: wt.on
                            text: wt.modelData.name; elide: Text.ElideRight
                            color: wt.on ? Md.primaryContainerInk : Md.surfaceInk
                        }
                    }
                }
            }
        }

        ListGroup {
            width: parent.width
            title: "Optionen"
            ListItem {
                icon: "dark_mode"; accent: 4; lobes: 5; headline: "Design"; supporting: "Hell, dunkel oder nach Sonnenstand"
                trailing: Component { Segmented {
                    options: [{ id: "light", label: "Hell", icon: "light_mode" }, { id: "dark", label: "Dunkel", icon: "dark_mode" }]
                    value: Proto.dark ? "dark" : "light"
                    onPicked: id => Proto.dark = id === "dark" } }
            }
            ListItem { icon: "format_paint"; accent: 2; lobes: 8; headline: "Apps einfärben"; supporting: "GTK- und Qt-Apps bekommen dieselben Farben"; toggle: true; checked: true }
            ListItem { icon: "interests"; accent: 5; lobes: 9; headline: "Symbole"; supporting: "Aus „Apps & Start“ hierher gezogen"; value: "Papirus"; chevron: true }
            ListItem { icon: "nightlight"; accent: 4; lobes: 8; headline: "Nachtlicht"; supporting: "Wärmerer Bildschirm von 19:00 bis 7:00"; toggle: true; checked: false }
            ListItem { icon: "pause_circle"; accent: 1; lobes: 4; headline: "Live-Hintergrund pausieren"; supporting: "Bei Vollbild, Spielen und im Akkubetrieb"; toggle: true; checked: true }
            ListItem { icon: "monitor"; accent: 3; lobes: 0; headline: "Pro Bildschirm"; supporting: "Jedem Monitor einen eigenen Hintergrund geben"; chevron: true; onClicked: page.Window.window.snack("Pro Bildschirm (im Prototyp nicht gebaut)") }
        }
        // ---- Steam Workshop for Wallpaper Engine ----
        Column {
            width: parent.width
            spacing: 12
            Item {
                width: parent.width; height: 40
                Txt { x: 4; anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: "Steam Workshop · Wallpaper Engine" }
                Button { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; variant: "text"; icon: "storefront"; text: "Workshop ansehen"
                    onClicked: { Proto.wallTab = "workshop"; Proto.screen = "walls"; Proto.page = "screens" } }
            }
            ListGroup {
                width: parent.width
                ListItem { icon: "key"; accent: 3; lobes: 6; headline: "Steam-Web-API-Schlüssel"
                    supporting: "Nur für die Suche. Kostenlos auf steamcommunity.com/dev/apikey, gespeichert im Schlüsselbund."
                    value: "Nicht eingerichtet"; chevron: true
                    onClicked: page.Window.window.snack("Eingabe des Schlüssels (im Prototyp nicht verbunden)") }
                ListItem { icon: "verified_user"; accent: 2; lobes: 5; headline: "Nur Inhalte für Jedermann"
                    supporting: "Gilt für die Suche und für die Abos in der Auswahl"; toggle: true; checked: page.ws.everyone
                    onClicked: page.ws = Object.assign({}, page.ws, { everyone: !page.ws.everyone }) }
                ListItem { icon: "aspect_ratio"; accent: 1; lobes: 9; headline: "Passend zum Bildschirm"
                    supporting: "Nur Hintergründe, die zur Auflösung des gewählten Bildschirms passen"; toggle: true; checked: page.ws.fit
                    onClicked: page.ws = Object.assign({}, page.ws, { fit: !page.ws.fit }) }
                ListItem { icon: "folder"; accent: 4; lobes: 7; headline: "Workshop-Ordner"
                    supporting: "Hier legt Steam die Abos ab; Voidline liest nur"
                    value: Proto.engineItems.length + " Abos"; chevron: true }
            }
        }
    }
}
