import QtQuick
import QtQuick.Window
import qs.core

Text {
    color: Theme.ink
    font.family: Theme.font
    font.features: ({ "liga": 0, "clig": 0 })
    font.pixelSize: Theme.textBody
    elide: Text.ElideRight
    // Native glyphs are the sharpest, but where a screen shows the shell at
    // less than one device pixel per pixel (scale 1 with a UI size below
    // 90 %) Qt drops thin letters like i, l, r and t from them. There the
    // scalable glyphs are used instead.
    renderType: Screen.devicePixelRatio < 0.9 ? Text.QtRendering : Text.NativeRendering
}
