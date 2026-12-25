import QtQuick
import qs.widgets

// Navigation rail (80 dp) for narrower windows: symbol in a 56 x 32
// indicator pill, Label Medium below, sections separated by short dividers.
Item {
    id: rail
    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.height + 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        SettingsWheel { view: flick }
        Column {
            id: col
            width: flick.width
            spacing: 4
            Item { width: parent.width; height: 64; LogoMark { anchors.centerIn: parent; size: 32 } }
            Repeater {
                model: Proto.groups
                Column {
                    required property var modelData
                    required property int index
                    width: col.width
                    spacing: 4
                    Rectangle { visible: index > 0; anchors.horizontalCenter: parent.horizontalCenter; width: 32; height: 1; color: Md.outlineVariant }
                    Repeater {
                        model: modelData.items
                        Item {
                            id: dest
                            required property var modelData
                            readonly property bool current: Proto.parentOf(Proto.page) === modelData.id
                            width: col.width; height: 64
                            Interactive {
                                id: pill
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 4; width: 56; height: 32
                                color: dest.current ? Md.secondaryContainer : "transparent"
                                ink: dest.current ? Md.secondaryContainerInk : Md.surfaceVariantInk
                                tip: dest.modelData.label
                                onClicked: Proto.page = dest.modelData.id
                                Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
                                Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                                Icon { anchors.centerIn: parent; name: dest.modelData.icon; filled: dest.current; color: dest.current ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                            }
                            Txt {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: 40; width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                                role: "labelMedium"; emphasized: dest.current
                                text: dest.modelData.label.split(" ")[0]
                                color: dest.current ? Md.surfaceInk : Md.surfaceVariantInk
                            }
                        }
                    }
                }
            }
        }
    }
}
