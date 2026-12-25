import QtQuick

// Icon button: standard, filled, tonal or outlined; 40 dp, 48 dp target.
// `toggle` keeps a selected state (filled symbol, filled container).
Interactive {
    id: b
    property string icon: ""
    property string variant: "standard"
    property bool selected: false
    implicitWidth: 40
    implicitHeight: 40
    pressedRadius: Md.cornerM
    color: variant === "filled" ? Md.primary
         : variant === "tonal" ? Md.secondaryContainer
         : selected ? Md.secondaryContainer : "transparent"
    border.width: variant === "outlined" && !selected ? 1 : 0
    border.color: Md.outlineVariant
    property color content: variant === "filled" ? Md.primaryInk : variant === "tonal" || selected ? Md.secondaryContainerInk : Md.surfaceVariantInk
    ink: content
    Icon { anchors.centerIn: parent; name: b.icon; filled: b.selected; color: b.content }
}
