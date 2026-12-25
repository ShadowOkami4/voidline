pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.compositor

// Widgets on the desktop and in the bar. Kept in a hidden file next to the
// config, ~/.config/voidline/.widgets.json, which can be edited by hand:
//
//   {
//     "desktop": [ { "id": "system-1", "kind": "system", "screen": "DP-1", "a": "tr", "dx": 90, "dy": 250,
//                    "options": { "style": "rings", "heat": false, "rest": true } } ],
//     "bar": [ "power", "phone" ],
//     "barOptions": { "power": { "zone": "left" } },
//     "barGap": 8, "look": "expressive", "glassLab": false
//   }
//
// Desktop widgets hold on to a corner or edge of their screen (see
// anchorOf below; "" = the main screen, "*" = every screen). The bar shows
// its widgets in the order of the list, next to the tray, in every style.
// Options left out keep their defaults (see `kinds` below).
Singleton {
    id: root

    readonly property string path: Config.dir + "/.widgets.json"
    property bool loaded: false

    // What there is to add. w and h are about the size of the card on the
    // desktop (for the little map in Settings); `bar` says whether it fits
    // in the bar. `options` are the kind's own settings:
    //   { key, label, type: "bool" | "choice", def, choices: [{ value, label }], where: "desktop" | "bar" (default both) }
    // Each kind has variants (`style`), drawn by its view in applets/, and
    // switches; a switch with `only` means something in those variants
    // alone, `atLeastOne` keeps one of the kind's switches on. `sizes` is the
    // size of the card per variant (for the desk in Settings). `legacy` maps
    // variants of the widgets before 0.4.2 to the new ones, so saved widgets
    // keep a look close to what they had.
    function variant(key, values, labels, def, legacy) {
        return { key: "style", label: Lang.t("Variant"), type: "choice", variant: true, def: def, legacy: legacy || {},
            choices: values.map((v, i) => ({ value: v, label: labels[i] })) }
    }
    readonly property var kinds: [
        { kind: "clock", icon: "schedule", lobes: 9, label: Lang.t("Clock"), hint: Lang.t("Big digits, the date"), bar: false,
            sizes: { stacked: [360, 360], line: [580, 190], analog: [280, 300], minimal: [300, 96] }, bare: ["stacked", "line", "analog"],
            options: [
                variant("style", ["stacked", "line", "analog", "minimal"], [Lang.t("Stacked"), Lang.t("Block"), Lang.t("Hands"), Lang.t("Simple")], "stacked",
                    { classic: "stacked", split: "line" }),
                { key: "date", label: Lang.t("Date"), icon: "today", type: "bool", def: true, only: ["stacked", "line", "minimal"] },
                { key: "duo", label: Lang.t("Two colours"), icon: "contrast", type: "bool", def: true, only: ["stacked"] },
                { key: "seconds", label: Lang.t("Seconds"), icon: "timer", type: "bool", def: true, only: ["line", "analog"] },
                { key: "zones", label: Lang.t("Other places"), icon: "public", type: "bool", def: true }
            ] },
        { kind: "storage", icon: "hard_drive", lobes: 6, label: Lang.t("Storage"), hint: Lang.t("Free and used"), bar: true,
            sizes: { pill: [420, 104], ring: [250, 250], drives: [380, 246] },
            options: [
                variant("style", ["pill", "ring", "drives"], [Lang.t("Pill"), Lang.t("Ring"), Lang.t("All drives")], "pill"),
                { key: "percent", label: Lang.t("Percent"), icon: "percent", type: "bool", def: true, only: ["pill"] },
                { key: "used", label: Lang.t("Used"), icon: "data_usage", type: "bool", def: true, only: ["pill"] }
            ] },
        { kind: "system", icon: "monitoring", lobes: 8, label: Lang.t("System load"), hint: Lang.t("Processor, memory, heat"), bar: true,
            sizes: { rows: [420, 296], rings: [414, 180], graph: [420, 250] }, atLeastOne: true,
            options: [
                variant("style", ["rows", "rings", "graph"], [Lang.t("Rows"), Lang.t("Rings"), Lang.t("History")], "rows",
                    { bars: "rows", compact: "rows" }),
                { key: "cpu", label: Lang.t("Processor"), icon: "memory", type: "bool", def: true },
                { key: "memory", label: Lang.t("Memory"), icon: "memory_alt", type: "bool", def: true },
                { key: "heat", label: Lang.t("Heat"), icon: "device_thermostat", type: "bool", def: true },
                // How often it reads, like btop's update time.
                { key: "rate", label: Lang.t("Update every"), icon: "update", type: "choice", def: 2000, choices: [
                    { value: 100, label: "100 ms" }, { value: 250, label: "250 ms" }, { value: 500, label: "500 ms" },
                    { value: 1000, label: "1 s" }, { value: 2000, label: "2 s" }, { value: 5000, label: "5 s" }] },
                { key: "span", label: Lang.t("History shows"), icon: "timeline", type: "choice", def: 60, only: ["graph"], choices: [
                    { value: 15, label: "15 s" }, { value: 30, label: "30 s" }, { value: 60, label: "1 min" }, { value: 180, label: "3 min" }] },
                { key: "text", label: Lang.t("Show the numbers"), type: "bool", def: true, where: "bar" }
            ] },
        { kind: "weather", icon: "partly_cloudy_day", lobes: 9, label: Lang.t("Weather"), hint: Lang.t("High and low, the next days"), bar: true,
            sizes: { highlow: [270, 250], now: [270, 250], pill: [330, 100], days: [420, 250] },
            options: [
                variant("style", ["highlow", "now", "pill", "days"], [Lang.t("High/low"), Lang.t("Now"), Lang.t("Pill"), Lang.t("3 days")], "highlow",
                    { card: "highlow", big: "now", list: "days", range: "highlow" }),
                { key: "place", label: Lang.t("Place"), icon: "location_on", type: "bool", def: true },
                { key: "range", label: Lang.t("High and low"), icon: "swap_vert", type: "bool", def: true, only: ["now", "pill"] },
                { key: "text", label: Lang.t("Show the temperature"), type: "bool", def: true, where: "bar" }
            ] },
        { kind: "media", icon: "music_note", lobes: 5, label: Lang.t("Playback"), hint: Lang.t("Cover, wave, controls"), bar: true,
            sizes: { wide: [440, 150], square: [260, 300], pill: [380, 84], cover: [300, 300] },
            // Mix and match: every layout takes every line and the lyrics.
            // Older files: "wave: false" is the line off, the visualizer
            // layout is wide with bars.
            migrate: (saved, out) => {
                if (saved.line === undefined && saved.wave === false) out.line = "off"
                if (saved.line === undefined && saved.style === "bars") out.line = "bars"
            },
            options: [
                variant("style", ["wide", "square", "pill", "cover"], [Lang.t("Wide"), Lang.t("Square"), Lang.t("Pill"), Lang.t("Cover")], "wide",
                    { card: "wide", vinyl: "cover", terminal: "wide", bars: "wide" }),
                { key: "line", label: Lang.t("Line"), icon: "graphic_eq", type: "choice", def: "wave", where: "desktop", choices: [
                    { value: "wave", label: Lang.t("Progress wave") }, { value: "bars", label: Lang.t("Live audio bars") }, { value: "off", label: Lang.t("None") }] },
                { key: "lyrics", label: Lang.t("Lyrics"), hint: Lang.t("Synced lyrics from LRCLIB; sends the title and artist there"), icon: "lyrics", type: "bool", def: false, where: "desktop" },
                { key: "look", label: Lang.t("Look"), type: "choice", def: "title", where: "bar", choices: [
                    { value: "icon", label: Lang.t("Symbol") }, { value: "title", label: Lang.t("Title") },
                    { value: "cover", label: Lang.t("Cover") }, { value: "player", label: Lang.t("Player") }] },
                { key: "artist", label: Lang.t("Show the artist"), type: "bool", def: false, where: "bar" },
                { key: "bars", label: Lang.t("Live audio bars instead of the wave"), icon: "equalizer", type: "bool", def: false, where: "bar" },
                // The card a click on the chip opens: its own line and lyrics.
                { key: "cardLine", label: Lang.t("Line in the card"), icon: "graphic_eq", type: "choice", def: "wave", where: "bar", choices: [
                    { value: "wave", label: Lang.t("Progress wave") }, { value: "bars", label: Lang.t("Live audio bars") }, { value: "off", label: Lang.t("None") }] },
                { key: "cardLyrics", label: Lang.t("Lyrics in the card"), hint: Lang.t("Synced lyrics from LRCLIB; sends the title and artist there"), icon: "lyrics", type: "bool", def: false, where: "bar" },
                { key: "length", label: Lang.t("Room for the title"), type: "choice", def: 150, where: "bar", choices: [
                    { value: 100, label: Lang.t("Short") }, { value: 150, label: Lang.t("Normal") }, { value: 240, label: Lang.t("Long") }] },
                { key: "scroll", label: Lang.t("Scroll titles that do not fit"), type: "bool", def: false, where: "bar" },
                { key: "progress", label: Lang.t("Progress line"), type: "bool", def: false, where: "bar" },
                { key: "click", label: Lang.t("A click"), type: "choice", def: "open", where: "bar", choices: [
                    { value: "open", label: Lang.t("Opens the card") }, { value: "toggle", label: Lang.t("Plays or pauses") }] },
                { key: "wheel", label: Lang.t("Scrolling skips tracks"), type: "bool", def: false, where: "bar" },
                { key: "artBack", label: Lang.t("Cover as background"), type: "bool", def: false, where: "desktop" },
                { key: "hide", label: Lang.t("Hide when nothing plays"), type: "bool", def: false }
            ] },
        { kind: "record", icon: "radio_button_checked", lobes: 9, label: Lang.t("Screen recording"), hint: Lang.t("Screen or OBS"), bar: true,
            sizes: { pill: [380, 100], panel: [400, 280], tile: [220, 220] },
            options: [
                variant("style", ["pill", "panel", "tile"], [Lang.t("Pill"), Lang.t("Panel"), Lang.t("Tile")], "pill"),
                { key: "mic", label: Lang.t("Microphone"), icon: "mic", type: "bool", def: true },
                { key: "audio", label: Lang.t("System sound"), icon: "volume_up", type: "bool", def: true },
                { key: "cursor", label: Lang.t("Mouse pointer"), icon: "arrow_selector_tool", type: "bool", def: false, only: ["panel"] }
            ] },
        { kind: "calendar", icon: "event", lobes: 4, label: Lang.t("Agenda"), hint: Lang.t("Today and what comes next"), bar: true,
            sizes: { today: [330, 240], list: [330, 180] },
            options: [
                variant("style", ["today", "list"], [Lang.t("Today"), Lang.t("List")], "today", { sheet: "today", next: "today" }),
                { key: "days", label: Lang.t("Look ahead"), type: "choice", def: 7, choices: [
                    { value: 1, label: Lang.t("Today") }, { value: 3, label: Lang.t("3 days") }, { value: 7, label: Lang.t("A week") }, { value: 30, label: Lang.t("A month") }], where: "desktop" },
                { key: "text", label: Lang.t("Show the next event"), type: "bool", def: true, where: "bar" }
            ] },
        { kind: "month", icon: "calendar_month", lobes: 7, label: Lang.t("Month"), hint: Lang.t("Calendar, today as a cookie"), bar: false,
            sizes: { month: [330, 340], week: [420, 150] },
            options: [variant("style", ["month", "week"], [Lang.t("Month"), Lang.t("Week")], "month")] },
        { kind: "network", icon: "lan", lobes: 9, label: Lang.t("Network"), hint: Lang.t("The connection"), bar: false,
            sizes: { pill: [340, 100], tile: [200, 200] },
            options: [variant("style", ["pill", "tile"], [Lang.t("Pill"), Lang.t("Tile")], "pill", { row: "pill", minimal: "pill" })] },
        { kind: "sound", icon: "volume_up", lobes: 4, label: Lang.t("Sound"), hint: Lang.t("Volume as a slider"), bar: false,
            sizes: { pill: [340, 100], tile: [200, 200] },
            options: [variant("style", ["pill", "tile"], [Lang.t("Pill"), Lang.t("Tile")], "pill", { sliders: "pill", dial: "tile", compact: "pill" })] },
        { kind: "power", icon: "bolt", lobes: 5, label: Lang.t("Power mode"), hint: Lang.t("Saver to performance"), bar: true,
            sizes: { pill: [360, 100], tile: [200, 200] },
            options: [
                variant("style", ["pill", "tile"], [Lang.t("Pill"), Lang.t("Tile")], "pill", { track: "pill", tiles: "pill", compact: "tile" }),
                { key: "text", label: Lang.t("Show the name"), type: "bool", def: false, where: "bar" }] },
        { kind: "phone", icon: "smartphone", lobes: 4, label: Lang.t("Phone"), hint: Lang.t("Battery, pairing"), bar: true,
            sizes: { pill: [340, 100], tile: [200, 200] },
            options: [
                variant("style", ["pill", "tile"], [Lang.t("Pill"), Lang.t("Tile")], "pill", { row: "pill", card: "tile" }),
                { key: "text", label: Lang.t("Show the battery"), type: "bool", def: true, where: "bar" }] },
        { kind: "timer", icon: "timer", lobes: 4, label: Lang.t("Timer"), hint: Lang.t("A countdown in one click"), bar: true,
            sizes: { pill: [340, 100], tile: [200, 200] },
            options: [variant("style", ["pill", "tile"], [Lang.t("Pill"), Lang.t("Tile")], "pill", { presets: "pill", ring: "tile", compact: "pill" })] },
        { kind: "battery", icon: "battery_full", lobes: 8, label: Lang.t("Battery"), hint: Lang.t("Charge and time left"), bar: false,
            sizes: { pill: [340, 100], tile: [200, 200] },
            options: [variant("style", ["pill", "tile"], [Lang.t("Pill"), Lang.t("Tile")], "tile", { ring: "tile", big: "tile", bar: "pill", segments: "pill" })] }
    ]
    // The variant a widget is drawn in, old names mapped to new ones.
    function styleOf(kind, saved) {
        const k = info(kind)
        const o = k ? k.options.find(x => x.variant) : null
        if (!o) return ""
        let v = saved && saved.style
        if (o.legacy && o.legacy[v] !== undefined) v = o.legacy[v]
        return o.choices.some(c => c.value === v) ? v : o.def
    }
    // The size of its card, for the little desks in Settings.
    function sizeOf(kind, style) {
        const k = info(kind)
        const s = k && k.sizes ? (k.sizes[style] || k.sizes[styleOf(kind, {})]) : null
        return s ? { w: s[0], h: s[1] } : { w: 320, h: 160 }
    }
    // The switches that mean something in a variant, where it is.
    function switchesOf(kind, style, where) {
        const k = info(kind)
        return (k ? k.options : []).filter(o => o.type === "bool" && !!o.icon && (!o.where || o.where === where) && (!o.only || o.only.includes(style)))
    }
    // Sets a switch, unless it is the last one on of a kind that needs one.
    function canSwitch(kind, values, key, value) {
        const k = info(kind)
        if (!k || !k.atLeastOne || value) return true
        return k.options.some(o => o.type === "bool" && !!o.icon && o.key !== key && values[o.key] !== false)
    }
    // What every bar widget has: where it sits. The bar widgets are chips
    // in the look all widgets share (BarChip).
    readonly property var barCommon: [
        { key: "zone", label: Lang.t("Place in the bar"), type: "choice", def: "right", choices: [
            { value: "left", label: Lang.t("Left") }, { value: "center", label: Lang.t("Middle") }, { value: "right", label: Lang.t("Right") }] }
    ]
    // The room between them (the file's barGap).
    readonly property var barGaps: [
        { value: 4, label: Lang.t("Tight") }, { value: 8, label: Lang.t("Normal") }, { value: 14, label: Lang.t("Wide") }]
    readonly property int barGap: barGaps.some(g => g.value === store.barGap) ? store.barGap : 8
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
        // The colour as chosen, unless it would be hard to read on the
        // theme's surfaces (a dark blue in a dark theme): then a lighter or
        // darker tone of it, as Material 3 does with its colours.
        const seed = Qt.color(c)
        const l = seed.hslLightness
        const tone = Theme.dark ? Math.max(l, 0.66) : Math.min(l, 0.45)
        const col = tone === l ? seed : Qt.hsla(Math.max(0, seed.hslHue), seed.hslSaturation, tone, 1)
        const light = 0.299 * col.r + 0.587 * col.g + 0.114 * col.b > 0.6
        return { accent: col, onAccent: light ? "#1B1A1F" : "#FFFFFF",
            soft: Qt.tint(Theme.surfaceContainerHighest, Theme.alpha(col, 0.45)), onSoft: Theme.ink }
    }
    function info(kind) { return kinds.find(k => k.kind === kind) ?? null }
    // The sizes a widget can have: 50 % to 200 % in steps of a quarter.
    readonly property var sizeSteps: [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2]
    // A saved size on the nearest step (older ones were set in 5 % steps).
    function sizeStep(v) {
        const n = Number(v) || 1
        return Math.max(0.5, Math.min(2, Math.round(n * 4) / 4))
    }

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
        out.style = styleOf(kind, saved)
        if (k && k.migrate) k.migrate(saved || {}, out)
        return out
    }
    function optionsOf(kind, where) {
        const k = info(kind)
        return (k ? k.options : []).filter(o => !o.where || o.where === where).concat(where === "desktop" ? cardOptions : barCommon)
    }
    // How every widget looks (Settings > Widgets): "expressive" (a solid
    // tonal card), "frosted" (see-through) or "liquid" (clear glass with a
    // light rim; only while the experiment is on).
    readonly property string look: store.look === "frosted" || (store.look === "liquid" && store.glassLab) ? store.look : "expressive"
    readonly property bool glassLab: store.glassLab === true
    function setLook(v) { store.look = v }
    function setGlassLab(on) { store.glassLab = on; if (!on && store.look === "liquid") store.look = "expressive" }
    readonly property string cardLook: ({ expressive: "solid", frosted: "glass", liquid: "liquid" })[look]
    // A widget's options on the desktop: its own, in the look all widgets
    // share, the theme's colours, at its true size; unless it has its own
    // look ("own": background, colours, corners, outline and size of its
    // own). Locked in place either way, if so chosen.
    function desktopOptions(entry) {
        const saved = entry.options || {}
        const own = saved.own === true
        const out = Object.assign(optionsFor(entry.kind, saved, "desktop"),
            own ? {} : { look: cardLook, tone: "theme", accent: "theme", corners: "round", outline: false, size: 1 },
            { own: own, locked: saved.locked === true, liquidGlass: false })
        if (out.look === "liquid" && !glassLab) out.look = "glass"
        return out
    }

    // ---- where a widget sits ---------------------------------------------------------------
    // Each widget holds on to a point of its screen: `a` is "t"/"m"/"b"
    // and "l"/"c"/"r" (top left … bottom right, "mc" the middle), `dx` and
    // `dy` how far from it (logical pixels, from the screen's edges). When
    // the resolution changes it keeps that corner. Widgets written before
    // 0.4.2 have x and y instead, negative from the right or bottom edge:
    // read as the corner they count from, they stay where they were.
    function anchorOf(w) {
        if (typeof w.a === "string" && /^[tmb][lcr]$/.test(w.a)) return { a: w.a, dx: Number(w.dx) || 0, dy: Number(w.dy) || 0 }
        const x = Number(w.x) || 0, y = Number(w.y) || 0
        return { a: (y < 0 ? "b" : "t") + (x < 0 ? "r" : "l"), dx: Math.abs(x), dy: Math.abs(y) }
    }
    // The top left corner of a w×h widget on a sw×sh screen, kept inside
    // the free area between `top` and `bottom` (under the bar, above the
    // dock).
    function placeOf(entry, sw, sh, w, h, top, bottom) {
        const p = anchorOf(entry), a = p.a
        let x = a[1] === "l" ? p.dx : a[1] === "r" ? sw - w - p.dx : (sw - w) / 2 + p.dx
        let y = a[0] === "t" ? p.dy : a[0] === "b" ? sh - h - p.dy : (sh - h) / 2 + p.dy
        x = Math.max(8, Math.min(sw - w - 8, x))
        y = Math.max(top, Math.min(bottom - h, y))
        return { x: x, y: y }
    }
    // About how large a widget's card is: its variant's size (`sizes`) at
    // its own size setting.
    function boxOf(entry) {
        const k = info(entry.kind)
        const o = desktopOptions(entry)
        const s = (k && k.sizes || {})[o.style] || [300, 200]
        const f = Number(o.size) || 1
        // The clock's other places add a row below it (ClockWidget).
        const extra = entry.kind === "clock" && o.zones !== false && Config.worldClocks.length > 0 ? 56 : 0
        return [s[0] * f, (s[1] + extra) * f]
    }
    // Widgets whose screen is unplugged wait on the main screen, lined up
    // along the middle of its right edge, so they never land on its own
    // widgets: top to bottom with 16 px between them, a further column to
    // the left when one is full. `guests` are all of them, in order; `w`, `h`
    // this one's shown size. The desktop and the map in Settings both ask
    // here, so the map shows where they really are.
    function guestPlace(entry, guests, sw, sh, top, bottom, w, h) {
        const gap = 16, room = Math.max(1, bottom - top - 2 * gap)
        const cols = [[]]
        let used = 0
        for (const g of guests) {
            const b = g.id === entry.id ? [w, h] : boxOf(g)
            if (cols[cols.length - 1].length > 0 && used + gap + b[1] > room) { cols.push([]); used = 0 }
            used += (cols[cols.length - 1].length > 0 ? gap : 0) + b[1]
            cols[cols.length - 1].push({ id: g.id, w: b[0], h: b[1] })
        }
        let right = sw - 70
        for (const c of cols) {
            const ch = c.reduce((t, b, i) => t + b.h + (i > 0 ? gap : 0), 0)
            let y = top + Math.max(gap, (bottom - top - ch) / 2)
            for (const b of c) {
                if (b.id === entry.id)
                    return { x: Math.max(8, Math.min(sw - w - 8, right - w)), y: Math.max(top, Math.min(bottom - h, y)) }
                y += b.h + gap
            }
            right -= Math.max(...c.map(b => b.w)) + gap
        }
        return placeOf(entry, sw, sh, w, h, top, bottom)
    }
    // The point a widget at x, y holds on to: the nearest third.
    function anchorAt(x, y, w, h, sw, sh, top, bottom) {
        const mx = x + w / 2, my = y + h / 2
        const hk = mx < sw / 3 ? "l" : mx > sw * 2 / 3 ? "r" : "c"
        const vk = my < sh / 3 ? "t" : my > sh * 2 / 3 ? "b" : "m"
        const dx = hk === "l" ? x : hk === "r" ? sw - w - x : x - (sw - w) / 2
        const dy = vk === "t" ? y : vk === "b" ? sh - h - y : y - (sh - h) / 2
        return { a: vk + hk, dx: Math.round(dx), dy: Math.round(dy) }
    }
    // Moves a widget to a screen ("" the main one, "*" every one) and a point.
    function placeDesktop(id, screenName, spot) {
        store.desktop = desktop.map(w => {
            if (w.id !== id) return w
            const out = Object.assign({}, w, { a: spot.a, dx: spot.dx, dy: spot.dy })
            if (screenName !== undefined && screenName !== null) out.screen = screenName
            delete out.x; delete out.y
            return out
        })
    }
    // A fullscreen app is open (a game, say) and the setting (Games) says to
    // still the desktop widgets then: those that rest at fullscreen (each
    // widget's "Rests at fullscreen", on unless turned off) stop their
    // animations and reading (glass the scene's renderer draws stays).
    readonly property bool stilled: !!(Config.gameStillWidgets === true && typeof Compositor !== "undefined" && !!Compositor
        && !!Compositor.windows && Compositor.windows.some(w => !!w && !w.minimized && w.fullscreen === true))
    function restsAtFullscreen(entry) { return !(entry && entry.options && entry.options.rest === false) }
    function rests(entry) { return stilled && restsAtFullscreen(entry) }
    // A clock with glass digits on this screen: their lens is the shape of
    // the digits, which the scene's renderer cannot draw, so it needs a copy
    // of the scene. Widgets without a screen are on the main one.
    function copyOn(screenName, main) {
        // No widget has glass digits since 0.4.2.
        return false
    }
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
        const entry = { id: kind + "-" + n, kind: kind, screen: screenName || "", a: "mc", dx: step * 28, dy: step * 28 }
        if (options && Object.keys(options).length > 0) entry.options = options
        store.desktop = desktop.concat([entry])
        return entry.id
    }
    function removeDesktop(id) { store.desktop = desktop.filter(w => w.id !== id) }
    function moveDesktop(id, x, y) {
        store.desktop = desktop.map(w => w.id === id ? Object.assign({}, w, { x: Math.round(x), y: Math.round(y) }) : w)
    }
    function setOption(id, key, value) {
        store.desktop = desktop.map(w => w.id !== id ? w
            : Object.assign({}, w, { options: Object.assign({}, w.options || {}, { [key]: value }) }))
    }
    function setScreen(id, name) {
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

    // ---- lock screen ---------------------------------------------------------------------
    // The same cards, placed in four zones around the password field. Only
    // kinds that show nothing private and need no panel (no agenda, no phone
    // clipboard). Until you change something, the default is a media card
    // at the bottom.
    // Only kinds that show nothing private (no agenda, no phone) and have
    // nothing to start (no recording).
    readonly property var lockKinds: ["clock", "weather", "media", "battery", "system", "sound", "month", "timer", "power", "storage"]
    readonly property var lockZones: [
        { value: "top", label: Lang.t("Top") }, { value: "left", label: Lang.t("Left") },
        { value: "right", label: Lang.t("Right") }, { value: "bottom", label: Lang.t("Bottom") }]
    readonly property var lockClocks: [
        { value: "large", label: Lang.t("Large") }, { value: "medium", label: Lang.t("Medium") },
        { value: "small", label: Lang.t("Small") }, { value: "off", label: Lang.t("Hidden") }]
    readonly property var lockDefault: [{ id: "media-1", kind: "media", zone: "bottom", options: { style: "wide", hide: true } }]
    readonly property var lock: (store.lockSet ? (store.lock || []) : lockDefault)
        .filter(w => w && lockKinds.includes(w.kind) && typeof w.id === "string" && lockZones.some(z => z.value === w.zone))
    // Where the clock and password field sit: "center", "left" or "right".
    readonly property var lockLayouts: [
        { value: "center", label: Lang.t("Middle") }, { value: "left", label: Lang.t("Left") }, { value: "right", label: Lang.t("Right") }]
    readonly property string lockLayout: lockLayouts.some(l => l.value === store.lockLayout) ? store.lockLayout : "center"
    function setLockLayout(v) { store.lockLayout = v }
    // Complete looks to start from. Each sets the clock, where the column
    // sits, the status line and the cards.
    readonly property var lockPresets: [
        { id: "classic", icon: "schedule", label: Lang.t("Classic"), hint: Lang.t("Big clock, music at the bottom"),
          clock: "large", layout: "center", status: true,
          cards: [{ kind: "media", zone: "bottom", options: { style: "wide", hide: true } }] },
        { id: "minimal", icon: "crop_square", label: Lang.t("Minimal"), hint: Lang.t("Just the clock and the field"),
          clock: "medium", layout: "center", status: false, cards: [] },
        { id: "dashboard", icon: "dashboard", label: Lang.t("Dashboard"), hint: Lang.t("Weather, system and music around it"),
          clock: "medium", layout: "center", status: true,
          cards: [{ kind: "weather", zone: "left" }, { kind: "system", zone: "right" },
                  { kind: "media", zone: "bottom", options: { style: "wide", hide: true } }] },
        { id: "side", icon: "view_sidebar", label: Lang.t("Side"), hint: Lang.t("Clock on the left, widgets on the right"),
          clock: "large", layout: "left", status: true,
          cards: [{ kind: "weather", zone: "right" }, { kind: "media", zone: "right", options: { style: "card", hide: true } }] }
    ]
    function applyLockPreset(id) {
        const p = lockPresets.find(x => x.id === id)
        if (!p) return
        store.lockClock = p.clock
        store.lockLayout = p.layout
        store.lockStatus = p.status
        const counts = {}
        lockEdit(p.cards.map(c => {
            counts[c.kind] = (counts[c.kind] || 0) + 1
            const e = { id: c.kind + "-" + counts[c.kind], kind: c.kind, zone: c.zone }
            if (c.options) e.options = c.options
            return e
        }))
    }
    readonly property string lockClock: lockClocks.some(c => c.value === store.lockClock) ? store.lockClock : "large"
    readonly property bool lockStatus: store.lockStatus !== false
    // Glass is the usual look on the lock screen: the picture is behind it.
    function lockOptions(entry) { return optionsFor(entry.kind, Object.assign({ look: "glass" }, entry.options || {}), "desktop") }
    function lockIn(zone) { return lock.filter(w => w.zone === zone) }
    function lockEdit(list) { store.lock = list; store.lockSet = true }
    function addLock(kind, zone) {
        if (!lockKinds.includes(kind)) return ""
        let n = 1
        while (lock.some(w => w.id === kind + "-" + n)) n += 1
        const id = kind + "-" + n
        lockEdit(lock.concat([{ id: id, kind: kind, zone: zone || "bottom" }]))
        return id
    }
    function removeLock(id) { lockEdit(lock.filter(w => w.id !== id)) }
    function setLockZone(id, zone) { lockEdit(lock.map(w => w.id === id ? Object.assign({}, w, { zone: zone }) : w)) }
    function setLockOption(id, key, value) {
        lockEdit(lock.map(w => w.id !== id ? w
            : Object.assign({}, w, { options: Object.assign({}, w.options || {}, { [key]: value }) })))
    }
    // One place earlier (-1) or later (+1) among the cards of the same zone.
    function shiftLock(id, by) {
        const entry = lock.find(w => w.id === id)
        if (!entry) return
        const zone = lockIn(entry.zone)
        const other = zone[zone.findIndex(w => w.id === id) + by]
        if (!other) return
        const list = lock.slice()
        const i = list.findIndex(w => w.id === id), j = list.findIndex(w => w.id === other.id)
        list[i] = other
        list[j] = entry
        lockEdit(list)
    }
    function setLockClock(v) { store.lockClock = v }
    function setLockStatus(v) { store.lockStatus = v }
    function resetLock() { store.lock = []; store.lockSet = false; store.lockClock = "large"; store.lockStatus = true; store.lockLayout = "center" }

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
            property string look: "expressive"
            property bool glassLab: false
            property int barGap: 8
            property var lock: []
            property bool lockSet: false
            property string lockClock: "large"
            property bool lockStatus: true
            property string lockLayout: "center"
        }
    }
}
