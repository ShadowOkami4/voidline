import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.core
import qs.services

// The background of a desktop widget, drawn from its options:
//   look     "solid" a card, "glass" frosted glass (what is behind it,
//            blurred), "bare" nothing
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

    readonly property string look: ["solid", "glass", "bare"].includes(opts.look) ? opts.look : "solid"
    readonly property bool ownTone: typeof opts.tone === "string" && /^#[0-9a-fA-F]{6}$/.test(opts.tone)
    // A chosen colour is mixed into the surface so the theme's text stays
    // readable on it.
    readonly property color base: ownTone ? Qt.tint(Theme.surfaceContainer, Theme.alpha(opts.tone, Theme.dark ? 0.45 : 0.35)) : Theme.surfaceContainer
    readonly property bool art: kind === "media" && opts.artBack === true && look !== "bare" && Media.available && Media.art.length > 0
    readonly property real radius: ({ round: Theme.cornerXL, soft: Theme.cornerM, square: 4 })[opts.corners] ?? Theme.cornerXL

    ClippingRectangle {
        anchors.fill: parent
        radius: root.radius
        color: root.look === "solid" && !root.art ? Theme.alpha(root.base, 0.9) : "transparent"
        visible: root.look !== "bare"

        // Frosted glass: the wallpaper behind the card, blurred.
        ShaderEffectSource {
            id: behind
            visible: false
            anchors.fill: parent
            sourceItem: root.look === "glass" && !root.art ? root.backdrop : null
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
            visible: root.look === "glass" || root.art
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
        border.width: root.hot || (root.look !== "bare" && root.opts.outline !== false) ? 1 : 0
        border.color: root.hot ? root.hotColour
            : root.look === "glass" ? Theme.alpha("#FFFFFF", 0.14) : Theme.alpha(Theme.outlineVariant, 0.5)
    }
}
