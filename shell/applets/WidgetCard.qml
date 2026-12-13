import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.core
import qs.services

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
    // Background around the card the rim pulls in (px, at the card's scale).
    readonly property real pad: 26
    readonly property real k: width > 0 ? area.width / width : 1
    property real radius: ({ round: Theme.cornerXL, soft: Theme.cornerM, square: 4 })[opts.corners] ?? Theme.cornerXL

    // The lens shader clips its own rim. Render directly at screen resolution
    // so enlarging a dial never magnifies a cached clipping mask.
    // Liquid glass: the background around the card too, bent by the
    // shader.
    ShaderEffectSource {
        id: around
        visible: false
        width: root.width + 2 * root.pad
        height: root.height + 2 * root.pad
        sourceItem: root.liquid ? root.backdrop : null
        sourceRect: Qt.rect(root.area.x - root.pad * root.k, root.area.y - root.pad * root.k,
            root.area.width + 2 * root.pad * root.k, root.area.height + 2 * root.pad * root.k)
        live: root.live
        recursive: false
    }
    ShaderEffect {
        id: lens
        visible: root.liquid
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
        readonly property real cx: root.area.x + root.area.width / 2
        readonly property real cy: root.area.y + root.area.height / 2
        readonly property real len: Math.max(1, Math.hypot(lx - cx, ly - cy))
        property point light: Qt.point((lx - cx) / len, (ly - cy) / len)
        property color tint: Theme.alpha(root.ownTone ? root.opts.tone : Theme.surfaceContainer, root.ownTone ? 0.22 : 0.12)
    }

    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.look === "solid" && !root.art ? Theme.alpha(root.base, 0.9) : "transparent"
        visible: root.look !== "bare" && !root.liquid

        // Frosted glass: the wallpaper behind the card, blurred.
        ShaderEffectSource {
            id: behind
            visible: false
            anchors.fill: parent
            sourceItem: (root.look === "glass" || (root.look === "liquid" && !root.liquid)) && !root.art ? root.backdrop : null
            sourceRect: root.area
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
