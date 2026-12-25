import QtQuick
import QtQuick.Shapes
import qs.core

// Stands in for a Wallpaper Engine scene where the scene itself cannot be
// shown (while it loads, in previews): the theme's colours as soft light on
// the surface, rather than its preview picture blown up to the screen (most
// are square, so that showed a blurred close-up). `moving` lets the light
// drift slowly.
Item {
    id: root

    property bool moving: false
    readonly property real reach: Math.max(width, height)

    Rectangle { anchors.fill: parent; color: Theme.surface }

    component Glow: Shape {
        id: glow
        property color tint
        property real cx: 0.5
        property real cy: 0.5
        property real size: 0.6
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: -1
            startX: 0; startY: 0
            fillGradient: RadialGradient {
                centerX: glow.width * glow.cx
                centerY: glow.height * glow.cy
                centerRadius: root.reach * glow.size
                focalX: centerX
                focalY: centerY
                GradientStop { position: 0; color: Theme.alpha(glow.tint, 0.55) }
                GradientStop { position: 0.45; color: Theme.alpha(glow.tint, 0.18) }
                GradientStop { position: 1; color: Theme.alpha(glow.tint, 0) }
            }
            PathLine { x: glow.width; y: 0 }
            PathLine { x: glow.width; y: glow.height }
            PathLine { x: 0; y: glow.height }
            PathLine { x: 0; y: 0 }
        }
    }

    // 0..1 and back, slowly: where the light is.
    property real phase: 0
    SequentialAnimation on phase {
        running: root.moving && root.visible && !Config.reduceMotion
        loops: Animation.Infinite
        NumberAnimation { to: 1; duration: 9000; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0; duration: 9000; easing.type: Easing.InOutSine }
    }

    Glow { tint: Theme.primaryContainer; cx: 0.22 + 0.08 * root.phase; cy: 0.28 + 0.06 * root.phase; size: 0.55 }
    Glow { tint: Theme.tertiaryContainer; cx: 0.8 - 0.07 * root.phase; cy: 0.78 - 0.05 * root.phase; size: 0.6 }
    Glow { tint: Theme.secondaryContainer; cx: 0.62 + 0.05 * root.phase; cy: 0.18 + 0.08 * root.phase; size: 0.35 }
}
