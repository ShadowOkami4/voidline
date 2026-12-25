import QtQuick
import qs.widgets

// Standard navigation drawer: on the window's surface container, grouped
// destinations with section headers and dividers; the current destination
// gets the secondary-container pill, a filled symbol and emphasized label.
Item {
    id: nav
    Flickable {
        id: flick
        anchors.fill: parent
        contentHeight: col.height + 16
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        SettingsWheel { view: flick }
        Column {
            id: col
            x: 12
            width: flick.width - 24
            Item {   // headline
                width: parent.width; height: 72
                LogoMark { id: logo; x: 16; size: 32; anchors.verticalCenter: parent.verticalCenter }
                Column {
                    anchors { left: logo.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                    Txt { role: "titleMedium"; text: "Einstellungen" }
                    Row {
                        spacing: 3
                        Txt { role: "labelMedium"; text: "Voidline " + Proto.version; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                        Icon { name: "auto_awesome"; size: 13; filled: true; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
                        Txt { role: "labelMedium"; text: Proto.codename + " · Prototyp"; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
            Repeater {
                model: Proto.groups
                Column {
                    required property var modelData
                    required property int index
                    width: col.width
                    Rectangle {   // divider between sections
                        visible: index > 1
                        x: 16; width: parent.width - 32; height: 1
                        color: Md.outlineVariant
                    }
                    Item {
                        visible: modelData.title !== ""
                        width: parent.width; height: 48
                        Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: modelData.title; color: Md.surfaceVariantInk }
                    }
                    Repeater {
                        model: modelData.items
                        Interactive {
                            id: dest
                            required property var modelData
                            readonly property bool current: Proto.parentOf(Proto.page) === modelData.id
                            width: col.width; height: 56
                            color: current ? Md.secondaryContainer : "transparent"
                            ink: current ? Md.secondaryContainerInk : Md.surfaceVariantInk
                            Behavior on color { ColorAnimation { duration: Md.short3 } }
                            onClicked: Proto.page = modelData.id
                            Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
                            Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                            Icon { id: ic; x: 16; anchors.verticalCenter: parent.verticalCenter; name: dest.modelData.icon; filled: dest.current; color: dest.current ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                            Txt {
                                anchors { left: ic.right; leftMargin: 12; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                role: "labelLarge"; emphasized: dest.current
                                text: dest.modelData.label
                                color: dest.current ? Md.secondaryContainerInk : Md.surfaceVariantInk
                            }
                        }
                    }
                    Item { width: 1; height: 8 }
                }
            }
        }
    }
}
