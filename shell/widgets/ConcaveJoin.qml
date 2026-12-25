import QtQuick
import QtQuick.Shapes
import qs.core

// The Voidline signature: an inverted corner that lets two surfaces flow into
// each other. `corner` names the solid corner of the square: "tl" "tr" "bl" "br".
// A Shape, not a Canvas: a Canvas sometimes stayed blank after its panel was
// hidden and shown again, so the corner came and went.
Item {
    id: root

    property string corner: "tl"
    property color fill: Theme.surfaceContainerLow

    implicitWidth: Style.frameRadius
    implicitHeight: Style.frameRadius

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        // Drawn as "tl", mirrored for the others.
        transform: Scale {
            origin.x: root.width / 2
            origin.y: root.height / 2
            xScale: root.corner[1] === "r" ? -1 : 1
            yScale: root.corner[0] === "b" ? -1 : 1
        }
        ShapePath {
            fillColor: root.fill
            strokeWidth: -1
            startX: 0; startY: 0
            PathLine { x: root.width; y: 0 }
            PathArc { x: 0; y: root.height; radiusX: root.width; radiusY: root.height; direction: PathArc.Counterclockwise }
            PathLine { x: 0; y: 0 }
        }
    }
}
