import QtQuick
import QtQuick.Shapes

// A rounded frame drawn in one to three colours, as a gradient at `angle`
// degrees (0: left to right, turning clockwise, like Hyprland's borders).
Shape {
    id: root

    property var colors: ["#8e6bff"]
    property real angle: 0
    property real line: 2
    property real radius: 12

    preferredRendererType: Shape.CurveRenderer
    readonly property real a: angle * Math.PI / 180
    // The gradient line runs through the middle, long enough for the corners.
    readonly property real reach: (Math.abs(Math.cos(a)) * width + Math.abs(Math.sin(a)) * height) / 2

    ShapePath {
        strokeWidth: -1
        fillRule: ShapePath.OddEvenFill
        fillGradient: LinearGradient {
            x1: root.width / 2 - Math.cos(root.a) * root.reach
            y1: root.height / 2 - Math.sin(root.a) * root.reach
            x2: root.width / 2 + Math.cos(root.a) * root.reach
            y2: root.height / 2 + Math.sin(root.a) * root.reach
            GradientStop { position: 0; color: root.colors[0] ?? "#000" }
            GradientStop { position: root.colors.length > 2 ? 0.5 : 1; color: root.colors[1] ?? root.colors[0] ?? "#000" }
            GradientStop { position: 1; color: root.colors[2] ?? root.colors[1] ?? root.colors[0] ?? "#000" }
        }
        PathRectangle { x: 0; y: 0; width: root.width; height: root.height; radius: root.radius }
        PathRectangle {
            x: root.line; y: root.line
            width: Math.max(0, root.width - 2 * root.line); height: Math.max(0, root.height - 2 * root.line)
            radius: Math.max(0, root.radius - root.line)
        }
    }
}
