import Quickshell
import Quickshell.Io
import QtQuick
import qs.widgets

// Hintergrund wählen (new, Super + W): a sheet over the bottom of the
// screen, the desktop above it stays in sight and shows the picture in focus
// at once, so you see it with your windows and widgets before you take it.
// Top right: the screens as they are arranged – one, several or all get the
// picture. Right: the colours the picture gives, the one picked becomes the
// accent. Nothing changes until "Übernehmen"; Esc goes back to what was.
// The list is read from the system (bundled pictures, live wallpapers,
// Wallpaper Engine); applying is simulated. The Workshop tab searches the
// Steam Workshop of Wallpaper Engine (needs a Steam Web API key; not called
// here): your subscriptions from disk, results as empty slots, subscribing
// is left to Steam. Only items rated for everyone, sized for the screen.
Item {
    id: w
    width: 1920; height: 1200

    property var files: []
    readonly property var walls: files.concat(Proto.engineItems)
    readonly property string filter: Proto.wallTab
    readonly property bool ws: filter === "workshop"
    readonly property var shown: walls.filter(x => filter === "all" || filter === "workshop" || x.kind === filter)
    property int focusAt: Math.max(0, shown.findIndex(x => x.thumb === Proto.wallpaper || (x.dir && x.dir === Proto.wallpaperKey)))
    readonly property var cur: shown.length ? shown[Math.min(focusAt, shown.length - 1)] : null
    function pic(x) { return !x ? "" : x.kind === "engine" ? Proto.engineShown(x) : x.thumb }
    property var targets: ["*"]
    function aimed(n) { return targets.includes("*") || targets.includes(n) }
    function aim(n) {
        if (n === "*") { targets = ["*"]; return }
        let t = targets.includes("*") ? [] : targets.slice()
        t = t.includes(n) ? t.filter(x => x !== n) : t.concat([n])
        targets = t.length === 0 || t.length === Proto.monitors.length ? ["*"] : t
    }
    property int colourAt: 0
    property bool takeColour: true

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
        stdout: StdioCollector { onStreamFinished: w.files = text.split("\n").filter(l => l).map(l => JSON.parse(l)) }
    }
    // Workshop: rating and tags of the items you have, from their
    // project.json (read-only). Mature ones stay out unless asked for.
    property var meta: ({})
    Process {
        running: Proto.engineItems.length > 0
        command: ["python3", "-I", "-c", `
import json, sys
for d in sys.argv[1:]:
    try: p = json.load(open(d.rstrip("/") + "/project.json"))
    except Exception: continue
    print(json.dumps({"dir": d, "rating": p.get("contentrating") or "", "tags": p.get("tags") or [], "type": (p.get("type") or "").lower()}))
`].concat(Proto.engineItems.map(i => i.dir))
        stdout: StdioCollector { onStreamFinished: { const m = {}; for (const l of text.split("\n")) { if (!l) continue; const o = JSON.parse(l); m[o.dir] = o } w.meta = m } }
    }
    readonly property var subscribed: Proto.engineItems.filter(i => (meta[i.dir] || {}).rating === "Everyone")
    readonly property var aimSize: { const m = Proto.monitors.find(x => targets.includes("*") ? x.primary : targets.includes(x.name)) || Proto.monitors[0]; return m.w + " × " + m.h }

    // The colours of the picture in focus (as Proto does for the wallpaper).
    ColorQuantizer {
        id: quant
        source: w.pic(w.cur) ? "file://" + w.pic(w.cur) : ""
        depth: 4
        rescaleSize: 96
    }
    readonly property var colours: {
        const cs = quant.colors.map(c => ({ c: c, l: Md.lchOf(c) })).filter(x => x.l.l > 12 && x.l.l < 94 && x.l.c > 10)
        cs.sort((a, b) => b.l.c - a.l.c)
        const out = []
        for (const x of cs) {
            if (out.every(o => { const d = Math.abs(o.l.h - x.l.h); return Math.min(d, 360 - d) > 30 })) out.push(x)
            if (out.length === 4) break
        }
        const res = out.map(x => x.c)
        if (out.length) for (const turn of [60, 180, 300]) {
            if (res.length >= 4) break
            const b = out[0].l
            res.push(Md.tone({ h: (b.h + turn) % 360, c: Math.max(b.c, 30) }, Math.max(40, Math.min(70, b.l))))
        }
        return res
    }

    // ---- the desktop, showing the picture in focus ----
    Rectangle { anchors.fill: parent; color: Md.surfaceContainerLowest }
    Image {
        anchors.fill: parent
        source: w.pic(w.cur) ? "file://" + w.pic(w.cur) : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1920
        asynchronous: true
    }
    NewBar { anchors.fill: parent; h: 52 }
    Rectangle {
        anchors { right: parent.right; rightMargin: 40 }
        y: 80
        width: pv.implicitWidth + 32; height: 44; radius: 22
        color: Md.alpha(Md.inverseSurface, 0.9)
        Row { id: pv; anchors.centerIn: parent; spacing: 10
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "visibility"; size: 20; color: Md.inverseSurfaceInk }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: Md.inverseSurfaceInk; text: Proto.t("Vorschau · noch nicht übernommen") } }
    }

    // ---- the sheet ----
    Rectangle {
        id: sheet
        x: 32; y: w.ws ? 372 : 640
        width: parent.width - 64; height: w.ws ? 796 : 528
        Behavior on y { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
        Behavior on height { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
        radius: 44
        color: Md.alpha(Md.surfaceContainerLow, 0.97)
        readonly property real side: 420

        // header: title, kinds, search
        Row {
            x: 40; y: 32
            spacing: 12
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineSmall"; text: Proto.t("Hintergrund"); rightPadding: 16 }
            Repeater {
                model: [{ id: "all", label: Proto.t("Alle") }, { id: "image", label: Proto.t("Bilder") }, { id: "live", label: "Live" }, { id: "engine", label: "Wallpaper Engine" }, { id: "workshop", label: "Workshop", icon: "storefront" }]
                Interactive {
                    id: ft
                    required property var modelData
                    readonly property bool on: w.filter === modelData.id
                    readonly property int n: modelData.id === "workshop" ? -1 : w.walls.filter(x => modelData.id === "all" || x.kind === modelData.id).length
                    anchors.verticalCenter: parent.verticalCenter
                    width: ftRow.implicitWidth + 36; height: 48
                    restRadius: on ? Md.cornerL : 24; pressedRadius: Md.cornerM
                    color: on ? Md.secondaryContainer : Md.surfaceContainerHigh
                    onClicked: { Proto.wallTab = modelData.id; w.focusAt = 0 }
                    Row { id: ftRow; anchors.centerIn: parent; spacing: 8
                        Icon { visible: ft.on || !!ft.modelData.icon; anchors.verticalCenter: parent.verticalCenter; name: ft.on ? "check" : ft.modelData.icon || ""; size: 20; color: ft.on ? Md.secondaryContainerInk : Md.surfaceInk }
                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: ft.modelData.label; color: ft.on ? Md.secondaryContainerInk : Md.surfaceInk }
                        Txt { visible: ft.n >= 0; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: String(ft.n); color: ft.on ? Md.secondaryContainerInk : Md.surfaceVariantInk; opacity: 0.7 } }
                }
            }
            Rectangle {
                visible: !w.ws
                anchors.verticalCenter: parent.verticalCenter
                width: 300; height: 48; radius: 24
                color: Md.surfaceContainerHighest
                Row { x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                    Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: Md.surfaceVariantInk }
                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.surfaceVariantInk; text: Proto.t("Suchen") } }
            }
        }

        // which screens: drawn as they are arranged
        Txt { x: sheet.width - sheet.side; y: 60; role: "titleMedium"; text: Proto.t("Für") }
        Item {
            id: aimBox
            x: sheet.width - sheet.side + 44; y: 24
            width: sheet.side - 84; height: 100
            readonly property var mons: Proto.monitors
            readonly property var sizes: mons.map(m => Proto.size(m))
            readonly property var bounds: {
                let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
                mons.forEach((m, i) => { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + sizes[i].w); y1 = Math.max(y1, m.y + sizes[i].h) })
                return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
            }
            readonly property real area: width - allBtn.width - 16
            readonly property real k: Math.min(area / bounds.w, height / bounds.h)
            Repeater {
                model: aimBox.mons
                Interactive {
                    id: mb
                    required property var modelData
                    required property int index
                    readonly property bool on: w.aimed(modelData.name)
                    x: (aimBox.area - aimBox.bounds.w * aimBox.k) / 2 + (modelData.x - aimBox.bounds.x) * aimBox.k + 2
                    y: (aimBox.height - aimBox.bounds.h * aimBox.k) / 2 + (modelData.y - aimBox.bounds.y) * aimBox.k + 2
                    width: aimBox.sizes[index].w * aimBox.k - 4; height: aimBox.sizes[index].h * aimBox.k - 4
                    restRadius: Md.cornerS; pressedRadius: Md.cornerXS
                    color: on ? Md.primary : Md.surfaceContainerHighest
                    onClicked: w.aim(modelData.name)
                    Txt { anchors.centerIn: parent; role: "labelMedium"; text: mb.modelData.name; color: mb.on ? Md.primaryInk : Md.surfaceVariantInk
                        rotation: mb.modelData.turn % 180 ? -90 : 0 }
                }
            }
            Interactive {
                id: allBtn
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: 76; height: 48
                restRadius: w.targets.includes("*") ? Md.cornerL : 24; pressedRadius: Md.cornerM
                color: w.targets.includes("*") ? Md.secondaryContainer : Md.surfaceContainerHigh
                onClicked: w.aim("*")
                Txt { anchors.centerIn: parent; role: "titleSmall"; text: Proto.t("Alle"); color: w.targets.includes("*") ? Md.secondaryContainerInk : Md.surfaceInk }
            }
        }

        // the pictures: a carousel, the one in focus large
        Item {
            id: lane
            visible: !w.ws
            x: 0; y: 108
            width: sheet.width - sheet.side; height: 340
            clip: true
            readonly property real small: 300
            readonly property real big: 440
            readonly property real gap: 16
            Row {
                spacing: lane.gap
                x: 40 - Math.max(0, w.focusAt - 1) * (lane.small + lane.gap)
                Behavior on x { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate } }
                Repeater {
                    model: w.shown
                    Item {
                        id: th
                        required property var modelData
                        required property int index
                        readonly property bool on: index === w.focusAt
                        width: on ? lane.big : lane.small
                        height: 340
                        Behavior on width { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate } }
                        Interactive {
                            id: pic
                            y: th.on ? 0 : (th.width * 9 / 16 * (lane.big / lane.small) - th.width * 9 / 16) / 2
                            width: parent.width; height: width * 9 / 16
                            restRadius: th.on ? Md.cornerXXL : Md.cornerXL; pressedRadius: Md.cornerL
                            color: Md.surfaceContainerHigh
                            onClicked: w.focusAt = th.index
                            Behavior on y { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate } }
                            Item {
                                anchors.fill: parent
                                layer.enabled: true
                                layer.effect: RoundMask { radius: pic.radius }
                                Image { anchors.fill: parent; source: w.pic(th.modelData) ? "file://" + w.pic(th.modelData) : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 480; asynchronous: true }
                            }
                            Rectangle {
                                anchors.fill: parent; anchors.margins: -7
                                radius: pic.radius + 7
                                color: "transparent"
                                border.width: th.on ? 5 : 0; border.color: Md.primary
                            }
                            Rectangle {   // kind badge
                                visible: th.modelData.kind !== "image"
                                x: 14; y: 14
                                width: kb.implicitWidth + 22; height: 32; radius: 16
                                color: Md.alpha(Md.inverseSurface, 0.88)
                                Row { id: kb; anchors.centerIn: parent; spacing: 6
                                    Icon { anchors.verticalCenter: parent.verticalCenter; name: th.modelData.kind === "engine" ? "deployed_code" : "play_circle"; filled: true; size: 18; color: Md.inverseSurfaceInk }
                                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelMedium"; color: Md.inverseSurfaceInk; text: th.modelData.kind === "engine" ? "Engine" : "Live" } }
                            }
                        }
                        Txt {
                            y: pic.y + pic.height + 14
                            width: parent.width
                            elide: Text.ElideRight
                            role: th.on ? "titleMedium" : "titleSmall"
                            color: th.on ? Md.surfaceInk : Md.surfaceVariantInk
                            text: th.modelData.name || Proto.t("Ohne Namen")
                        }
                    }
                }
            }
        }

        // right: colours from the picture, the engine's own settings, apply
        Column {
            visible: !w.ws
            x: sheet.width - sheet.side; y: 150
            width: sheet.side - 40
            spacing: 16
            Txt { role: "titleMedium"; text: Proto.t("Farben aus dem Bild") }
            Row {
                spacing: 14
                Repeater {
                    model: w.colours
                    Interactive {
                        id: sw
                        required property var modelData
                        required property int index
                        readonly property bool on: w.takeColour && w.colourAt === index
                        width: 72; height: 72
                        restRadius: on ? Md.cornerL : 36; pressedRadius: Md.cornerM
                        color: modelData
                        onClicked: { w.colourAt = index; w.takeColour = true }
                        Icon { visible: sw.on; anchors.centerIn: parent; name: "check"; size: 30; color: Md.lchOf(sw.modelData).l > 60 ? "#1a1a1a" : "#ffffff" }
                    }
                }
            }
            Rectangle {
                width: parent.width; height: 64; radius: Md.cornerL
                color: Md.surfaceContainerHigh
                Txt { x: 20; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: Proto.t("Akzent aus dem Bild") }
                Switch { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; checked: w.takeColour; onToggled: w.takeColour = !w.takeColour }
            }
            Flow {
                visible: !!w.cur && w.cur.kind === "engine"
                width: parent.width; spacing: 8
                Chip { icon: "volume_off"; text: Proto.t("Ton aus"); selected: true }
                Chip { icon: "speed"; text: Proto.t("Bildrate frei"); selected: true }
                Chip { icon: "tune"; text: Proto.t("Mehr") }
            }
            Txt {
                visible: !w.cur || w.cur.kind !== "engine"
                width: parent.width; wrapMode: Text.WordWrap
                role: "bodyMedium"; color: Md.surfaceVariantInk
                text: w.targets.includes("*") ? Proto.t("Für alle Bildschirme.") : Proto.t("Nur für ") + w.targets.join(Proto.t(" und ")) + Proto.t("; die anderen behalten ihr Bild.")
            }
        }
        // ---- Steam Workshop for Wallpaper Engine ----
        Item {
            id: wsView
            visible: w.ws
            x: 40; y: 100
            width: sheet.width - sheet.side - 80; height: sheet.height - 200
            Row {
                spacing: 12
                Rectangle {
                    width: 560; height: 52; radius: 26
                    color: Md.surfaceContainerHighest
                    Row { x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: Md.surfaceVariantInk }
                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.surfaceVariantInk; text: Proto.t("Im Workshop suchen") } }
                }
                Segmented {
                    anchors.verticalCenter: parent.verticalCenter
                    value: "top"
                    options: [{ id: "top", label: Proto.t("Beliebt"), icon: "trending_up" }, { id: "new", label: Proto.t("Neu"), icon: "new_releases" }, { id: "subs", label: Proto.t("Meiste Abos"), icon: "group" }]
                }
            }
            Flow {
                y: 68; width: parent.width
                spacing: 8
                Chip { text: Proto.t("Szene"); selected: true }
                Chip { text: "Video"; selected: true }
                Chip { text: "Web" }
                Rectangle { width: 1; height: 32; color: Md.outlineVariant }
                Repeater {
                    model: ["Anime", Proto.t("Spiele"), Proto.t("Natur"), "Retro", Proto.t("Technik"), Proto.t("Abstrakt"), "Pixel"]
                    Chip { required property string modelData; text: modelData }
                }
                Rectangle { width: 1; height: 32; color: Md.outlineVariant }
                Chip { icon: "verified_user"; text: Proto.t("Nur für Jedermann"); selected: true }
                Chip { icon: "aspect_ratio"; text: Proto.t("Passt zu ") + w.aimSize; selected: true }
            }
            component Tile: Column {
                property string img: ""
                property string title: ""
                property string type: ""
                property bool mine: false
                spacing: 8
                width: 248
                Rectangle {
                    id: tf
                    width: 248; height: 140
                    radius: Md.cornerXL
                    color: Md.surfaceContainer
                    Item {
                        anchors.fill: parent
                        visible: parent.parent.img !== ""
                        layer.enabled: true; layer.effect: RoundMask { radius: Md.cornerXL }
                        Image { anchors.fill: parent; source: tf.parent.img ? "file://" + tf.parent.img : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 400; asynchronous: true }
                    }
                    Canvas {
                        visible: tf.parent.img === ""
                        anchors.fill: parent
                        onPaint: { const c = getContext("2d"); c.reset(); c.setLineDash([10, 8]); c.lineWidth = 2; c.strokeStyle = Md.outline; c.beginPath(); c.roundedRect(1, 1, width - 2, height - 2, 28, 28); c.stroke() }
                    }
                    Icon { visible: tf.parent.img === ""; anchors.centerIn: parent; name: "storefront"; size: 32; color: Md.surfaceVariantInk; opacity: 0.7 }
                    Rectangle {
                        visible: tf.parent.type !== ""
                        x: 10; y: 10; width: tt.implicitWidth + 18; height: 28; radius: 14
                        color: Md.alpha(Md.inverseSurface, 0.88)
                        Txt { id: tt; anchors.centerIn: parent; role: "labelMedium"; color: Md.inverseSurfaceInk; text: ({ scene: Proto.t("Szene"), video: "Video", web: "Web" })[tf.parent.type] || tf.parent.type }
                    }
                    Rectangle {
                        anchors { right: parent.right; bottom: parent.bottom; margins: 10 }
                        width: sb.implicitWidth + 24; height: 32; radius: 16
                        color: tf.parent.mine ? Md.secondaryContainer : Md.primary
                        opacity: tf.parent.img === "" ? 0.45 : 1
                        Row { id: sb; anchors.centerIn: parent; spacing: 6
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: tf.parent.mine ? "check" : "add"; size: 18; color: tf.parent.mine ? Md.secondaryContainerInk : Md.primaryInk }
                            Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: tf.parent.mine ? Md.secondaryContainerInk : Md.primaryInk; text: tf.parent.mine ? Proto.t("Abonniert") : Proto.t("Abonnieren") } }
                    }
                }
                Txt { width: parent.width; elide: Text.ElideRight; role: "titleSmall"; color: parent.img ? Md.surfaceInk : Md.surfaceVariantInk; text: parent.title }
            }
            Txt { y: 132; role: "titleMedium"; text: Proto.t("Abonniert · ") + w.subscribed.length }
            Row {
                y: 166
                spacing: 16
                Repeater {
                    model: w.subscribed.slice(0, 5)
                    Tile { required property var modelData; img: Proto.engineShown(modelData); title: modelData.name || Proto.t("Ohne Namen"); type: (w.meta[modelData.dir] || {}).type || ""; mine: true }
                }
            }
            Txt { y: 368; role: "titleMedium"; text: Proto.t("Im Workshop · Beliebt") }
            Row {
                y: 402
                spacing: 16
                Repeater {
                    model: 5
                    Tile { title: Proto.t("Ergebnis der Suche") }
                }
            }
        }
        Column {
            visible: w.ws
            x: sheet.width - sheet.side; y: 150
            width: sheet.side - 40
            spacing: 16
            Rectangle {
                width: parent.width; height: wsSetup.height + 56
                radius: Md.cornerXL
                color: Md.tertiaryContainer
                Column {
                    id: wsSetup
                    x: 28; y: 28; width: parent.width - 56
                    spacing: 14
                    Blob { size: 56; lobes: 9; fill: Md.tertiary
                        Icon { anchors.centerIn: parent; name: "key"; size: 28; color: Md.tertiaryInk } }
                    Txt { role: "titleLarge"; color: Md.tertiaryContainerInk; text: Proto.t("Workshop-Suche einrichten") }
                    Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.tertiaryContainerInk
                        text: Proto.t("Zum Suchen braucht Voidline einen Steam-Web-API-Schlüssel (steamcommunity.com/dev/apikey). Deine Abos oben kommen ohne ihn aus.") }
                    Button { variant: "filled"; icon: "settings"; text: Proto.t("In Hintergrund & Farben") }
                }
            }
            Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.surfaceVariantInk
                text: Proto.t("Abonnieren und Herunterladen macht Steam selbst. Sobald Steam ein Paket geladen hat, steht es oben unter „Abonniert“ und lässt sich wie jeder Hintergrund übernehmen.") }
        }

        Row {
            anchors { right: parent.right; rightMargin: 40; bottom: parent.bottom; bottomMargin: 32 }
            spacing: 12
            Button { variant: "text"; text: w.ws ? Proto.t("In Steam öffnen") : Proto.t("Abbrechen"); size: "medium" }
            Button { variant: "filled"; icon: "check"; text: Proto.t("Übernehmen"); size: "medium" }
        }
        Txt {
            x: 40; anchors.bottom: parent.bottom; anchors.bottomMargin: 44
            role: "titleSmall"; color: Md.surfaceVariantInk
            text: w.ws ? Proto.t("Tippen sucht  ·  Enter abonniert  ·  Tab Bildschirm  ·  Esc zurück") : Proto.t("← → wählen  ·  Enter übernehmen  ·  Tab Bildschirm  ·  Esc zurück")
        }
    }
}
