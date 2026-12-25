import QtQuick

// Expressive numerals: rounded and black (Nunito when installed, else Inter
// Display), set tight. For the big numbers of widgets.
Text {
    property int px: 64
    font.family: Proto.displayFont
    font.weight: Font.Black
    font.pixelSize: px
    font.letterSpacing: -px * (Proto.roundFont ? 0.02 : 0.045)
    color: Md.surfaceInk
}
