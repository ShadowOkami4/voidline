import QtQuick

// Filter chip: 32 dp, small corners; selected fills with secondary
// container and leads with a check mark.
Interactive {
    id: c
    property string text: ""
    property string icon: ""
    property bool selected: false
    implicitHeight: 32
    implicitWidth: row.implicitWidth + 24
    restRadius: Md.cornerS
    pressedRadius: Md.cornerS
    color: selected ? Md.secondaryContainer : "transparent"
    border.width: selected ? 0 : 1
    border.color: Md.outlineVariant
    ink: selected ? Md.secondaryContainerInk : Md.surfaceVariantInk
    Row {
        id: row
        anchors.centerIn: parent
        spacing: 8
        Icon { visible: c.selected || c.icon !== ""; name: c.selected ? "check" : c.icon; size: 18; color: c.selected ? Md.secondaryContainerInk : Md.primary; anchors.verticalCenter: parent.verticalCenter }
        Txt { text: c.text; role: "labelLarge"; color: c.selected ? Md.secondaryContainerInk : Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
    }
}
