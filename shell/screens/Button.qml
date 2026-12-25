import QtQuick

// Common button: filled, tonal, outlined, text or elevated; 40 dp tall
// (small) or 56 dp (medium), fully round, squaring off while pressed.
Interactive {
    id: b
    property string text: ""
    property string icon: ""
    property string variant: "filled"
    property string size: "small"
    implicitHeight: size === "medium" ? 56 : 40
    implicitWidth: row.implicitWidth + (text ? (size === "medium" ? 48 : 32) : 20)
    pressedRadius: size === "medium" ? Md.cornerL : Md.cornerM
    color: variant === "filled" ? Md.primary : variant === "tonal" ? Md.secondaryContainer : variant === "elevated" ? Md.surfaceContainerLow : "transparent"
    border.width: variant === "outlined" ? 1 : 0
    border.color: Md.outlineVariant
    property color content: variant === "filled" ? Md.primaryInk : variant === "tonal" ? Md.secondaryContainerInk : Md.primary
    ink: content
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon { visible: b.icon !== ""; name: b.icon; size: b.size === "medium" ? 24 : 20; color: b.content; anchors.verticalCenter: parent.verticalCenter }
        Txt { visible: b.text !== ""; text: b.text; role: b.size === "medium" ? "titleMedium" : "labelLarge"; color: b.content; anchors.verticalCenter: parent.verticalCenter }
    }
}
