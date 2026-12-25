import QtQuick

// Segmented button (single select): outlined, 40 dp, fully round ends; the
// selected segment fills with secondary container and shows a check mark.
// Left/Right move between segments.
Row {
    id: g
    property var options: []       // [{ id, label, icon? }]
    property var value
    property bool fill: false      // stretch to the given width
    signal picked(var id)
    height: 40
    Repeater {
        id: rep
        model: g.options
        Interactive {
            id: b
            required property var modelData
            required property int index
            readonly property bool on: g.value === modelData.id
            readonly property bool firstOne: index === 0
            readonly property bool lastOne: index === g.options.length - 1
            height: g.height
            width: g.fill ? g.width / g.options.length : content.implicitWidth + 32
            restRadius: 0
            topLeftRadius: firstOne ? 20 : 0; bottomLeftRadius: firstOne ? 20 : 0
            topRightRadius: lastOne ? 20 : 0; bottomRightRadius: lastOne ? 20 : 0
            color: on ? Md.secondaryContainer : "transparent"
            ink: on ? Md.secondaryContainerInk : Md.surfaceInk
            Behavior on color { ColorAnimation { duration: Md.short3 } }
            onClicked: g.picked(modelData.id)
            Keys.onLeftPressed: if (index > 0) rep.itemAt(index - 1).forceActiveFocus()
            Keys.onRightPressed: if (index < g.options.length - 1) rep.itemAt(index + 1).forceActiveFocus()
            // Outline: drawn per segment, the shared edge once.
            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: b.lastOne ? 0 : -1
                radius: 0
                topLeftRadius: b.topLeftRadius; bottomLeftRadius: b.bottomLeftRadius
                topRightRadius: b.topRightRadius; bottomRightRadius: b.bottomRightRadius
                color: "transparent"
                border.width: 1
                border.color: Md.outline
            }
            Row {
                id: content
                anchors.centerIn: parent
                spacing: 8
                Icon {
                    visible: b.on || !!b.modelData.icon
                    name: b.on ? "check" : (b.modelData.icon ?? "")
                    size: 18
                    color: b.on ? Md.secondaryContainerInk : Md.surfaceInk
                    anchors.verticalCenter: parent.verticalCenter
                }
                Txt { text: b.modelData.label; role: "labelLarge"; color: b.on ? Md.secondaryContainerInk : Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
}
