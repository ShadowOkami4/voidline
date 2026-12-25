import QtQuick

// The large coloured card at the top of a page: a symbol and label, one big
// statement, a supporting line, and room on the right (or below, when
// narrow) for the page's own live element.
Card {
    id: h
    property string icon: ""
    property string label: ""
    property string big: ""
    property string text: ""
    property real sideWidth: 0.5           // share of the width for the slot
    property real slotHeight: 160
    readonly property bool split: width >= 720
    default property alias content: slot.data
    variant: "primary"
    radius: Md.cornerXXL
    implicitHeight: split ? Math.max(220, col.implicitHeight + 56, slotHeight + 48) : col.implicitHeight + 56 + (slot.children.length ? slotHeight + 16 : 0)
    Column {
        id: col
        x: 28; y: 28
        width: h.split && slot.children.length ? h.width * (1 - h.sideWidth) - 44 : h.width - 56
        spacing: 6
        Row {
            spacing: 8
            visible: h.label !== ""
            Icon { name: h.icon; filled: true; color: h.ink; anchors.verticalCenter: parent.verticalCenter }
            Txt { role: "titleMedium"; text: h.label; color: h.ink; anchors.verticalCenter: parent.verticalCenter }
        }
        Txt { width: parent.width; role: "displaySmall"; emphasized: true; text: h.big; color: h.ink; wrapMode: Text.WordWrap; visible: text !== "" }
        Txt { width: parent.width; role: "bodyMedium"; text: h.text; color: h.ink; opacity: 0.85; wrapMode: Text.WordWrap; visible: text !== "" }
    }
    Item {
        id: slot
        x: h.split ? h.width * (1 - h.sideWidth) : 24
        y: h.split ? (h.height - h.slotHeight) / 2 : col.y + col.implicitHeight + 16
        width: h.split ? h.width * h.sideWidth - 24 : h.width - 48
        height: h.slotHeight
    }
}
