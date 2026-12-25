import QtQuick

// A titled group of list items with 2 dp gaps (Expressive segmented list).
// Items get their outer and inner corners from their place in the group.
Column {
    id: g
    property string title: ""
    property string action: ""
    signal actionClicked()
    default property alias items: list.data
    spacing: 8
    Item {
        visible: g.title !== ""
        width: g.width; height: 32
        Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: g.title; color: Md.primary }
        Button { visible: g.action !== ""; anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; variant: "text"; text: g.action; onClicked: g.actionClicked() }
    }
    Column {
        id: list
        width: g.width
        spacing: 2
        Component.onCompleted: mark()
        onChildrenChanged: Qt.callLater(mark)
        function mark() {
            const shown = Array.from(children).filter(c => c.visible && c.first !== undefined)
            shown.forEach((c, i) => { c.first = i === 0; c.last = i === shown.length - 1 })
        }
    }
}
