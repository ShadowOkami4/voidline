import QtQuick
import qs.core
import qs.m3 as M3

// What the keys and the controller buttons do, in one row: each hint is
// its keys as keycaps, then what they do. hints: [{ keys: ["Enter", "A"],
// label }]. The full screens (games, wallpapers) put it at their foot.
Row {
    id: h
    property var hints: []
    spacing: 28
    Repeater {
        model: h.hints
        Row {
            id: hint
            required property var modelData
            spacing: 6
            Repeater {
                model: hint.modelData.keys
                Rectangle {
                    required property var modelData
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.max(32, cap.implicitWidth + 16); height: 32; radius: M3.Md.cornerS
                    color: M3.Md.surfaceContainerHighest
                    border.width: 1; border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.7)
                    M3.Txt { id: cap; anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData }
                }
            }
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; leftPadding: 4; role: "titleSmall"; color: M3.Md.surfaceVariantInk; text: hint.modelData.label }
        }
    }
}
