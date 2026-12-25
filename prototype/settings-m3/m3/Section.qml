import QtQuick

// A section headline (Title Small, primary) with optional trailing content.
Item {
    id: s
    property string title: ""
    default property alias trailing: tail.data
    width: parent ? parent.width : 400
    height: 40
    Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: s.title; color: Md.primary }
    Row { id: tail; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 8 }
}
