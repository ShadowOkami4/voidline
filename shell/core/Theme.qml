pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick

// Material 3 Expressive tokens: colour roles, shape scale, type scale.
// Colours are derived from one seed (the accent, or the wallpaper when
// "wallpaperColors" is on) with a small HSL tonal generator, so the shell
// needs no external palette tool.
Singleton {
    id: root

    readonly property bool dark: Config.dark
    readonly property color seed: (Config.wallpaperColors && Config.wallpaper.length > 0 && quantizer.colors.length > 0)
        ? wallSeeds[Math.max(0, Math.min(Config.wallPick, wallSeeds.length - 1))] : Config.accent
    // Up to four seeds from the wallpaper, best first, each a clearly
    // different hue, so every one gives its own scheme.
    readonly property var wallSeeds: rankSeeds(quantizer.colors)

    // --- colour roles -----------------------------------------------------
    readonly property color primary: tone(seed, 0, dark ? 0.76 : 0.42, 0.70)
    readonly property color inkOnPrimary: tone(seed, 0, dark ? 0.16 : 0.99, 0.45)
    readonly property color primaryContainer: tone(seed, 0, dark ? 0.30 : 0.90, 0.48)
    readonly property color inkOnPrimaryContainer: tone(seed, 0, dark ? 0.92 : 0.16, 0.60)
    readonly property color secondary: tone(seed, 0.04, dark ? 0.78 : 0.40, 0.26)
    readonly property color secondaryContainer: tone(seed, 0.04, dark ? 0.26 : 0.90, 0.22)
    readonly property color inkOnSecondaryContainer: tone(seed, 0.04, dark ? 0.90 : 0.16, 0.30)
    readonly property color tertiary: tone(seed, 0.16, dark ? 0.78 : 0.42, 0.48)
    readonly property color tertiaryContainer: tone(seed, 0.16, dark ? 0.28 : 0.90, 0.36)
    readonly property color inkOnTertiaryContainer: tone(seed, 0.16, dark ? 0.92 : 0.16, 0.45)
    readonly property color error: dark ? "#FFB4AB" : "#BA1A1A"
    readonly property color errorContainer: dark ? "#93000A" : "#FFDAD6"
    readonly property color inkOnErrorContainer: dark ? "#FFDAD6" : "#410002"

    readonly property color surface: tone(seed, 0, dark ? 0.065 : 0.975, 0.10)
    readonly property color surfaceContainerLow: tone(seed, 0, dark ? 0.095 : 0.955, 0.10)
    readonly property color surfaceContainer: tone(seed, 0, dark ? 0.125 : 0.935, 0.10)
    readonly property color surfaceContainerHigh: tone(seed, 0, dark ? 0.165 : 0.905, 0.10)
    readonly property color surfaceContainerHighest: tone(seed, 0, dark ? 0.21 : 0.875, 0.10)
    readonly property color ink: Config.highContrast ? (dark ? "#FFFFFF" : "#000000") : tone(seed, 0, dark ? 0.92 : 0.10, 0.08)
    readonly property color inkMuted: Config.highContrast ? (dark ? "#E6E6E6" : "#1E1E1E") : tone(seed, 0, dark ? 0.74 : 0.30, 0.10)
    readonly property color outline: tone(seed, 0, dark ? 0.52 : 0.48, 0.08)
    readonly property color outlineVariant: Config.highContrast ? (dark ? "#B4B4B4" : "#4A4A4A") : tone(seed, 0, dark ? 0.26 : 0.80, 0.10)
    readonly property color scrim: Qt.rgba(0, 0, 0, 0.32)
    readonly property color shadow: "#000000"

    // --- shape scale (M3 Expressive corner tokens) ------------------------
    readonly property int cornerXS: 4
    readonly property int cornerS: 8
    readonly property int cornerM: 12
    readonly property int cornerL: 16
    readonly property int cornerLInc: 20
    readonly property int cornerXL: 28
    readonly property int cornerXLInc: 32
    readonly property int cornerXXL: 48
    readonly property int cornerFull: 999

    // --- type --------------------------------------------------------------
    readonly property var families: Qt.fontFamilies()
    readonly property string font: Config.font.length > 0 && families.includes(Config.font) ? Config.font
        : families.includes("Roboto Flex") ? "Roboto Flex"
        : (families.includes("Roboto") ? "Roboto"
            : (families.includes("Inter") ? "Inter" : "Noto Sans"))
    readonly property string iconFont: families.includes("Material Symbols Rounded")
        ? "Material Symbols Rounded" : "Material Symbols Outlined"
    readonly property bool iconFontAvailable: families.includes("Material Symbols Rounded")
        || families.includes("Material Symbols Outlined")

    readonly property int textLabelS: 11
    readonly property int textLabel: 12
    readonly property int textBody: 14
    readonly property int textTitle: 16
    readonly property int textHeadline: 24
    readonly property int textDisplay: 44

    // --- wallpaper palette --------------------------------------------------
    // A Wallpaper Engine item's colours come from its preview rendered with
    // your settings (engine-preview.py), if there is one, else from the
    // workshop's own preview.
    readonly property string engineEntry: {
        const e = Config.entryFor(Quickshell.screens[0]?.name ?? "")
        return e.startsWith("engine:") ? e : ""
    }
    readonly property string renderedPath: engineEntry
        ? Quickshell.env("HOME") + "/.config/voidline/previews/" + Config.engineOf(engineEntry).replace(/\/+$/, "").split("/").pop() + ".png" : ""
    property string renderedShot: ""
    property bool quantizerHold: false
    function lookForRendered() {
        renderedCheck.running = false
        if (!renderedPath) { renderedShot = ""; return }
        renderedCheck.path = renderedPath
        renderedCheck.command = ["test", "-s", renderedPath]
        renderedCheck.running = true
    }
    onRenderedPathChanged: lookForRendered()
    Component.onCompleted: { lookForRendered(); if (engineDir) autoRender.restart() }
    property Process renderedCheck: Process {
        property string path: ""
        onExited: code => {
            root.renderedShot = code === 0 ? path : ""
            // The same file drawn anew: read it again.
            root.quantizerHold = true
            Qt.callLater(() => root.quantizerHold = false)
        }
    }
    property Connections previewWatch: Connections {
        target: Config
        function onPreviewStampChanged() { root.lookForRendered() }
    }
    // The preview is rendered by itself: when a Wallpaper Engine item is
    // chosen without a picture of your settings, and a moment after its
    // settings change, so the colours follow without a visit to Settings.
    readonly property string engineDir: engineEntry ? Config.engineOf(engineEntry) : ""
    readonly property string previewTool: Quickshell.shellDir + "/engine-preview.py"
    onEngineDirChanged: if (engineDir) autoRender.restart()
    property Connections settingsWatch: Connections {
        target: Config
        function onWallpaperSettingsChanged() { if (root.engineDir) autoRender.restart() }
    }
    property Timer autoRender: Timer {
        interval: 1500
        onTriggered: {
            // One at a time; a change during a render renders again after it.
            if (autoInfo.running || autoShot.running) { restart(); return }
            autoInfo.command = ["python3", "-I", root.previewTool, "info", root.engineDir]
            autoInfo.running = true
        }
    }
    property Process autoInfo: Process {
        stdout: StdioCollector {
            onStreamFinished: {
                let i = {}
                try { i = JSON.parse(text) } catch (e) { return }
                if (!i.dir || i.fresh || i.type === "video" || i.dir !== root.engineDir) return
                autoShot.command = ["python3", "-I", root.previewTool, "capture", i.dir]
                autoShot.running = true
            }
        }
    }
    property Process autoShot: Process {
        onExited: Config.previewStamp++
    }
    property ColorQuantizer quantizer: ColorQuantizer {
        source: root.quantizerHold || !(Config.wallpaperColors && Config.wallpaper.length > 0) ? ""
            : "file://" + (root.renderedShot || Config.wallpaperPath)
        depth: 3
        rescaleSize: 64
    }

    function hsl(c) {
        const max = Math.max(c.r, c.g, c.b), min = Math.min(c.r, c.g, c.b), d = max - min
        const l = (max + min) / 2
        let h = 0
        if (d > 0.0001) {
            if (max === c.r) h = ((c.g - c.b) / d) % 6
            else if (max === c.g) h = (c.b - c.r) / d + 2
            else h = (c.r - c.g) / d + 4
            h = ((h * 60) + 360) % 360 / 360
        }
        return { h: h, s: d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1)), l: l }
    }

    // Same hue family as the seed, at a fixed lightness, saturation scaled by
    // `chroma` (0..1) so a grey seed gives a grey theme.
    function tone(c, hueShift, lightness, chroma) {
        const v = hsl(c), k = strength * chroma
        // Vivid also pulls surfaces and containers a little further from
        // plain grey or white, so the difference shows on big areas.
        const l = lightness + (strength > 1 ? (lightness > 0.5 ? -1 : 1) * (strength - 1) * 0.02 * (chroma < 0.3 ? 1 : 0) : 0)
        return Qt.hsla((v.h + hueShift + 1) % 1, Math.min(1, v.s * k + (v.s > 0.05 ? k * 0.12 : 0)), Math.max(0, Math.min(1, l)), 1)
    }
    // How strongly the palette shapes the shell: 0.2 (subtle) .. 1 (standard,
    // the middle of the slider) .. 2 (vivid). Saved as Config.colorIntensity.
    readonly property real strength: {
        const i = Math.max(0, Math.min(1, Config.colorIntensity))
        return i <= 0.5 ? 0.2 + 1.6 * i : 1 + (i - 0.5) * 2
    }
    function intensityName(i) {
        return i < 0.2 ? Lang.t("Subtle") : i < 0.4 ? Lang.t("Soft") : i <= 0.6 ? Lang.t("Standard") : i <= 0.8 ? Lang.t("Rich") : Lang.t("Vivid")
    }

    function rankSeeds(colors) {
        const scored = []
        for (let i = 0; i < colors.length; ++i) {
            const v = hsl(colors[i])
            scored.push({ c: colors[i], h: v.h, s: v.s, score: v.s * 0.8 + (1 - Math.min(1, Math.abs(v.l - 0.52) * 1.5)) * 0.2 })
        }
        scored.sort((a, b) => b.score - a.score)
        const out = []
        for (const x of scored) {
            if (out.length >= 4) break
            if (out.some(o => { const d = Math.abs(o.h - x.h); return Math.min(d, 1 - d) < 0.06 })) continue
            out.push(x)
        }
        return out.length > 0 ? out.map(x => x.c) : (colors.length > 0 ? [colors[0]] : [])
    }

    function pickSeed(colors) {
        let best = colors[0], bestScore = -1
        for (let i = 0; i < colors.length; ++i) {
            const v = hsl(colors[i])
            const score = v.s * 0.8 + (1 - Math.min(1, Math.abs(v.l - 0.52) * 1.5)) * 0.2
            if (score > bestScore) { bestScore = score; best = colors[i] }
        }
        return best
    }

    // Colour families for icon containers: the same tone at different hues,
    // so a list of settings is colourful but still belongs to the palette.
    readonly property var hueShifts: [0, 0.14, 0.30, 0.52, 0.68, 0.84]
    function hueContainer(i) { return tone(seed, hueShifts[i % hueShifts.length], dark ? 0.30 : 0.86, 0.55) }
    function hueInk(i) { return tone(seed, hueShifts[i % hueShifts.length], dark ? 0.90 : 0.20, 0.65) }

    // Pick the higher contrast foreground for an arbitrary opaque fill.
    function symbolInk(c) {
        function linear(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
        const luminance = 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
        return luminance > 0.179 ? "#000000" : "#ffffff"
    }

    // `c` a color or a colour string ("#rrggbb"): a string has no r, g, b of
    // its own, which made every Theme.alpha("#FFFFFF", …) black.
    function alpha(c, a) {
        const k = typeof c === "string" ? Qt.color(c) : c
        return Qt.rgba(k.r, k.g, k.b, a)
    }
    // True when `item` sits inside something drawn larger than it is (an
    // enlarged desktop widget, a shrunk preview: an ancestor with
    // `sharpen: true`). Text, symbols and shapes then use their scalable
    // way of drawing; the usual one is sharper at 1:1 but turns blocky
    // when scaled. Follows the item when it is moved elsewhere.
    // The glass widget `item` sits in, if any: the nearest item above it
    // with `widgetGlass` ("liquid", "glass" or "" for a solid card),
    // `widgetBackdrop` (the wallpaper), `widgetLive` and `widgetTint`
    // (how much colour glass controls take). Controls inside turn to glass
    // to match (Pressable, Toggle, ExpSlider, Well).
    function glassContext(item) {
        for (let p = item ? item.parent : null; p; p = p.parent)
            if (p.widgetGlass !== undefined) return p
        return null
    }
    // #rrggbb of a colour (the renderer and WidgetCard take tones so).
    function hex(c) {
        const k = typeof c === "string" ? Qt.color(c) : c
        const h = v => ("0" + Math.round(Math.max(0, Math.min(1, v)) * 255).toString(16)).slice(-2)
        return "#" + h(k.r) + h(k.g) + h(k.b)
    }
    function scaledUp(item) {
        for (let p = item ? item.parent : null, i = 0; p && i < 48; p = p.parent, ++i)
            if (p.sharpen === true) return true
        return false
    }
    // How many times larger than its own size `item` shows on screen: the
    // scale of the item and of everything it sits in (an enlarged widget),
    // to the nearest quarter, never below 1. What is painted or cached as a
    // picture (canvases, layers, masks) is made at that size, so an enlarged
    // widget is drawn sharp at its size instead of blown up from a small one.
    function renderScale(item) {
        let k = 1
        for (let p = item, i = 0; p && i < 48; p = p.parent, ++i) k *= p.scale
        return Math.max(1, Math.min(4, Math.round(k * 4) / 4))
    }
    // The texture size for `item`'s layer at that scale (dpr: the screen's
    // Screen.devicePixelRatio); empty, the usual size, when it is not enlarged.
    // Never below the item's own size: with the interface scaled down
    // (uiScale < 1, a ratio under 1) a smaller texture lost whole columns of
    // pixels and text in it came out garbled. Layers that use this are
    // smooth, so the larger texture is scaled down cleanly.
    function layerSize(item, dpr) {
        const k = renderScale(item)
        return k === 1 || !item ? Qt.size(0, 0)
            : Qt.size(Math.ceil(item.width * k * Math.max(1, dpr || 1)), Math.ceil(item.height * k * Math.max(1, dpr || 1)))
    }
}
