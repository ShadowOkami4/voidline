import QtQuick
import qs.core

// Search bar: 56 dp, fully round, surface container high, leading search
// symbol, Body Large input, a clear button while there is text.
Rectangle {
    id: bar
    property alias text: input.text
    property string placeholder: Lang.t("Search")
    readonly property alias input: input
    signal accepted()
    signal down()
    implicitHeight: 56
    radius: 28
    color: Md.surfaceContainerHigh
    border.width: input.activeFocus ? 2 : 0
    border.color: Md.primary
    Icon { id: lead; x: 16; anchors.verticalCenter: parent.verticalCenter; name: "search"; color: Md.surfaceInk }
    TextInput {
        id: input
        anchors { left: lead.right; leftMargin: 16; right: clear.left; rightMargin: 8; verticalCenter: parent.verticalCenter }
        color: Md.surfaceInk
        font.family: Md.font; font.pixelSize: 16; font.letterSpacing: 0.5
        selectionColor: Md.primaryContainer
        selectedTextColor: Md.primaryContainerInk
        clip: true
        activeFocusOnTab: true
        Keys.onReturnPressed: bar.accepted()
        Keys.onEnterPressed: bar.accepted()
        Keys.onDownPressed: bar.down()
        Keys.onEscapePressed: text = ""
        Txt { visible: !input.text; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: bar.placeholder; color: Md.surfaceVariantInk }
    }
    IconButton { id: clear; visible: input.text !== ""; anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; icon: "close"; tip: Lang.t("Clear search"); onClicked: { input.text = ""; input.forceActiveFocus() } }
    MouseArea { anchors.fill: parent; z: -1; cursorShape: Qt.IBeamCursor; onPressed: input.forceActiveFocus() }
}
