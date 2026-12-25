import QtQuick
import QtQuick.Shapes

// A cookie: a circle with soft lobes, like the shell's shapes (lobes 0 is a
// plain circle). The login screen cannot use the shell's files, so it has
// its own copy.
Shape {
    id: cookie
    property int lobes: 9
    property real depth: lobes === 0 ? 0 : (lobes <= 5 ? 0.09 : 0.065)
    property color fill: "#8E6BFF"
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        fillColor: cookie.fill
        strokeColor: "transparent"
        PathPolyline {
            path: {
                const pts = [], n = 96, r = Math.min(cookie.width, cookie.height) / 2
                for (let i = 0; i <= n; i++) {
                    const a = 2 * Math.PI * i / n
                    const k = r * (1 - cookie.depth + cookie.depth * Math.cos(cookie.lobes * a))
                    pts.push(Qt.point(cookie.width / 2 + k * Math.cos(a), cookie.height / 2 + k * Math.sin(a)))
                }
                return pts
            }
        }
    }
}
