import QtQuick
import qs.widgets

// Widgets. Top: the live desktop – your wallpaper, the redesigned bar and
// the real widgets on it (live data), at a fraction of their size; drag
// them, click one to change it. Then how all widgets look (Material 3
// Expressive by default, liquid glass behind an experimental flag), the
// gallery of every widget in its true design, and the bar with its widgets.
// Placement, variants and looks are simulated.
Scroller {
    id: page
    maxWidth: 1400
    readonly property bool wide: bodyWidth >= 980
    readonly property var kinds: ({
        clock: { file: "WClock.qml", icon: "schedule", name: "Uhr", text: "Große Ziffern, Datum", variants: [{ id: "stacked", label: "Gestapelt" }, { id: "line", label: "Block" }, { id: "analog", label: "Zeiger" }, { id: "minimal", label: "Schlicht" }],
            opts: [{ id: "date", label: "Datum", icon: "today", only: ["stacked", "line", "minimal"] }, { id: "duo", label: "Zweifarbig", icon: "contrast", only: ["stacked"] }, { id: "seconds", label: "Sekunden", icon: "timer", only: ["line", "analog"] }] },
        storage: { file: "WStorage.qml", icon: "hard_drive", name: "Speicher", text: "Frei und belegt", variants: [{ id: "pill", label: "Pille" }, { id: "ring", label: "Ring" }, { id: "drives", label: "Alle Laufwerke" }],
            opts: [{ id: "percent", label: "Prozent", icon: "percent", only: ["pill"] }, { id: "used", label: "Belegt", icon: "data_usage", only: ["pill"] }] },
        system: { file: "WSystem.qml", icon: "monitoring", name: "Systemlast", text: "CPU, Speicher, Wärme", variants: [{ id: "rows", label: "Zeilen" }, { id: "rings", label: "Ringe" }, { id: "graph", label: "Verlauf" }],
            opts: [{ id: "cpu", label: "CPU", icon: "memory" }, { id: "memory", label: "Speicher", icon: "memory_alt" }, { id: "temp", label: "Wärme", icon: "device_thermostat" }], atLeastOne: true },
        weather: { file: "WWeather.qml", icon: "partly_cloudy_day", name: "Wetter", text: "Hoch und Tief, Tage", variants: [{ id: "highlow", label: "Hoch/Tief" }, { id: "now", label: "Jetzt" }, { id: "pill", label: "Pille" }, { id: "days", label: "3 Tage" }],
            opts: [{ id: "place", label: "Ort", icon: "location_on", only: ["highlow", "now", "pill", "days"] }, { id: "range", label: "Hoch und Tief", icon: "swap_vert", only: ["now", "pill"] }] },
        media: { file: "WMedia.qml", icon: "music_note", name: "Wiedergabe", text: "Cover, Welle, Steuerung", variants: [{ id: "wide", label: "Breit" }, { id: "square", label: "Quadrat" }, { id: "pill", label: "Pille" }, { id: "cover", label: "Cover" }],
            opts: [{ id: "wave", label: "Welle", icon: "graphic_eq" }] },
        record: { file: "WRecord.qml", icon: "radio_button_checked", name: "Aufnahme", text: "Bildschirm oder OBS", variants: [{ id: "pill", label: "Pille" }, { id: "panel", label: "Panel" }, { id: "tile", label: "Kachel" }],
            opts: [{ id: "mic", label: "Mikrofon", icon: "mic" }, { id: "audio", label: "Systemton", icon: "volume_up" }, { id: "cursor", label: "Mauszeiger", icon: "arrow_selector_tool", def: false, only: ["panel"] }] },
        agenda: { file: "WAgenda.qml", icon: "event", name: "Termine", text: "Heute und als Nächstes", variants: [{ id: "today", label: "Heute" }, { id: "list", label: "Liste" }] },
        month: { file: "WMonth.qml", icon: "calendar_month", name: "Monat", text: "Kalender, heute als Keks", variants: [{ id: "month", label: "Monat" }, { id: "week", label: "Woche" }] },
        network: { file: "WSmall.qml", icon: "lan", name: "Netzwerk", text: "Verbindung", variants: [{ id: "pill", label: "Pille" }, { id: "tile", label: "Kachel" }] },
        sound: { file: "WSmall.qml", icon: "volume_up", name: "Ton", text: "Lautstärke als Regler", variants: [{ id: "pill", label: "Pille" }, { id: "tile", label: "Kachel" }] },
        power: { file: "WSmall.qml", icon: "bolt", name: "Energiemodus", text: "Sparen bis Leistung", variants: [{ id: "pill", label: "Pille" }, { id: "tile", label: "Kachel" }] },
        phone: { file: "WSmall.qml", icon: "smartphone", name: "Handy", text: "Akku, koppeln", variants: [{ id: "pill", label: "Pille" }, { id: "tile", label: "Kachel" }] },
        timer: { file: "WSmall.qml", icon: "timer", name: "Timer", text: "Countdown mit einem Klick", variants: [{ id: "pill", label: "Pille" }, { id: "tile", label: "Kachel" }] }
    })
    // Each widget lives on one screen (s) and holds on to a corner or edge
    // of it (a: t/m/b + l/c/r, dx/dy from there); all = on every screen.
    property var placed: [
        { id: "clock", s: "DP-3", a: "tl", dx: 150, dy: 160, v: "stacked" },
        { id: "storage", s: "DP-3", a: "tr", dx: 90, dy: 130, v: "pill" },
        { id: "system", s: "DP-3", a: "tr", dx: 90, dy: 250, v: "rows", o: { memory: false } },
        { id: "media", s: "DP-3", a: "bl", dx: 150, dy: 90, v: "wide" },
        { id: "weather", s: "DP-2", a: "tr", dx: 70, dy: 110, v: "highlow", o: { place: false } },
        { id: "month", s: "HDMI-A-1", a: "tc", dx: 0, dy: 150, v: "month" },
        { id: "agenda", s: "HDMI-A-1", a: "bc", dx: 0, dy: 120, v: "today" }
    ]
    readonly property string mainScreen: (Proto.monitors.find(m => m.primary) || Proto.monitors[0]).name
    function fresh(id) { return { id: id, s: mainScreen, a: "mc", dx: 0, dy: 0, v: (kinds[id].variants[0] || {}).id || "" } }
    function setEntry(change) { placed = placed.map(p => p.id === chosen ? Object.assign({}, p, change) : p) }
    readonly property var anchorWords: ({ tl: "die Ecke oben links", tc: "die Mitte oben", tr: "die Ecke oben rechts", ml: "die Mitte links", mc: "die Mitte", mr: "die Mitte rechts",
        bl: "die Ecke unten links", bc: "die Mitte unten", br: "die Ecke unten rechts" })
    function screenWord(n) { const m = Proto.monitors.find(x => x.name === n); return m ? n + " (" + m.model + ")" : n }
    property string chosen: "clock"
    Connections {
        target: Proto
        function onWidgetPickChanged() {
            const id = Proto.widgetPick
            if (!page.kinds[id]) return
            if (!page.placed.some(p => p.id === id)) page.placed = page.placed.concat([page.fresh(id)])
            page.chosen = id
        }
        function onWidgetVarChanged() { if (Proto.widgetVar) page.setVariant(Proto.widgetVar) }
        function onWidgetOptChanged() { const p = Proto.widgetOpt.split("="); if (p.length === 2) page.setOpt(p[0], p[1] === "1") }
    }
    readonly property var chosenEntry: placed.find(p => p.id === chosen) || null
    function setVariant(v) { placed = placed.map(p => p.id === chosen ? Object.assign({}, p, { v: v }) : p) }
    function props(id, v, opts) { const o = v ? { variant: v } : {}; if (kinds[id].file === "WSmall.qml") o.kind = id; o.opts = opts || {}; return o }
    // The switches that mean something for the chosen widget's variant.
    readonly property var chosenOpts: (kinds[chosen].opts || []).filter(d => !d.only || (chosenEntry && d.only.includes(chosenEntry.v)))
    function optOn(entry, d) { const o = (entry && entry.o) || {}; return o[d.id] !== undefined ? o[d.id] : d.def !== false }
    function setOpt(id, val) {
        const k = kinds[chosen]
        const cur = Object.assign({}, (chosenEntry && chosenEntry.o) || {})
        cur[id] = val
        if (k.atLeastOne && !k.opts.some(d => cur[d.id] !== undefined ? cur[d.id] : d.def !== false)) return false
        placed = placed.map(p => p.id === chosen ? Object.assign({}, p, { o: cur }) : p)
        return true
    }
    property var barZones: ({
        left: ["vclock"],
        center: ["launcher", "dots"],
        right: ["record", "media", "system", "weather", "tray", "status"]
    })
    property string barHover: ""
    function inBar(k) { return ["left", "center", "right"].some(z => barZones[z].includes(k)) }
    function toggleBar(k) {
        const z = Object.assign({}, barZones)
        if (inBar(k)) for (const n of ["left", "center", "right"]) z[n] = z[n].filter(x => x !== k)
        else z.right = z.right.filter(x => x !== "tray" && x !== "status").concat([k, "tray", "status"])
        barZones = z
    }

    Column {
        width: parent.width
        spacing: 32

        // ---- live desktop: every screen ----
        MultiDesk {
            id: desk
            page: page
            width: parent.width
            height: implicitHeight
        }

        Grid {
            id: top
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 24
            readonly property real side: page.wide ? (width - columnSpacing) / 2 : width

            // ---- the chosen widget ----
            Card {
                width: top.side
                height: page.wide ? Math.max(screensCard.height, opts.height + 48) : opts.height + 48
                variant: "low"
                Column {
                    id: opts
                    x: 24; y: 24; width: parent.width - 48
                    spacing: 14
                    Row {
                        spacing: 12
                        Blob { size: 52; lobes: 9; fill: Md.primaryContainer
                            Icon { anchors.centerIn: parent; name: page.kinds[page.chosen].icon; filled: true; color: Md.primaryContainerInk } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            Txt { role: "titleLarge"; text: page.kinds[page.chosen].name }
                            Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: page.kinds[page.chosen].text }
                        }
                    }
                    Txt { visible: page.kinds[page.chosen].variants.length > 0; role: "labelLarge"; text: "Variante" }
                    Grid {
                        id: vg
                        width: parent.width
                        columns: page.kinds[page.chosen].variants.length > 4 ? 3 : 2; spacing: 8
                        Repeater {
                            model: page.kinds[page.chosen].variants
                            Interactive {
                                id: vt
                                required property var modelData
                                readonly property bool on: page.chosenEntry && page.chosenEntry.v === modelData.id
                                width: (vg.width - 8 * (vg.columns - 1)) / vg.columns; height: vg.columns > 2 ? 96 : 112
                                restRadius: on ? Md.cornerXL : Md.cornerM; pressedRadius: Md.cornerS
                                color: on ? Md.secondaryContainer : Md.surfaceContainerHigh
                                onClicked: page.setVariant(modelData.id)
                                Item {
                                    id: vs
                                    x: 8; y: 8; width: parent.width - 16; height: parent.height - 40
                                    Item {
                                        anchors.centerIn: parent
                                        width: vl.item ? vl.item.implicitWidth : 0; height: vl.item ? vl.item.implicitHeight : 0
                                        scale: vl.item ? Math.min(vs.width / width, vs.height / height) : 1
                                        Loader { id: vl; anchors.fill: parent; Component.onCompleted: setSource(page.kinds[page.chosen].file, page.props(page.chosen, vt.modelData.id, page.chosenEntry ? page.chosenEntry.o : {}))
                                            Binding { target: vl.item; property: "opts"; value: page.chosenEntry && page.chosenEntry.o ? page.chosenEntry.o : ({}); when: vl.item !== null } }
                                    }
                                }
                                Row { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 8 } spacing: 4
                                    Icon { visible: vt.on; name: "check"; size: 16; color: Md.secondaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                                    Txt { role: "labelLarge"; text: vt.modelData.label; color: vt.on ? Md.secondaryContainerInk : Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter } }
                            }
                        }
                    }
                    Txt { visible: page.chosenOpts.length > 0; role: "labelLarge"; text: page.kinds[page.chosen].atLeastOne ? "Anzeigen (mindestens eins)" : "Anzeigen" }
                    Flow {
                        visible: page.chosenOpts.length > 0
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: page.chosenOpts
                            Chip {
                                required property var modelData
                                text: modelData.label; icon: modelData.icon
                                selected: page.optOn(page.chosenEntry, modelData)
                                onClicked: if (!page.setOpt(modelData.id, !selected)) page.Window.window.snack("Eins muss an bleiben")
                            }
                        }
                    }
                    ListGroup {
                        width: parent.width
                        ListItem { color: Md.surfaceContainerHigh; icon: "lock"; accent: 4; lobes: 5; headline: "Sperrbildschirm"; toggle: true; checked: page.chosen === "media" || page.chosen === "clock" }
                        ListItem { color: Md.surfaceContainerHigh; icon: "pause_circle"; accent: 2; lobes: 4; headline: "Ruht bei Vollbild"; toggle: true; checked: true }
                    }
                    Button { variant: "text"; icon: "delete"; text: "Vom Desktop entfernen"
                        onClicked: { page.placed = page.placed.filter(p => p.id !== page.chosen); page.chosen = page.placed.length ? page.placed[0].id : "clock" } }
                }
            }

            // ---- where it is: screen, what it holds on to, every screen ----
            Card {
                id: screensCard
                width: top.side
                height: sc.height + 48
                variant: "low"
                Column {
                    id: sc
                    x: 24; y: 24; width: parent.width - 48
                    spacing: 14
                    Txt { role: "titleLarge"; text: "Bildschirm" }
                    Segmented {
                        width: parent.width; fill: true
                        value: page.chosenEntry ? (page.chosenEntry.all ? "*" : page.chosenEntry.s) : ""
                        options: Proto.monitors.map(m => ({ id: m.name, label: m.name, icon: m.turn % 180 ? "stay_current_portrait" : "desktop_windows" })).concat([{ id: "*", label: "Alle", icon: "select_all" }])
                        onPicked: id => page.setEntry(id === "*" ? { all: true } : { s: id, all: false })
                    }
                    Rectangle {
                        width: parent.width; height: holdRow.implicitHeight + 28
                        radius: Md.cornerL
                        color: desk.gone.includes(page.chosenEntry ? page.chosenEntry.s : "") ? Md.tertiaryContainer : Md.surfaceContainerHigh
                        Row {
                            id: holdRow
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 32
                            spacing: 14
                            Blob { id: hb; size: 44; lobes: 6; fill: Md.primaryContainer
                                Icon { anchors.centerIn: parent; name: "anchor"; size: 22; color: Md.primaryContainerInk } }
                            Txt {
                                width: parent.width - hb.width - 14
                                anchors.verticalCenter: parent.verticalCenter
                                wrapMode: Text.WordWrap
                                role: "bodyMedium"
                                readonly property var e: page.chosenEntry
                                text: !e ? "" : (desk.gone.includes(e.s)
                                    ? e.s + " ist getrennt. Solange zeigt sich das Widget auf " + page.mainScreen + " und geht von selbst zurück, sobald er wieder da ist."
                                    : "Hält sich an " + page.anchorWords[e.a || "tl"] + (e.all ? " jedes Bildschirms" : " von " + e.s)
                                      + (e.a === "mc" ? "." : ": " + [e.a[1] !== "c" ? Math.abs(e.dx) + " px zur Seite" : "", e.a[0] !== "m" ? Math.abs(e.dy) + " px " + (e.a[0] === "t" ? "unter der Leiste" : "vom Rand") : ""].filter(x => x).join(", ") + ".")
                                      + " Ändert sich die Auflösung, bleibt es dort.")
                            }
                        }
                    }
                    Txt { role: "labelLarge"; text: "Alle Bildschirme" }
                    ListGroup {
                        width: parent.width
                        Repeater {
                            model: Proto.monitors
                            ListItem {
                                required property var modelData
                                required property int index
                                readonly property bool off: desk.gone.includes(modelData.name)
                                readonly property var mine: page.placed.filter(p => p.all || desk.home(p) === modelData.name)
                                first: index === 0; last: index === Proto.monitors.length - 1
                                color: Md.surfaceContainerHigh
                                icon: off ? "link_off" : modelData.turn % 180 ? "stay_current_portrait" : "desktop_windows"
                                accent: modelData.primary ? 0 : index + 1; lobes: modelData.primary ? 9 : 5
                                headline: modelData.name + " · " + modelData.model + (modelData.primary ? " · Haupt" : "")
                                supporting: off ? "Getrennt · " + page.placed.filter(p => p.s === modelData.name && !p.all).length + " Widgets warten"
                                    : mine.length ? mine.map(p => page.kinds[p.id].name + (p.s !== modelData.name && !p.all ? " (geliehen)" : "")).join(", ") : "Keine Widgets"
                                value: off ? "" : String(mine.length)
                                onClicked: { const w = mine.find(p => !p.all); if (w) page.chosen = w.id }
                            }
                        }
                    }
                    Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: Md.surfaceVariantInk
                        text: "Bisher galt ein Widget ohne Bildschirm für den Hauptbildschirm, und eins auf einem abgezogenen Bildschirm war weg. Jetzt hat jedes seinen Bildschirm und seine Ecke, und fehlt ein Bildschirm, leiht der Hauptbildschirm seine Widgets aus." }
                }
            }
        }

        // ---- every variant of the chosen widget, at a size you can judge ----
        Column {
            width: parent.width
            spacing: 8
            Section { title: "Varianten · " + page.kinds[page.chosen].name }
            Row {
                id: vrow
                width: parent.width
                spacing: 12
                readonly property int n: page.kinds[page.chosen].variants.length
                Repeater {
                    model: page.kinds[page.chosen].variants
                    Interactive {
                        id: vb
                        required property var modelData
                        readonly property bool on: page.chosenEntry && page.chosenEntry.v === modelData.id
                        width: (vrow.width - vrow.spacing * (vrow.n - 1)) / vrow.n
                        height: 300
                        restRadius: Md.cornerXL; pressedRadius: Md.cornerL
                        color: on ? Md.secondaryContainer : Md.surfaceContainerLow
                        onClicked: page.setVariant(modelData.id)
                        Rectangle {
                            id: bst
                            x: 8; y: 8; width: parent.width - 16; height: 240
                            radius: Md.cornerL
                            color: Md.surfaceContainerLowest
                            layer.enabled: true
                            layer.effect: RoundMask { radius: Md.cornerL }
                            Image { anchors.fill: parent; source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 600; opacity: 0.6; asynchronous: true }
                            Item {
                                anchors.centerIn: parent
                                width: bl.item ? bl.item.implicitWidth : 0; height: bl.item ? bl.item.implicitHeight : 0
                                scale: bl.item ? Math.min((bst.width - 28) / width, (bst.height - 28) / height, 0.9) : 1
                                Loader { id: bl; anchors.fill: parent; Component.onCompleted: setSource(page.kinds[page.chosen].file, page.props(page.chosen, vb.modelData.id, page.chosenEntry ? page.chosenEntry.o : {}))
                                    Binding { target: bl.item; property: "opts"; value: page.chosenEntry && page.chosenEntry.o ? page.chosenEntry.o : ({}); when: bl.item !== null } }
                            }
                        }
                        Row { x: 20; y: 258; spacing: 6
                            Icon { visible: vb.on; name: "check"; size: 18; color: Md.secondaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                            Txt { role: "titleSmall"; text: vb.modelData.label; color: vb.on ? Md.secondaryContainerInk : Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter } }
                    }
                }
            }
        }

        // ---- look ----
        Column {
            width: parent.width
            spacing: 8
            Section { title: "So sehen alle Widgets aus" }
            Rectangle {
                width: parent.width; height: 88
                radius: Md.cornerXL; color: Md.surfaceContainer
                Segmented {
                    x: 20; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40; fill: true
                    value: Proto.widgetLook; onPicked: id => Proto.widgetLook = id
                    options: [{ id: "expressive", label: "Material 3 Expressive", icon: "interests" }, { id: "frosted", label: "Durchscheinend", icon: "blur_on" }]
                        .concat(Proto.glassLab ? [{ id: "liquid", label: "Flüssigglas", icon: "water_drop" }] : [])
                }
            }
            ListGroup {
                width: parent.width
                ListItem {
                    icon: "science"; accent: 5; lobes: 9
                    headline: "Flüssigglas (experimentell)"
                    supporting: "Klares Glas mit hellem Rand. Kostet Grafikleistung, kann flackern."
                    toggle: true; checked: Proto.glassLab
                    onClicked: { Proto.glassLab = !Proto.glassLab; if (Proto.glassLab) Proto.widgetLook = "liquid" }
                }
            }
        }

        // ---- gallery ----
        Column {
            width: parent.width
            spacing: 8
            Section { title: "Alle Widgets" }
            Grid {
                id: gal
                width: parent.width
                columns: page.wide ? 4 : 2
                spacing: 12
                Repeater {
                    model: Object.keys(page.kinds)
                    Interactive {
                        id: gi
                        required property var modelData
                        readonly property bool used: page.placed.some(p => p.id === modelData)
                        width: (gal.width - gal.spacing * (gal.columns - 1)) / gal.columns
                        height: 236
                        restRadius: Md.cornerXL; pressedRadius: Md.cornerL
                        color: Md.surfaceContainerLow
                        onClicked: if (used) page.chosen = modelData
                        Rectangle {   // a dark wallpaper-like stage for the real widget
                            id: stg
                            x: 8; y: 8; width: parent.width - 16; height: 164
                            radius: Md.cornerL
                            color: Md.surfaceContainerLowest
                            clip: true
                            Image { anchors.fill: parent; source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 400; opacity: 0.55; asynchronous: true }
                            Item {
                                anchors.centerIn: parent
                                width: gl.item ? gl.item.implicitWidth : 0; height: gl.item ? gl.item.implicitHeight : 0
                                scale: gl.item ? Math.min((stg.width - 24) / width, (stg.height - 20) / height, 0.75) : 1
                                Loader { id: gl; anchors.fill: parent; Component.onCompleted: setSource(page.kinds[gi.modelData].file, page.props(gi.modelData, (page.kinds[gi.modelData].variants[0] || {}).id)) }
                            }
                        }
                        Txt { x: 20; y: 184; role: "titleSmall"; text: page.kinds[gi.modelData].name }
                        Txt { x: 20; y: 204; width: parent.width - 80; role: "bodySmall"; color: Md.surfaceVariantInk; text: (gi.used ? "Auf dem Desktop" : page.kinds[gi.modelData].text) + " · " + page.kinds[gi.modelData].variants.length + " Varianten"; elide: Text.ElideRight }
                        IconButton { anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 10 } icon: gi.used ? "check" : "add"; tip: gi.used ? "Schon da" : "Hinzufügen"
                            onClicked: if (!gi.used) { page.placed = page.placed.concat([page.fresh(gi.modelData)]); page.chosen = gi.modelData } }
                    }
                }
            }
        }

        // ---- bar ----
        Column {
            width: parent.width
            spacing: 8
            Section { title: "Leiste" }
            Rectangle {
                id: barBox
                width: parent.width; height: 140 * (width / 1920)
                radius: Md.cornerXL
                color: Md.surfaceContainerLowest
                layer.enabled: true
                layer.effect: RoundMask { radius: barBox.radius }
                Image { anchors.fill: parent; source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 1600; asynchronous: true }
                Item {
                    width: 1920; height: 140
                    scale: barBox.width / 1920
                    transformOrigin: Item.TopLeft
                    clip: true
                    NewBar { width: 1920; height: 1080; h: 52; zones: page.barZones; highlight: page.barHover }
                }
            }
            // Each bar widget up close, on a piece of bar.
            Grid {
                id: closeups
                width: parent.width
                columns: page.wide ? 4 : 2
                spacing: 8
                Repeater {
                    model: [{ k: "media", t: "Wiedergabe", s: "Rundes Cover, Titel über einer Welle" }, { k: "system", t: "Systemlast", s: "Keks mit Chip, Last fett, Wärme klein" },
                            { k: "weather", t: "Wetter", s: "Symbol im Keks, Hoch und Tief gestapelt" }, { k: "record", t: "Aufnahme", s: "Bildschirm oder OBS, rot nur beim Aufnehmen" },
                            { k: "power", t: "Energiemodus", s: "Drei Knöpfe, der gewählte breit" }, { k: "phone", t: "Handy", s: "Akku als kurzer Balken" },
                            { k: "calendar", t: "Termine", s: "Datum im Keks, nächster Termin" }, { k: "storage", t: "Speicher", s: "Freier Platz, kleiner Balken" }]
                    Interactive {
                        id: cu
                        required property var modelData
                        width: (closeups.width - closeups.spacing * (closeups.columns - 1)) / closeups.columns
                        height: 150
                        restRadius: Md.cornerL; pressedRadius: Md.cornerM
                        color: Md.surfaceContainerLow
                        onClicked: page.toggleBar(modelData.k)
                        HoverHandler { onHoveredChanged: page.barHover = hovered ? cu.modelData.k : (page.barHover === cu.modelData.k ? "" : page.barHover) }
                        Rectangle {
                            x: 8; y: 8; width: parent.width - 16; height: 84
                            radius: Md.cornerM
                            color: Md.surfaceContainer
                            BarKit { anchors.centerIn: parent; kind: cu.modelData.k; h: 44; demo: cu.modelData.k === "record"; width: implicitWidth; scale: Math.min(1.7, (parent.width - 20) / Math.max(1, implicitWidth)) }
                        }
                        Txt { x: 16; y: 102; role: "titleSmall"; text: cu.modelData.t }
                        Txt { x: 16; y: 122; width: parent.width - 32; role: "bodySmall"; color: Md.surfaceVariantInk; text: cu.modelData.s; elide: Text.ElideRight }
                        Icon { visible: cu.modelData.k !== "vclock"; anchors { right: parent.right; rightMargin: 14; top: parent.top; topMargin: 100 } name: page.inBar(cu.modelData.k) ? "check_circle" : "add_circle"; filled: page.inBar(cu.modelData.k); color: Md.primary }
                    }
                }
            }
            Txt { x: 16; width: parent.width - 32; wrapMode: Text.WordWrap; role: "bodySmall"; color: Md.surfaceVariantInk
                text: "Die Leiste bleibt die Voidline-Leiste: Uhr links, Apps und Arbeitsflächen in der Mitte, Tray und Status rechts. Neu sind nur die Widgets darin – kompakte Chips mit Form-Symbol und fetter Zahl. Klick auf eine Karte nimmt das Widget in die Leiste auf oder heraus." }
        }
    }
}
