import QtQuick
import QtQuick.Effects
import QtQuick.Window
import Quickshell
import Quickshell.Widgets
import qs.core
import qs.services
import qs.m3 as M3

// The background of a desktop widget, drawn from its options:
//   look     "solid" a card, "glass" frosted glass (what is behind it,
//            blurred), "liquid" liquid glass (a clear slab that bends
//            what is behind it at its rim and catches a light that turns
//            as the widget moves), "bare" nothing
//   tone     "theme" or a colour (#rrggbb) the card is tinted with
//   corners  "round", "soft" or "square"
//   outline  a thin line around it
//   artBack  (media) the cover, blurred, as the background
// Behind glass is `backdrop` (the wallpaper, live ones too), cut at `area`
// (the card's place on it); without one, glass is a see-through tint.
// On the desktop over a Wallpaper Engine scene the renderer draws the glass
// beneath the card (EngineGlass); the card then only draws what lies on it.
Item {
    id: root

    property var opts: ({})
    property string kind: ""
    property Item backdrop: null
    property rect area: Qt.rect(0, 0, width, height)
    // False while nobody sees it: the blur stops following the wallpaper.
    property bool live: true
    // Hovered or dragged: the outline shows even on a bare card.
    property bool hot: false
    property color hotColour: Theme.alpha(Theme.primary, 0.7)

    readonly property string look: ["solid", "glass", "liquid", "bare"].includes(opts.look) ? opts.look : "solid"
    readonly property bool ownTone: typeof opts.tone === "string" && /^#[0-9a-fA-F]{6}$/.test(opts.tone)
    // A chosen colour is mixed into the surface so the theme's text stays
    // readable on it.
    readonly property color base: ownTone ? Qt.tint(Theme.surfaceContainer, Theme.alpha(opts.tone, Theme.dark ? 0.45 : 0.35)) : Theme.surfaceContainer
    readonly property bool art: kind === "media" && opts.artBack === true && look !== "bare" && Media.available && Media.art.length > 0
    // Liquid glass needs something behind it; without, it is frosted.
    readonly property bool liquid: look === "liquid" && !!backdrop && !art && GraphicsInfo.api !== GraphicsInfo.Software
    property real refraction: 22
    // How strongly the tone tints liquid glass (-1: the default).
    property real tintAlpha: -1
    // Background around the card the rim pulls in (px, at the card's scale).
    readonly property real pad: 26
    // Where the card really is on the backdrop: `area` as given can be off
    // (measured from an item that is not at the backdrop's corner). Measured
    // again whenever it or anything it sits in moves or scales (a glass
    // button inside a widget that is dragged).
    readonly property rect shown: {
        area; width; height
        for (let p = this; p; p = p.parent) { p.x; p.y; p.scale }
        // The backdrop can move too (the lock screen's picture settles).
        if (backdrop) { backdrop.x; backdrop.y; backdrop.scale }
        return backdrop && width > 0 ? mapToItem(backdrop, 0, 0, width, height) : area
    }
    readonly property real k: width > 0 ? shown.width / width : 1
    property real radius: ({ round: Theme.cornerXL, soft: Theme.cornerM, square: 4 })[opts.corners] ?? Theme.cornerXL

    // ---- glass drawn by the scene's renderer ----
    // Only over the real desktop (not a preview in settings).
    readonly property string screenName: backdrop && backdrop.objectName === "voidlineDesktopBack"
        ? (QsWindow.window?.screen?.name ?? "") : ""
    readonly property bool engineGlass: screenName.length > 0 && visible && !art
        && (look === "glass" || look === "liquid") && GraphicsInfo.api !== GraphicsInfo.Software
        && EngineRenderer.glassOn(screenName)
    property int glassId: 0
    // How deep it sits: deeper glass (a button on a card) is drawn later.
    property int glassDepth: 0
    // What it is seen at: its own opacity and that of everything around it
    // (a widget fading in).
    readonly property real seenOpacity: {
        let o = 1
        for (let p = this; p; p = p.parent) o *= p.opacity
        return o
    }
    readonly property string glassLine: !engineGlass || glassId === 0 || seenOpacity <= 0.01 ? "" : ["card",
        look === "liquid" ? 0 : 1,
        shown.x, shown.y, shown.width, shown.height,
        Math.min(radius, Math.min(width, height) / 2) * k, lens.bezel * k, refraction * k, lens.aberration,
        (look === "liquid" ? lens.frost : 48) * k,
        lens.light.x, lens.light.y,
        lens.tint.r, lens.tint.g, lens.tint.b, lens.tint.a, seenOpacity
    ].map(v => typeof v === "number" ? Number(v.toFixed(3)) : v).join(" ")
    property string glassScreen: ""
    onGlassLineChanged: {
        if (glassScreen && glassScreen !== screenName) EngineGlass.drop(glassScreen, glassId)
        glassScreen = screenName
        if (glassLine) EngineGlass.put(screenName, glassId, glassLine, glassDepth)
        else EngineGlass.drop(screenName, glassId)
    }
    Component.onCompleted: {
        let d = 0
        for (let p = parent; p; p = p.parent) ++d
        glassDepth = d
        glassId = EngineGlass.newId()
    }
    Component.onDestruction: if (glassScreen) EngineGlass.drop(glassScreen, glassId)

    // The lens shader clips its own rim. Render directly at screen resolution
    // so enlarging a dial never magnifies a cached clipping mask.
    // Liquid glass: the background around the card too, bent by the
    // shader.
    ShaderEffectSource {
        id: around
        visible: false
        width: root.width + 2 * root.pad
        height: root.height + 2 * root.pad
        sourceItem: root.liquid && !root.engineGlass ? root.backdrop : null
        sourceRect: Qt.rect(root.shown.x - root.pad * root.k, root.shown.y - root.pad * root.k,
            root.shown.width + 2 * root.pad * root.k, root.shown.height + 2 * root.pad * root.k)
        live: root.live
        recursive: false
    }
    ShaderEffect {
        id: lens
        visible: root.liquid && !root.engineGlass
        anchors.fill: parent
        fragmentShader: Qt.resolvedUrl("../assets/shaders/liquidglass.frag.qsb")
        property var source: around
        property size dims: Qt.size(width, height)
        property real radius: root.radius
        property real pad: root.pad
        property real bezel: Math.min(30, Math.min(width, height) * 0.22)
        property real strength: root.refraction
        property real aberration: 0.35
        property real frost: 1.2
        // The light hangs above the middle of the screen: move the
        // widget and the bright rim turns to follow it.
        readonly property real lx: root.backdrop ? root.backdrop.width / 2 : 0
        readonly property real ly: root.backdrop ? -root.backdrop.height * 0.35 : -1
        readonly property real cx: root.shown.x + root.shown.width / 2
        readonly property real cy: root.shown.y + root.shown.height / 2
        readonly property real len: Math.max(1, Math.hypot(lx - cx, ly - cy))
        property point light: Qt.point((lx - cx) / len, (ly - cy) / len)
        property color tint: Theme.alpha(root.ownTone ? root.opts.tone : Theme.surfaceContainer,
            root.tintAlpha >= 0 ? root.tintAlpha : (root.ownTone ? 0.22 : 0.12))
    }

    // A plain card: a rounded rectangle, drawn as shapes, sharp at any size.
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: Theme.alpha(root.base, 0.9)
        visible: root.look === "solid" && !root.art
    }
    // Glass or the cover: cut round as a layer made at the size the card
    // shows (Theme.layerSize), so an enlarged card keeps a clean edge.
    Item {
        anchors.fill: parent
        visible: root.look !== "bare" && !root.liquid && (root.look !== "solid" || root.art)
        layer.enabled: visible
        layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio)
        layer.smooth: true
        layer.effect: M3.RoundMask { radius: Math.min(root.radius, Math.min(root.width, root.height) / 2) }

        // Frosted glass: the wallpaper behind the card, blurred.
        ShaderEffectSource {
            id: behind
            visible: false
            anchors.fill: parent
            sourceItem: (root.look === "glass" || (root.look === "liquid" && !root.liquid)) && !root.art && !root.engineGlass ? root.backdrop : null
            sourceRect: root.shown
            live: root.live
            recursive: false
        }
        MultiEffect {
            visible: !!behind.sourceItem
            anchors.fill: parent
            source: behind
            blurEnabled: true
            blur: 1
            blurMax: 48
            saturation: 0.25
        }
        // The cover, blurred, for the media widget.
        Image {
            id: cover
            visible: false
            anchors.fill: parent
            source: root.art ? Media.art : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(160, 160)
            asynchronous: true
        }
        MultiEffect {
            visible: root.art
            anchors.fill: parent
            source: cover
            blurEnabled: true
            blur: 1
            blurMax: 40
            saturation: 0.3
        }
        // Over glass or the cover: a tint, so text stays readable.
        Rectangle {
            visible: root.look === "glass" || (root.look === "liquid" && !root.liquid) || root.art
            anchors.fill: parent
            color: Theme.alpha(root.base, root.art ? 0.5 : (root.backdrop ? 0.38 : 0.55))
        }
        // A faint light along the top edge of glass.
        Rectangle {
            visible: root.look === "glass"
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0; color: Theme.alpha("#FFFFFF", 0.07) }
                GradientStop { position: 0.4; color: "transparent" }
            }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: "transparent"
        border.pixelAligned: false
        border.width: root.hot || (root.look !== "bare" && root.opts.outline !== false) ? 1 / Math.max(1, root.k) : 0
        border.color: root.hot ? root.hotColour
            : root.look === "glass" || root.look === "liquid" ? Theme.alpha("#FFFFFF", root.liquid ? 0.08 : 0.14) : Theme.alpha(Theme.outlineVariant, 0.5)
    }
}
