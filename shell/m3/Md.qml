pragma Singleton

import Quickshell
import QtQuick
import qs.core

// Material 3 system tokens for Voidline 0.4.2 "Starlight": colour scheme, type scale,
// shape, spacing and motion. The scheme is built like Material's dynamic
// colour: five tonal palettes from one seed (Voidline's accent or wallpaper
// colour), each colour picked by tone (CIE L*) at the palette's hue and
// chroma, then the roles take fixed tones for dark and light. The colour
// intensity scales every palette's chroma, neutrals included.
Singleton {
    id: md

    // The same seed the shell's Theme uses (wallpaper colour or accent).
    readonly property bool dark: Config.dark
    readonly property color seed: Theme.seed

    // ---- colour science (sRGB <-> CIE Lab/LCh, D65) -------------------------------
    function lin(v) { return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4) }
    function gam(v) { return v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055 }
    function lchOf(c) {
        const r = lin(c.r), g = lin(c.g), b = lin(c.b)
        const x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
        const y = 0.2126 * r + 0.7152 * g + 0.0722 * b
        const z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
        const f = t => t > 0.008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116
        const fx = f(x), fy = f(y), fz = f(z)
        const L = 116 * fy - 16, A = 500 * (fx - fy), B = 200 * (fy - fz)
        return { l: L, c: Math.hypot(A, B), h: (Math.atan2(B, A) * 180 / Math.PI + 360) % 360 }
    }
    function rgbOf(L, C, H) {
        const A = C * Math.cos(H * Math.PI / 180), B = C * Math.sin(H * Math.PI / 180)
        const fy = (L + 16) / 116, fx = fy + A / 500, fz = fy - B / 200
        const inv = t => t * t * t > 0.008856 ? t * t * t : (t - 16 / 116) / 7.787
        const x = inv(fx) * 0.95047, y = inv(fy), z = inv(fz) * 1.08883
        return [gam(3.2406 * x - 1.5372 * y - 0.4986 * z), gam(-0.9689 * x + 1.8758 * y + 0.0415 * z), gam(0.0557 * x - 0.2040 * y + 1.0570 * z)]
    }
    // A colour at tone T (0..100) of a palette; chroma is reduced until it fits sRGB.
    function tone(p, T) {
        let lo = 0, hi = p.c, rgb = rgbOf(T, hi, p.h)
        const ok = v => v.every(x => x >= -0.0001 && x <= 1.0001)
        if (!ok(rgb)) {
            for (let i = 0; i < 14; ++i) { const mid = (lo + hi) / 2; if (ok(rgbOf(T, mid, p.h))) lo = mid; else hi = mid }
            rgb = rgbOf(T, lo, p.h)
        }
        return Qt.rgba(Math.max(0, Math.min(1, rgb[0])), Math.max(0, Math.min(1, rgb[1])), Math.max(0, Math.min(1, rgb[2])), 1)
    }

    // ---- palettes -----------------------------------------------------------------------
    readonly property var key: lchOf(seed)
    // Intensity 0 .. 0.5 .. 1 -> chroma factor 0.25 .. 1 .. 1.9.
    readonly property real k: { const i = Math.max(0, Math.min(1, Config.colorIntensity)); return i <= 0.5 ? 0.25 + 1.5 * i : 1 + (i - 0.5) * 1.8 }
    // Primary chroma is capped near the seed's own: far beyond it Lab bends
    // violet towards blue, and the accent would stop looking like itself.
    readonly property var pPrimary: paletteSet(key, Config.colorStyle).p
    readonly property var pSecondary: paletteSet(key, Config.colorStyle).s
    readonly property var pTertiary: paletteSet(key, Config.colorStyle).t
    readonly property var pNeutral: paletteSet(key, Config.colorStyle).n
    readonly property var pNeutralVariant: paletteSet(key, Config.colorStyle).nv
    // The five palettes of one seed in one scheme style (also used for the
    // small scheme swatches of other seeds and styles).
    function paletteSet(kc, style) {
        const pc = Math.min(Math.max(36, kc.c) * k, Math.max(48, kc.c * 1.25))
        const h = kc.h, n = 4 * k + (k > 1 ? (k - 1) * 4 : 0)
        switch (style) {
        case "vibrant": return { p: { h: h, c: Math.max(pc, 56 * k) }, s: { h: (h + 15) % 360, c: 28 * k }, t: { h: (h + 35) % 360, c: 36 * k }, n: { h: h, c: n * 1.6 }, nv: { h: h, c: 12 * k } }
        case "expressive": return { p: { h: h, c: pc }, s: { h: (h + 45) % 360, c: 22 * k }, t: { h: (h + 160) % 360, c: 40 * k }, n: { h: (h + 15) % 360, c: n * 1.3 }, nv: { h: (h + 15) % 360, c: 10 * k } }
        case "neutral": return { p: { h: h, c: 12 * k }, s: { h: h, c: 6 * k }, t: { h: (h + 60) % 360, c: 10 * k }, n: { h: h, c: 1.5 * k }, nv: { h: h, c: 3 * k } }
        default: return { p: { h: h, c: pc }, s: { h: h, c: 16 * k }, t: { h: (h + 60) % 360, c: 24 * k + 4 }, n: { h: h, c: n }, nv: { h: h, c: 8 * k } }
        }
    }
    // Primary, secondary and tertiary of a seed in a style (style cards).
    function accents(seedColor, style) {
        const ps = paletteSet(lchOf(seedColor), style)
        return [t(ps.p, 80, 40), t(ps.s, 80, 40), t(ps.t, 80, 40)]
    }
    // [primary, secondary container, tertiary, surface container] for a swatch.
    function swatch(seedColor, style) {
        const ps = paletteSet(lchOf(seedColor), style)
        return [t(ps.p, 80, 40), t(ps.s, 30, 90), t(ps.t, 70, 60), t(ps.n, 12, 94)]
    }
    readonly property var pError: ({ h: 25, c: 84 })
    function t(p, darkTone, lightTone) { return tone(p, dark ? darkTone : lightTone) }

    // ---- colour roles (names: X and XInk = on-X) -------------------------------------
    readonly property color primary: t(pPrimary, 80, 40)
    readonly property color primaryInk: t(pPrimary, 20, 100)
    readonly property color primaryContainer: t(pPrimary, 30, 90)
    readonly property color primaryContainerInk: t(pPrimary, 90, 10)
    readonly property color secondary: t(pSecondary, 80, 40)
    readonly property color secondaryInk: t(pSecondary, 20, 100)
    readonly property color secondaryContainer: t(pSecondary, 30, 90)
    readonly property color secondaryContainerInk: t(pSecondary, 90, 10)
    readonly property color tertiary: t(pTertiary, 80, 40)
    readonly property color tertiaryInk: t(pTertiary, 20, 100)
    readonly property color tertiaryContainer: t(pTertiary, 30, 90)
    readonly property color tertiaryContainerInk: t(pTertiary, 90, 10)
    readonly property color error: t(pError, 80, 40)
    readonly property color errorInk: t(pError, 20, 100)
    readonly property color errorContainer: t(pError, 30, 90)
    readonly property color errorContainerInk: t(pError, 90, 10)
    readonly property color surface: t(pNeutral, 6, 98)
    readonly property color surfaceDim: t(pNeutral, 6, 87)
    readonly property color surfaceBright: t(pNeutral, 24, 98)
    readonly property color surfaceContainerLowest: t(pNeutral, 4, 100)
    readonly property color surfaceContainerLow: t(pNeutral, 10, 96)
    readonly property color surfaceContainer: t(pNeutral, 12, 94)
    readonly property color surfaceContainerHigh: t(pNeutral, 17, 92)
    readonly property color surfaceContainerHighest: t(pNeutral, 22, 90)
    readonly property color surfaceInk: t(pNeutral, 90, 10)
    readonly property color surfaceVariantInk: t(pNeutralVariant, 80, 30)
    readonly property color outline: t(pNeutralVariant, 60, 50)
    readonly property color outlineVariant: t(pNeutralVariant, 30, 80)
    readonly property color inverseSurface: t(pNeutral, 90, 20)
    readonly property color inverseSurfaceInk: t(pNeutral, 20, 95)
    readonly property color inversePrimary: t(pPrimary, 40, 80)
    readonly property color scrim: "#000000"
    // Accent families for leading icons in lists (fixed tones, own hues).
    function accent(i) { return tone({ h: (key.h + [0, 60, 150, 210, 280, 320][i % 6]) % 360, c: 30 * k + 6 }, dark ? 30 : 90) }
    function accentInk(i) { return tone({ h: (key.h + [0, 60, 150, 210, 280, 320][i % 6]) % 360, c: 40 * k + 6 }, dark ? 90 : 10) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }

    // A fixed colour (the window lights, a warning red) pulled a little
    // toward the seed, as M3 harmonizes custom colours: hue moves by half
    // the distance, at most 15°, so red stays red.
    function harmonize(c) {
        const l = lchOf(typeof c === "string" ? Qt.lighter(c, 1) : c)
        const d = ((key.h - l.h + 540) % 360) - 180
        const rgb = rgbOf(l.l, l.c, (l.h + Math.sign(d) * Math.min(Math.abs(d) * 0.5, 15) + 360) % 360)
        return Qt.rgba(Math.max(0, Math.min(1, rgb[0])), Math.max(0, Math.min(1, rgb[1])), Math.max(0, Math.min(1, rgb[2])), 1)
    }

    // The bar of a style in one of four tones. Everything on it takes its
    // ink from here, so a tinted or accent bar keeps its contrast.
    //   neutral  the style's surface      tinted   a low-chroma primary
    //   accent   primary container        glass    the surface, see-through
    // a = opacity (Config.barOpacity): -1 = the style's own.
    function bar(style, toneName, a) {
        const soft = { h: pPrimary.h, c: Math.min(pPrimary.c, 18) }
        let p
        if (toneName === "tinted") p = { bg: t(soft, 16, 93), ink: t(pPrimary, 90, 12), inkVar: t(soft, 75, 35), chip: t(soft, 24, 86), line: t(soft, 32, 80) }
        else if (toneName === "accent") p = { bg: primaryContainer, ink: primaryContainerInk, inkVar: alpha(primaryContainerInk, 0.72), chip: t(pPrimary, 40, 80), line: alpha(primaryContainerInk, 0.3) }
        else p = { bg: style === "macos" ? surface : style === "windows" ? surfaceContainerLow : surfaceContainer,
                   ink: surfaceInk, inkVar: surfaceVariantInk, chip: surfaceContainerHighest, line: outlineVariant }
        p.a = a >= 0 ? a : toneName === "glass" ? 0.6 : style === "macos" ? 0.8 : 1
        return p
    }
    // The bar as it is now: the chosen tone (an older own colour, barTint,
    // still counts when no tone is chosen) at the chosen opacity.
    readonly property string barTone: ["neutral", "tinted", "accent", "glass"].includes(Config.barTone) ? Config.barTone : "neutral"
    readonly property bool barOwnColour: Config.barTone === "" && /^#[0-9a-f]{6}$/i.test(Config.barTint)
    readonly property var barPal: {
        const p = bar(Style.name || Config.style, barTone, Config.barOpacity < 0 ? -1 : Math.min(1, Config.barOpacity / 100))
        if (barOwnColour) {
            const c = Qt.color(Config.barTint), light = 0.299 * c.r + 0.587 * c.g + 0.114 * c.b > 0.55
            p.bg = c
            p.ink = light ? "#1b1b1f" : "#f2f0f4"
            p.inkVar = alpha(p.ink, 0.72)
            p.chip = alpha(p.ink, 0.12)
            p.line = alpha(p.ink, 0.2)
        }
        return p
    }
    readonly property color barColor: alpha(barPal.bg, barPal.a)
    // Behind a coloured or see-through bar, groups get their own backing.
    readonly property bool barProtect: barOwnColour || barPal.a < 0.45
    // State layers: hover 8 %, focus 10 %, pressed 10 %, dragged 16 %.
    readonly property real hoverOpacity: 0.08
    readonly property real focusOpacity: 0.10
    readonly property real pressOpacity: 0.10
    readonly property real dragOpacity: 0.16

    // ---- type scale ---------------------------------------------------------------------------
    readonly property string font: Theme.font
    readonly property string iconFont: Theme.iconFont
    readonly property var type: ({
        displayLarge:   { size: 57, line: 64, weight: 400, track: -0.25 },
        displayMedium:  { size: 45, line: 52, weight: 400, track: 0 },
        displaySmall:   { size: 36, line: 44, weight: 400, track: 0 },
        headlineLarge:  { size: 32, line: 40, weight: 400, track: 0 },
        headlineMedium: { size: 28, line: 36, weight: 400, track: 0 },
        headlineSmall:  { size: 24, line: 32, weight: 400, track: 0 },
        titleLarge:     { size: 22, line: 28, weight: 400, track: 0 },
        titleMedium:    { size: 16, line: 24, weight: 500, track: 0.15 },
        titleSmall:     { size: 14, line: 20, weight: 500, track: 0.1 },
        bodyLarge:      { size: 16, line: 24, weight: 400, track: 0.5 },
        bodyMedium:     { size: 14, line: 20, weight: 400, track: 0.25 },
        bodySmall:      { size: 12, line: 16, weight: 400, track: 0.4 },
        labelLarge:     { size: 14, line: 20, weight: 500, track: 0.1 },
        labelMedium:    { size: 12, line: 16, weight: 500, track: 0.5 },
        labelSmall:     { size: 11, line: 16, weight: 500, track: 0.5 }
    })

    // ---- shape ------------------------------------------------------------------------------------
    readonly property int cornerXS: 4
    readonly property int cornerS: 8
    readonly property int cornerM: 12
    readonly property int cornerL: 16
    readonly property int cornerLI: 20
    readonly property int cornerXL: 28
    readonly property int cornerXLI: 32
    readonly property int cornerXXL: 48
    readonly property int cornerFull: 9999

    // ---- spacing (4 dp grid, 8 dp rhythm) ----------------------------------------------------
    readonly property int s1: 4
    readonly property int s2: 8
    readonly property int s3: 12
    readonly property int s4: 16
    readonly property int s6: 24
    readonly property int s8: 32
    readonly property int s12: 48

    // ---- motion ----------------------------------------------------------------------------------
    readonly property var emphasized: [0.2, 0, 0, 1, 1, 1]
    readonly property var emphasizedDecelerate: [0.05, 0.7, 0.1, 1, 1, 1]
    readonly property var emphasizedAccelerate: [0.3, 0, 0.8, 0.15, 1, 1]
    readonly property var standard: [0.2, 0, 0, 1, 1, 1]
    readonly property int short2: 100
    readonly property int short3: 150
    readonly property int short4: 200
    readonly property int medium2: 300
    readonly property int medium4: 400
    readonly property int long2: 500

    // ---- window size classes -----------------------------------------------------------------
    function sizeClass(w) { return w < 600 ? "compact" : w < 840 ? "medium" : w < 1200 ? "expanded" : w < 1600 ? "large" : "xlarge" }
}
