import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// The plain text button of the settings pages: tonal, `filled` for the main
// action of a group, `danger` for what removes something.
Pressable {
    id: btn
    property string text: ""
    property bool filled: false
    property bool danger: false
    width: Math.max(92, btnLabel.implicitWidth + 36)
    height: 40
    opacity: enabledInput ? 1 : 0.5
    color: danger ? M3.Md.errorContainer : (filled ? M3.Md.primary : M3.Md.surfaceContainerHigh)
    tint: danger ? M3.Md.errorContainerInk : (filled ? M3.Md.primaryInk : M3.Md.surfaceInk)
    Label {
        id: btnLabel
        anchors.centerIn: parent
        text: btn.text
        font.pixelSize: Theme.textLabel + 1
        font.weight: Font.DemiBold
        color: btn.danger ? M3.Md.errorContainerInk : (btn.filled ? M3.Md.primaryInk : M3.Md.surfaceInk)
    }
}
