import QtQuick

// Material Symbols Rounded; filled for selected states.
Text {
    property string name: ""
    property int size: 24
    property bool filled: false
    text: name
    color: Md.surfaceInk
    font.family: Md.iconFont
    font.pixelSize: size
    font.variableAxes: ({ FILL: filled ? 1 : 0, wght: 400, GRAD: 0, opsz: Math.max(20, Math.min(48, size)) })
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    width: size
    height: size
    // Qt's default distance-field text draws the filled glyphs' overlapping
    // contours with holes (a moon full of specks); native rasterising and
    // curve rendering fill them correctly. Curves where the icon is scaled.
    renderType: scale !== 1 ? Text.CurveRendering : Text.NativeRendering
}
