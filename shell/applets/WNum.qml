import QtQuick
import qs.m3 as M3

// Expressive numerals for widgets: rounded and black (Nunito when it is
// installed, else Inter Display), set tight.
Text {
    property int px: 64
    readonly property bool round: Qt.fontFamilies().indexOf("Nunito") >= 0
    font.family: round ? "Nunito" : "Inter Display"
    font.weight: Font.Black
    font.pixelSize: px
    font.letterSpacing: -px * (round ? 0.02 : 0.045)
    font.features: { "tnum": 1 }
    color: M3.Md.surfaceInk
}
