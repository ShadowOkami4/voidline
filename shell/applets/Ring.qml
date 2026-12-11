import QtQuick
import QtQuick.Shapes
import qs.core
import qs.widgets

// A round gauge: a faint track and an arc for `level` (0..1), an icon inside.
// Turns red above 85 %. The arc follows new readings softly.
Item {
    id: root

    property real level: 0
    property color tone: Theme.primary
    property string icon: ""
    property int size: 40
    property real thickness: Math.max(2.5, size / 10)

    readonly property color ink: shown > 0.85 ? Theme.error : tone
    property real shown: Math.max(0, Math.min(1, level))
    Behavior on shown { NumberAnimation { duration: Motion.spatialSlow; easing.type: Easing.OutCubic } }

    implicitWidth: size
    implicitHeight: size

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: "transparent"
            strokeColor: Theme.alpha(Theme.ink, 0.12)
            strokeWidth: root.thickness
            PathAngleArc {
                centerX: root.size / 2; centerY: root.size / 2
                radiusX: (root.size - root.thickness) / 2 - 0.5; radiusY: radiusX
                startAngle: 0; sweepAngle: 360
            }
        }
        ShapePath {
            fillColor: "transparent"
            strokeColor: root.ink
            strokeWidth: root.thickness
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: root.size / 2; centerY: root.size / 2
                radiusX: (root.size - root.thickness) / 2 - 0.5; radiusY: radiusX
                startAngle: -90
                sweepAngle: Math.max(1, 360 * root.shown)
            }
        }
    }
    MIcon {
        visible: root.icon.length > 0
        anchors.centerIn: parent
        icon: root.icon
        size: Math.round(root.size * 0.45)
        color: root.ink
    }
}
