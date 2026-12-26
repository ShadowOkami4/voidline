import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// Behind a clock that has no card: the wallpaper under it, blurred and a
// little darker, fading out softly past its edges. A busy picture then no
// longer shows through the gaps and holes of the digits, and the clock
// still stands free on the wallpaper. Fill the clock with it; `spread` is
// how far the soft edge reaches past it.
Item {
    id: root
    property Item backdrop: null
    property bool live: true
    property real spread: 96
    // How much darker than the picture (0 = not at all).
    property real dim: 0.15

    // Where it really is on the backdrop, measured again whenever it or
    // anything it sits in moves or scales (as WidgetCard does).
    readonly property rect shown: {
        width; height; spread
        for (let p = this; p; p = p.parent) { p.x; p.y; p.scale }
        if (backdrop) { backdrop.x; backdrop.y; backdrop.scale; backdrop.width; backdrop.height }
        return backdrop && width > 0 ? mapToItem(backdrop, -spread, -spread, width + 2 * spread, height + 2 * spread) : Qt.rect(0, 0, 0, 0)
    }

    ShaderEffectSource {
        id: picture
        visible: false
        x: -root.spread; y: -root.spread
        width: root.width + 2 * root.spread
        height: root.height + 2 * root.spread
        sourceItem: root.backdrop
        sourceRect: root.shown
        live: root.live
        recursive: false
    }
    // Solid in the middle, gone at the edge: an ellipse that fades out (a
    // round gradient stretched to the clock's shape; a canvas would not
    // paint while hidden).
    Item {
        id: fade
        visible: false
        x: picture.x; y: picture.y
        width: picture.width; height: picture.height
        layer.enabled: true
        Shape {
            width: 200; height: 200
            transform: Scale { xScale: fade.width / 200; yScale: fade.height / 200 }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: 100; centerY: 100; centerRadius: 100
                    focalX: 100; focalY: 100
                    GradientStop { position: 0; color: "#ff000000" }
                    GradientStop { position: 0.5; color: "#eb000000" }
                    GradientStop { position: 0.78; color: "#70000000" }
                    GradientStop { position: 1; color: "#00000000" }
                }
                startX: 0; startY: 0
                PathLine { x: 200; y: 0 }
                PathLine { x: 200; y: 200 }
                PathLine { x: 0; y: 200 }
                PathLine { x: 0; y: 0 }
            }
        }
    }
    MultiEffect {
        visible: !!root.backdrop
        x: picture.x; y: picture.y
        width: picture.width; height: picture.height
        source: picture
        blurEnabled: true
        blur: 1
        blurMax: 64
        brightness: -root.dim
        saturation: -0.25
        maskEnabled: true
        maskSource: fade
        // The mask's own softness, as it is (0.5 and a full spread).
        maskThresholdMin: 0.5
        maskSpreadAtMin: 1
    }
}
