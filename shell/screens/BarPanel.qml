import QtQuick

// A panel of the Voidline style: it hangs from the bar like the launcher and
// quick settings – the bar's colour, square where it meets the bar, concave
// corners into it. At the screen's edge (side "left" or "right") it also
// grows out of the frame, with a concave corner below. Under the other
// styles the same panels float (rounded all round, with a thin outline).
Rectangle {
    id: bp
    property string side: "center"      // left | center | right
    property real barH: 52
    property real frame: 8
    readonly property int r: 40
    y: barH
    color: Md.surfaceContainer
    radius: r
    topLeftRadius: 0; topRightRadius: 0
    bottomLeftRadius: side === "left" ? 0 : r
    bottomRightRadius: side === "right" ? 0 : r

    component Corner: Canvas {
        property string kind: "tl"          // tl / tr: into the bar; bl / br: into the frame
        property color c: bp.color
        width: 28; height: 28
        onCChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"), s = width
            g.reset(); g.fillStyle = c; g.beginPath()
            if (kind === "tl") { g.moveTo(0, 0); g.lineTo(s, 0); g.lineTo(s, s); g.arc(0, s, s, 0, -Math.PI / 2, true) }
            else if (kind === "tr") { g.moveTo(s, 0); g.lineTo(0, 0); g.lineTo(0, s); g.arc(s, s, s, Math.PI, -Math.PI / 2, false) }
            else if (kind === "bl") { g.moveTo(0, s); g.lineTo(0, 0); g.lineTo(s, 0); g.arc(s, s, s, -Math.PI / 2, Math.PI, true) }
            else { g.moveTo(s, s); g.lineTo(s, 0); g.lineTo(0, 0); g.arc(0, s, s, -Math.PI / 2, 0, false) }
            g.closePath(); g.fill()
        }
    }
    Corner { visible: bp.side !== "left"; kind: "tl"; x: -width; y: 0 }
    Corner { visible: bp.side !== "right"; kind: "tr"; x: bp.width; y: 0 }
    Corner { visible: bp.side === "left"; kind: "bl"; x: 0; y: bp.height }
    Corner { visible: bp.side === "right"; kind: "br"; x: bp.width - width; y: bp.height }
}
