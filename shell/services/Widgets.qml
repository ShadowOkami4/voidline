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
                { key: "zones", label: Lang.t("Other places"), icon: "public", type: "bool", def: true },
                // A blurred, dimmed patch of the picture behind a clock without
                // a card, so busy wallpapers do not show through its gaps.
                { key: "pool", label: Lang.t("Soft backdrop"), hint: Lang.t("A blurred, darker patch of the wallpaper behind the digits"),
                    icon: "blur_on", type: "bool", def: false, only: ["stacked", "line", "analog"] }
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
            sizes: { wide: [440, 150], square: [260, 300], pill: [380, 84], cover: [300, 300], remote: [420, 176] },
            // Mix and match: every layout takes every line and the lyrics.
            // Older files: "wave: false" is the line off, the visualizer
            // layout is wide with bars.
            migrate: (saved, out) => {
                if (saved.line === undefined && saved.wave === false) out.line = "off"
                if (saved.line === undefined && saved.style === "bars") out.line = "bars"
            },
            options: [
                variant("style", ["wide", "square", "pill", "cover", "remote"], [Lang.t("Wide"), Lang.t("Square"), Lang.t("Pill"), Lang.t("Cover"), Lang.t("Remote")], "wide",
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
                { key: "text", label: Lang.t("Show the next event"), type: "bool", def: true, where: "bar" },
                // On the lock screen this is on unless turned off (lockOptions).
                { key: "hideTitles", label: Lang.t("Hide what the events are"), hint: Lang.t("Only times show; for a screen others can see"),
                    icon: "visibility_off", type: "bool", def: false, where: "desktop" }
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
            options: [variant("style", ["pill", "tile"], [Lang.t("Pill"), Lang.t("Tile")], "tile", { ring: "tile", big: "tile", bar: "pill", segments: "pill" })] },
        // Lock screen only: which apps have something waiting, never what.
        { kind: "notifs", icon: "notifications", lobes: 8, label: Lang.t("Notifications"), hint: Lang.t("Which apps wrote, never what"), bar: false, lockOnly: true,
            sizes: { pill: [300, 72], list: [340, 260] },
            options: [
                variant("style", ["pill", "list"], [Lang.t("Pill"), Lang.t("List")], "pill"),
                { key: "empty", label: Lang.t("Show when there are none"), icon: "notifications_off", type: "bool", def: false }
            ] }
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
    // The sizes a widget can have: 50 % to 300 % in steps of a quarter
    // (a lock screen clock on a large screen wants more than double).
    readonly property var sizeSteps: [0.5, 0.75, 1, 1.25, 1.5, 1.75, 2, 2.25, 2.5, 2.75, 3]
    // A saved size on the nearest step (older ones were set in 5 % steps).
    function sizeStep(v) {
        const n = Number(v) || 1
        return Math.max(0.5, Math.min(3, Math.round(n * 4) / 4))
    }

    // Only known kinds, so a typo in the file does not draw an empty card.
    readonly property var desktop: (store.desktop || []).filter(w => w && info(w.kind) && !info(w.kind).lockOnly && typeof w.id === "string")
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
    // The same cards as on the desktop, placed freely the same way (a corner
    // or edge of the screen and how far from it; "" the main screen, "*"
    // every one), plus one entry of kind "unlock": the lock, the password
    // field and what the check says. It is on every screen and cards move
    // out of its way. The big clock is a clock card like any other. Only
    // kinds that show nothing private (an agenda keeps what its events are
    // to itself unless told otherwise, notifications only say which app) and
    // that have nothing to start (no recording, no phone).
    //   "lockItems": [ { "id": "unlock", "kind": "unlock", "a": "mc", "dx": 0, "dy": 190 },
    //                  { "id": "clock-1", "kind": "clock", "screen": "*", "a": "tc", "dx": 0, "dy": 110,
    //                    "options": { "style": "stacked", "size": 1.25 } } ]
    // Files from before 0.4.3 had four zones ("lock", "lockClock",
    // "lockLayout", "lockStatus"): read once into places (lockFromZones).
    readonly property var lockKinds: ["clock", "weather", "media", "calendar", "notifs", "battery", "system", "sound", "month", "timer", "power", "storage"]
    readonly property var lockDefault: [
        { id: "unlock", kind: "unlock", a: "mc", dx: 0, dy: 200 },
        { id: "clock-1", kind: "clock", screen: "*", a: "tc", dx: 0, dy: 100, options: { style: "stacked", size: 1.25, zones: false } },
        { id: "notifs-1", kind: "notifs", screen: "", a: "bl", dx: 48, dy: 48 },
        { id: "media-1", kind: "media", screen: "", a: "br", dx: 48, dy: 48, options: { style: "remote", hide: true } }
    ]
    function lockValid(w) {
        return !!w && typeof w.id === "string" && (w.kind === "unlock" || lockKinds.includes(w.kind))
    }
    // Everything on the lock screen, the field included (always there, once).
    readonly property var lockItems: {
        const saved = store.lockV2 ? (store.lockItems || []) : lockFromZones()
        const list = saved.filter(w => lockValid(w))
            .filter((w, i, all) => w.kind !== "unlock" || all.findIndex(x => x.kind === "unlock") === i)
        return list.some(w => w.kind === "unlock") ? list : [lockDefault[0]].concat(list)
    }
    // The cards (all but the field), and the field.
    readonly property var lock: lockItems.filter(w => w.kind !== "unlock")
    readonly property var lockField: lockItems.find(w => w.kind === "unlock")
    // The cards of one screen, as DesktopWidgets lists the desktop's.
    function lockFor(screenName, main) {
        return lock.filter(w => w.screen === "*" ? true
            : (w.screen && w.screen.length > 0) ? (w.screen === screenName || (main && !Quickshell.screens.some(s => s.name === w.screen))) : main)
    }
    // A card's options on the lock screen: its own, in frosted glass unless
    // it has another look; the big clocks on a soft backdrop; the agenda
    // without what its events are.
    function lockOptions(entry) {
        const base = { look: "glass" }
        if (entry.kind === "clock") base.pool = true
        if (entry.kind === "calendar") base.hideTitles = true
        const out = optionsFor(entry.kind, Object.assign(base, entry.options || {}), "desktop")
        out.locked = false
        return out
    }
    function lockEdit(list) { store.lockItems = list; store.lockV2 = true }
    // The four zones of before 0.4.3, as places: top cards in a row along
    // the top, side cards stacked up from the bottom corners, bottom cards
    // in a row along the bottom; the clock and the field where the old
    // column put them.
    function lockFromZones() {
        const old = (store.lockSet ? (store.lock || []) : [{ id: "media-1", kind: "media", zone: "bottom", options: { style: "wide", hide: true } }])
            .filter(w => w && typeof w.id === "string" && lockKinds.includes(w.kind) && ["top", "left", "right", "bottom"].includes(w.zone))
        const layout = ["left", "right"].includes(store.lockLayout) ? store.lockLayout : "center"
        const side = layout === "left" ? "l" : layout === "right" ? "r" : "c"
        const inset = side === "c" ? 0 : 160
        const gap = 24
        const box = w => boxOf(Object.assign({}, w, { options: Object.assign({}, w.options || {}, { size: 1 }) }))
        const out = []
        function row(cards, a, dy) {
            const sizes = cards.map(box)
            const total = sizes.reduce((t, s) => t + s[0], 0) + gap * Math.max(0, cards.length - 1)
            let x = -total / 2
            cards.forEach((c, i) => {
                out.push({ id: c.id, kind: c.kind, screen: "", a: a, dx: Math.round(x + sizes[i][0] / 2), dy: dy, options: c.options || {} })
                x += sizes[i][0] + gap
            })
            return sizes.reduce((m, s) => Math.max(m, s[1]), 0)
        }
        function column(cards, a) {
            let dy = 60
            for (const c of cards.slice().reverse()) {
                out.push({ id: c.id, kind: c.kind, screen: "", a: a, dx: 60, dy: dy, options: c.options || {} })
                dy += box(c)[1] + gap
            }
        }
        const topH = row(old.filter(w => w.zone === "top"), "tc", 40)
        row(old.filter(w => w.zone === "bottom"), "bc", 40)
        column(old.filter(w => w.zone === "left"), "bl")
        column(old.filter(w => w.zone === "right"), "br")
        const clock = ({ large: 1.25, medium: 1, small: 0.75 })[store.lockClock] ?? (store.lockClock === "off" ? 0 : 1.25)
        if (clock > 0) {
            let n = 1
            while (out.some(w => w.id === "clock-" + n)) n += 1
            out.unshift({ id: "clock-" + n, kind: "clock", screen: "*", a: "t" + side, dx: inset, dy: topH > 0 ? 40 + topH + 40 : 100,
                options: { style: "stacked", size: clock, zones: false } })
        }
        if (store.lockStatus !== false && !out.some(w => w.kind === "notifs"))
            out.push({ id: "notifs-1", kind: "notifs", screen: "", a: "m" + side, dx: inset, dy: clock > 0 ? 330 : 120 })
        out.unshift({ id: "unlock", kind: "unlock", a: "m" + side, dx: inset, dy: clock > 0 ? 200 : 0 })
        return out
    }
    // Gives the new card's id. New ones start in the top left corner and
    // step down a little, away from the clock and the field.
    function addLock(kind, screenName, options) {
        if (!lockKinds.includes(kind)) return ""
        let n = 1
        while (lockItems.some(w => w.id === kind + "-" + n)) n += 1
        const step = lock.length % 6
        const entry = { id: kind + "-" + n, kind: kind, screen: screenName || "", a: "tl", dx: 60 + step * 28, dy: 60 + step * 28 }
        if (options && Object.keys(options).length > 0) entry.options = options
        lockEdit(lockItems.concat([entry]))
        return entry.id
    }
    function removeLock(id) { if (id !== "unlock") lockEdit(lockItems.filter(w => w.id !== id)) }
    // Moves a card (or the field) to a point; screenName as for placeDesktop.
    function placeLock(id, screenName, spot) {
        lockEdit(lockItems.map(w => {
            if (w.id !== id) return w
            const out = Object.assign({}, w, { a: spot.a, dx: spot.dx, dy: spot.dy })
            if (screenName !== undefined && screenName !== null && w.kind !== "unlock") out.screen = screenName
            return out
        }))
    }
    function setLockScreen(id, name) { lockEdit(lockItems.map(w => w.id === id && w.kind !== "unlock" ? Object.assign({}, w, { screen: name }) : w)) }
    function setLockOption(id, key, value) {
        lockEdit(lockItems.map(w => w.id !== id ? w
            : Object.assign({}, w, { options: Object.assign({}, w.options || {}, { [key]: value }) })))
    }
    // The desktop's cards, where they are, in place of the lock screen's
    // (the field stays). Kinds the lock screen does not show are left out.
    function lockFromDesktop() {
        const cards = desktop.filter(w => lockKinds.includes(w.kind)).map(w => {
            const p = anchorOf(w)
            return { id: w.id, kind: w.kind, screen: w.screen || "", a: p.a, dx: p.dx, dy: p.dy, options: w.options || {} }
        })
        lockEdit([lockField].concat(cards))
    }
    // Complete looks to start from.
    readonly property var lockPresets: [
        { id: "classic", icon: "schedule", label: Lang.t("Classic"), hint: Lang.t("Big clock, music and notifications below"), items: lockDefault },
        { id: "minimal", icon: "crop_square", label: Lang.t("Minimal"), hint: Lang.t("Just the clock and the field"), items: [
            { id: "unlock", kind: "unlock", a: "mc", dx: 0, dy: 160, options: { style: "dots" } },
            { id: "clock-1", kind: "clock", screen: "*", a: "mc", dx: 0, dy: -120, options: { style: "minimal", size: 1.5, zones: false } }] },
        { id: "dashboard", icon: "dashboard", label: Lang.t("Dashboard"), hint: Lang.t("Weather, agenda, system and music around it"), items: [
            { id: "unlock", kind: "unlock", a: "mc", dx: 0, dy: 220 },
            { id: "clock-1", kind: "clock", screen: "*", a: "tc", dx: 0, dy: 90, options: { style: "line", zones: true } },
            { id: "weather-1", kind: "weather", screen: "", a: "tl", dx: 60, dy: 60 },
            { id: "calendar-1", kind: "calendar", screen: "", a: "ml", dx: 60, dy: 0 },
            { id: "system-1", kind: "system", screen: "", a: "tr", dx: 60, dy: 60 },
            { id: "notifs-1", kind: "notifs", screen: "", a: "mr", dx: 60, dy: 0, options: { style: "list", empty: true } },
            { id: "media-1", kind: "media", screen: "", a: "bc", dx: 0, dy: 48, options: { style: "remote", hide: true } }] },
        { id: "side", icon: "view_sidebar", label: Lang.t("Side"), hint: Lang.t("Clock and field on the left, cards on the right"), items: [
            { id: "unlock", kind: "unlock", a: "ml", dx: 160, dy: 200 },
            { id: "clock-1", kind: "clock", screen: "*", a: "ml", dx: 160, dy: -160, options: { style: "stacked", size: 1.25, zones: false } },
            { id: "weather-1", kind: "weather", screen: "", a: "tr", dx: 80, dy: 80 },
            { id: "media-1", kind: "media", screen: "", a: "mr", dx: 80, dy: 0, options: { style: "cover", hide: true } },
            { id: "notifs-1", kind: "notifs", screen: "", a: "br", dx: 80, dy: 80, options: { style: "list" } }] },
        { id: "analog", icon: "nest_clock_farsight_analog", label: Lang.t("Hands"), hint: Lang.t("A clock face, the month beside it"), items: [
            { id: "unlock", kind: "unlock", a: "bc", dx: 0, dy: 120 },
            { id: "clock-1", kind: "clock", screen: "*", a: "mc", dx: -220, dy: -80, options: { style: "analog", size: 1.25, seconds: true, zones: false } },
            { id: "month-1", kind: "month", screen: "", a: "mc", dx: 240, dy: -80 },
            { id: "notifs-1", kind: "notifs", screen: "", a: "tc", dx: 0, dy: 48 }] }
    ]
    function applyLockPreset(id) {
        const p = lockPresets.find(x => x.id === id)
        if (p) lockEdit(JSON.parse(JSON.stringify(p.items)))
    }
    function resetLock() { store.lockItems = []; store.lockV2 = false; store.lock = []; store.lockSet = false; store.lockClock = "large"; store.lockStatus = true; store.lockLayout = "center" }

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
            property var lockItems: []
            property bool lockV2: false
        }
    }
}
