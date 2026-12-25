import QtQuick

// Text in a Material type role (Md.type), optionally emphasized (heavier,
// the Expressive emphasized type styles).
Text {
    property string role: "bodyMedium"
    property bool emphasized: false
    readonly property var spec: Md.type[role]
    color: Md.surfaceInk
    font.family: Md.font
    font.pixelSize: spec.size
    font.weight: emphasized ? (spec.weight >= 500 ? 700 : 600) : spec.weight
    font.letterSpacing: spec.track
    lineHeightMode: Text.FixedHeight
    lineHeight: spec.line
    verticalAlignment: Text.AlignVCenter
    elide: Text.ElideRight
}
