pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core

// Widgets on the desktop and in the bar. Kept in a hidden file next to the
// config, ~/.config/voidline/.widgets.json, which can be edited by hand:
//
//   {
//     "desktop": [ { "id": "system-1", "kind": "system", "screen": "", "x": 40, "y": 90,
//                    "options": { "look": "glass", "size": 1.2, "heat": false } } ],
//     "bar": [ "power", "phone" ],
//     "barOptions": { "system": { "heat": false, "zone": "left" } },
//     "barLook": "auto", "barGap": 8
//   }
//
// Desktop widgets sit at x, y (logical pixels from the top left corner of
// their screen, "" = the main screen; a negative x or y counts from the
// right or bottom edge instead). The bar shows its widgets in the
// order of the list, next to the tray, in every style. Options left out
// keep their defaults (see `kinds` below).
Singleton {
    id: root

    readonly property string path: Config.dir + "/.widgets.json"
    property bool loaded: false

    // What there is to add. w and h are about the size of the card on the
    // desktop (for the little map in Settings); `bar` says whether it fits
    // in the bar. `options` are the kind's own settings:
    //   { key, label, type: "bool" | "choice", def, choices: [{ value, label }], where: "desktop" | "bar" (default both) }
    readonly property var alignmentOption: ({
        "key": "alignment", "label": Lang.t("Alignment"), "type": "choice", "def": "left", "where": "desktop",
        "choices": [{ value: "left", label: Lang.t("Left") }, { value: "right", label: Lang.t("Right") }]
    })
    readonly property var liquidOption: ({ key: "liquidGlass", label: Lang.t("Liquid glass"), type: "bool", def: false })
    readonly property var glassOption: ({
        key: "glassTint", label: Lang.t("Glass tint"), type: "choice", def: "balanced",
        choices: [{ value: "clear", label: Lang.t("Clear") }, { value: "balanced", label: Lang.t("Balanced") },
            { value: "bold", label: Lang.t("Strong") }]
    })
    readonly property var kinds: [
        { kind: "system", icon: "monitoring", lobes: 8, label: Lang.t("System load"), hint: Lang.t("Processor, memory and heat"), w: 356, h: 160, bar: true,
            options: [
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "rings", choices: [{ value: "rings", label: Lang.t("Rings") }, { value: "bars", label: Lang.t("Bars") }, { value: "compact", label: Lang.t("Compact") }] },
                { key: "cpu", label: Lang.t("Processor"), type: "bool", def: true },
                { key: "memory", label: Lang.t("Memory"), type: "bool", def: true },
                { key: "heat", label: Lang.t("Heat"), type: "bool", def: true },
                { key: "uptime", label: Lang.t("Time since start"), type: "bool", def: true, where: "desktop" },
                { key: "text", label: Lang.t("Show the numbers"), type: "bool", def: true, where: "bar" }
            ] },
        { kind: "power", icon: "bolt", lobes: 5, label: Lang.t("Power mode"), hint: Lang.t("Power saver, balanced or performance"), w: 336, h: 118, bar: true,
            options: [
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "track", choices: [{ value: "track", label: Lang.t("Track") }, { value: "tiles", label: Lang.t("Tiles") }, { value: "compact", label: Lang.t("Compact") }] },
                { key: "text", label: Lang.t("Show the name"), type: "bool", def: false, where: "bar" }] },
        { kind: "phone", icon: "smartphone", lobes: 4, label: Lang.t("Phone"), hint: Lang.t("Battery, ring it, send the clipboard"), w: 336, h: 76, bar: true,
            options: [
                alignmentOption,
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "row", choices: [{ value: "row", label: Lang.t("Row") }, { value: "card", label: Lang.t("Card") }] },
                { key: "text", label: Lang.t("Show the battery"), type: "bool", def: true, where: "bar" }] },
        { kind: "clock", icon: "schedule", lobes: 9, label: Lang.t("Clock"), hint: Lang.t("Time, date and other places"), w: 320, h: 150, bar: false,
            options: [
                alignmentOption,
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "classic", choices: [{ value: "classic", label: Lang.t("Classic") }, { value: "stacked", label: Lang.t("Stacked") }, { value: "analog", label: Lang.t("Analog") }, { value: "split", label: Lang.t("Split") }] },
                liquidOption, glassOption,
                { key: "seconds", label: Lang.t("Seconds"), type: "bool", def: false },
                { key: "date", label: Lang.t("Date"), type: "bool", def: true },
                { key: "zones", label: Lang.t("Clocks for other places"), type: "bool", def: true }
            ] },
        { kind: "weather", icon: "partly_cloudy_day", lobes: 9, label: Lang.t("Weather"), hint: Lang.t("Now and the next days"), w: 336, h: 200, bar: true,
            options: [
                alignmentOption,
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "card", choices: [{ value: "card", label: Lang.t("Card") }, { value: "big", label: Lang.t("Large") }, { value: "list", label: Lang.t("List") }, { value: "range", label: Lang.t("Temperature range") }] },
                { key: "forecast", label: Lang.t("Next days"), type: "bool", def: true },
                { key: "text", label: Lang.t("Show the temperature"), type: "bool", def: true, where: "bar" }
            ] },
        { kind: "media", icon: "music_note", lobes: 5, label: Lang.t("Media"), hint: Lang.t("What is playing, with its buttons"), w: 400, h: 150, bar: true,
            options: [
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "card", choices: [
                    { value: "card", label: Lang.t("Card") }, { value: "wide", label: Lang.t("Long") },
                    { value: "vinyl", label: Lang.t("Vinyl") }, { value: "terminal", label: Lang.t("Terminal") }] },
                liquidOption, glassOption,
                { key: "look", label: Lang.t("Look"), type: "choice", def: "title", where: "bar", choices: [
                    { value: "icon", label: Lang.t("Symbol") }, { value: "title", label: Lang.t("Title") },
                    { value: "cover", label: Lang.t("Cover") }, { value: "player", label: Lang.t("Player") }] },
                { key: "artist", label: Lang.t("Show the artist"), type: "bool", def: false, where: "bar" },
                { key: "length", label: Lang.t("Room for the title"), type: "choice", def: 150, where: "bar", choices: [
                    { value: 100, label: Lang.t("Short") }, { value: 150, label: Lang.t("Normal") }, { value: 240, label: Lang.t("Long") }] },
                { key: "scroll", label: Lang.t("Scroll titles that do not fit"), type: "bool", def: false, where: "bar" },
                { key: "progress", label: Lang.t("Progress line"), type: "bool", def: false, where: "bar" },
                { key: "click", label: Lang.t("A click"), type: "choice", def: "open", where: "bar", choices: [
                    { value: "open", label: Lang.t("Opens the card") }, { value: "toggle", label: Lang.t("Plays or pauses") }] },
                { key: "wheel", label: Lang.t("Scrolling skips tracks"), type: "bool", def: false, where: "bar" },
                { key: "artBack", label: Lang.t("Cover as background"), type: "bool", def: true, where: "desktop" },
                { key: "hide", label: Lang.t("Hide when nothing plays"), type: "bool", def: false }
            ] },
        { kind: "calendar", icon: "event", lobes: 4, label: Lang.t("Agenda"), hint: Lang.t("Your next events"), w: 336, h: 200, bar: true,
            options: [
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "list", choices: [{ value: "list", label: Lang.t("List") }, { value: "sheet", label: Lang.t("Calendar sheet") }, { value: "next", label: Lang.t("Next event") }] },
                { key: "days", label: Lang.t("Look ahead"), type: "choice", def: 7, choices: [
                    { value: 1, label: Lang.t("Today") }, { value: 3, label: Lang.t("3 days") }, { value: 7, label: Lang.t("A week") }, { value: 30, label: Lang.t("A month") }], where: "desktop" },
                { key: "text", label: Lang.t("Show the next event"), type: "bool", def: true, where: "bar" }
            ] },
        { kind: "battery", icon: "battery_full", lobes: 8, label: Lang.t("Battery"), hint: Lang.t("Charge and time left"), w: 300, h: 110, bar: false, options: [alignmentOption, { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "ring", choices: [{ value: "ring", label: Lang.t("Ring") }, { value: "bar", label: Lang.t("Bar##battery") }, { value: "big", label: Lang.t("Large number") }, { value: "segments", label: Lang.t("Segments") }] }] },
        { kind: "network", icon: "wifi", lobes: 8, label: Lang.t("Network"), hint: Lang.t("Connection, Wi-Fi on or off"), w: 320, h: 90, bar: false, options: [{ key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "row", choices: [{ value: "row", label: Lang.t("Row") }, { value: "tile", label: Lang.t("Tile") }, { value: "minimal", label: Lang.t("Minimal") }] }] },
        { kind: "sound", icon: "volume_up", lobes: 5, label: Lang.t("Sound"), hint: Lang.t("Volume and microphone"), w: 340, h: 150, bar: false,
            options: [
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "sliders", choices: [{ value: "sliders", label: Lang.t("Sliders") }, { value: "dial", label: Lang.t("Dial") }, { value: "compact", label: Lang.t("Compact") }] },
                { key: "mic", label: Lang.t("Microphone"), type: "bool", def: true }
            ] },
        { kind: "month", icon: "calendar_month", lobes: 7, label: Lang.t("Calendar"), hint: Lang.t("Month or week at a glance"), w: 336, h: 308, bar: false,
            options: [
                alignmentOption,
                { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "month", choices: [
                    { value: "month", label: Lang.t("Month view") }, { value: "week", label: Lang.t("Week view") }] }
            ] },
        { kind: "timer", icon: "timer", lobes: 4, label: Lang.t("Timer"), hint: Lang.t("Start a countdown with one click"), w: 320, h: 130, bar: true, options: [{ key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: "presets", choices: [{ value: "presets", label: Lang.t("Buttons") }, { value: "ring", label: Lang.t("Ring") }, { value: "compact", label: Lang.t("Compact") }] }] }
    ]
    // What every bar widget has: where it sits and how it stands out.
    readonly property var barCommon: [
        { key: "zone", label: Lang.t("Place in the bar"), type: "choice", def: "right", choices: [
            { value: "left", label: Lang.t("Left") }, { value: "center", label: Lang.t("Middle") }, { value: "right", label: Lang.t("Right") }] },
        { key: "colour", label: Lang.t("Coloured symbol"), type: "bool", def: false }
    ]
    // How all bar widgets look: "auto" follows the style (a pill in
    // Voidline, flat in Windows and macOS).
    readonly property var barLooks: [
        { value: "auto", label: Lang.t("Like the style") }, { value: "pill", label: Lang.t("Pill") },
        { value: "tinted", label: Lang.t("Coloured") }, { value: "flat", label: Lang.t("Flat") }]
    readonly property var barGaps: [
        { value: 4, label: Lang.t("Tight") }, { value: 8, label: Lang.t("Normal") }, { value: 14, label: Lang.t("Wide") }]
    readonly property string barLook: barLooks.some(l => l.value === store.barLook) ? store.barLook : "auto"
    readonly property int barGap: barGaps.some(g => g.value === store.barGap) ? store.barGap : 8
    function setBarLook(v) { store.barLook = v }
    function setBarGap(v) { store.barGap = v }

    // How every desktop card can look.
    readonly property var cardOptions: [
        { key: "look", label: Lang.t("Background"), type: "choice", def: "solid", choices: [
            { value: "solid", label: Lang.t("Card") }, { value: "glass", label: Lang.t("Frosted glass") }, { value: "liquid", label: Lang.t("Liquid glass") }, { value: "bare", label: Lang.t("None") }] },
        { key: "tone", label: Lang.t("Card colour"), type: "colour", def: "theme" },
        { key: "accent", label: Lang.t("Accent colour"), type: "colour", def: "theme" },
        { key: "corners", label: Lang.t("Corners"), type: "choice", def: "round", choices: [
            { value: "round", label: Lang.t("Round") }, { value: "soft", label: Lang.t("Soft") }, { value: "square", label: Lang.t("Square") }] },
        { key: "outline", label: Lang.t("Outline"), type: "bool", def: true },
        { key: "size", label: Lang.t("Size"), type: "scale", def: 1 },
        { key: "locked", label: Lang.t("Lock widget"), type: "bool", def: false }
    ]
    // The colours a widget draws its accent in: the theme's, or those made
    // from a colour of its own (#rrggbb), with ink that stays readable.
    function palette(c) {
        if (typeof c !== "string" || !/^#[0-9a-fA-F]{6}$/.test(c))
            return { accent: Theme.primary, onAccent: Theme.inkOnPrimary, soft: Theme.primaryContainer, onSoft: Theme.inkOnPrimaryContainer }
        const col = Qt.color(c)
        const light = 0.299 * col.r + 0.587 * col.g + 0.114 * col.b > 0.6
        return { accent: col, onAccent: light ? "#1B1A1F" : "#FFFFFF",
            soft: Qt.tint(Theme.surfaceContainerHighest, Theme.alpha(col, 0.45)), onSoft: Theme.ink }
    }
    function info(kind) { return kinds.find(k => k.kind === kind) ?? null }

    // Only known kinds, so a typo in the file does not draw an empty card.
    readonly property var desktop: (store.desktop || []).filter(w => w && info(w.kind) && typeof w.id === "string")
    readonly property var bar: (store.bar || []).filter((k, i, all) => info(k) && info(k).bar && all.indexOf(k) === i)

    // The options of a kind as they apply `where` ("desktop" or "bar"):
    // the saved ones over the defaults.
    function optionsFor(kind, saved, where) {
        const out = {}
        const k = info(kind)
        const list = (k ? k.options : []).concat(where === "desktop" ? cardOptions : barCommon)
        for (const o of list) {
            const v = saved ? saved[o.key] : undefined
            out[o.key] = v === undefined || typeof v !== typeof o.def ? o.def : v
        }
        // Read settings written by the short-lived standalone glass variants.
        if (out.style === "liquid" && (kind === "clock" || kind === "media")) {
            out.style = kind === "clock" ? "classic" : "card"
            out.liquidGlass = saved.liquidGlass !== false
        }
        return out
    }
    function optionsOf(kind, where) {
        const k = info(kind)
        return (k ? k.options : []).filter(o => !o.where || o.where === where).concat(where === "desktop" ? cardOptions : barCommon)
    }
    function desktopOptions(entry) { return optionsFor(entry.kind, entry.options, "desktop") }
    function barOptions(kind) { return optionsFor(kind, (store.barOptions || {})[kind], "bar") }
    // The bar widgets of one place ("left", "center", "right"), in order.
    function inZone(zone) { return bar.filter(k => barOptions(k).zone === zone) }

    // ---- desktop -------------------------------------------------------------------------
    // Gives the new widget's id. `options` (optional) are its first options.
    function addDesktop(kind, screenName, options) {
        if (!info(kind)) return ""
        let n = 1
        while (desktop.some(w => w.id === kind + "-" + n)) n += 1
        // New ones start at the right edge, away from the desktop icons, and
        // step down a little, so two added in a row do not hide each other.
        const step = desktop.length % 6
        const entry = { id: kind + "-" + n, kind: kind, screen: screenName || "", x: -48 - step * 28, y: 96 + step * 28 }
        if (options && Object.keys(options).length > 0) entry.options = options
        store.desktop = desktop.concat([entry])
        return entry.id
    }
    function removeDesktop(id) { store.desktop = desktop.filter(w => w.id !== id) }
    function moveDesktop(id, x, y) {
        if (desktop.some(w => w.id === id && w.options?.locked === true)) return
        store.desktop = desktop.map(w => w.id === id ? Object.assign({}, w, { x: Math.round(x), y: Math.round(y) }) : w)
    }
    function setOption(id, key, value) {
        store.desktop = desktop.map(w => w.id !== id ? w
            : Object.assign({}, w, { options: Object.assign({}, w.options || {}, { [key]: value }) }))
    }
    function setScreen(id, name) {
        if (desktop.some(w => w.id === id && w.options?.locked === true)) return
        store.desktop = desktop.map(w => w.id === id ? Object.assign({}, w, { screen: name }) : w)
    }

    // ---- bar -----------------------------------------------------------------------------
    // `options` (optional): its first options, those that apply in the bar.
    function addBar(kind, options) {
        if (!info(kind) || !info(kind).bar || bar.includes(kind)) return
        store.bar = bar.concat([kind])
        if (options) {
            const keys = optionsOf(kind, "bar").map(o => o.key)
            const keep = {}
            for (const k of Object.keys(options)) if (keys.includes(k)) keep[k] = options[k]
            if (Object.keys(keep).length > 0) {
                const all = Object.assign({}, store.barOptions || {})
                all[kind] = Object.assign({}, all[kind] || {}, keep)
                store.barOptions = all
            }
        }
    }
    function setBarOption(kind, key, value) {
        const all = Object.assign({}, store.barOptions || {})
        all[kind] = Object.assign({}, all[kind] || {}, { [key]: value })
        store.barOptions = all
    }
    function removeBar(kind) { store.bar = bar.filter(k => k !== kind) }
    // One place to the left (-1) or right (+1) among the widgets of the
    // same place in the bar.
    function shiftBar(kind, by) {
        const zone = inZone(barOptions(kind).zone)
        const at = zone.indexOf(kind), other = zone[at + by]
        if (at < 0 || !other) return
        const list = bar.slice()
        const i = list.indexOf(kind), j = list.indexOf(other)
        list[i] = other
        list[j] = kind
        store.bar = list
    }

    // For scripts and keybinds:
    //   qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call widgets open power     the bar widget's panel
    //   qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call widgets add system     on the desktop
    //   qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call widgets list
    IpcHandler {
        target: "widgets"
        function open(kind: string): void { if (root.info(kind)) Shell.openWidget(kind, null) }
        function add(kind: string): void { root.addDesktop(kind, "") }
        function addBar(kind: string): void { root.addBar(kind) }
        function list(): string {
            return root.desktop.map(w => w.id + " " + (w.screen || "main") + " " + w.x + "," + w.y).concat(["bar: " + root.bar.join(" ")]).join("\n")
        }
    }

    FileView {
        path: root.path
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.loaded = true
        onAdapterUpdated: writeAdapter()
        onLoadFailed: error => { if (error === FileViewError.FileNotFound) { writeAdapter(); root.loaded = true } }

        JsonAdapter {
            id: store
            property var desktop: []
            property list<string> bar: []
            property var barOptions: ({})
            property string barLook: "auto"
            property int barGap: 8
        }
    }
}
