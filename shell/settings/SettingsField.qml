import QtQuick
import qs.m3 as M3

// A text field: a pill that turns into a rounded box while typing.
Rectangle {
    id: fld
    property string hint: ""
    property bool secret: false
    property string icon: ""
    property alias text: input.text
    signal accepted()
    signal dismissed()
    signal opened()
    function forceFocus() { input.forceActiveFocus() }
    onVisibleChanged: if (visible) opened()
    implicitHeight: 48
    implicitWidth: 160
    radius: input.activeFocus ? M3.Md.cornerM : height / 2
    color: M3.Md.surfaceContainerHigh
    border.width: input.activeFocus ? 2 : 0
    border.color: M3.Md.primary
    Behavior on radius { NumberAnimation { duration: M3.Md.short4 } }
    M3.Icon { id: lead; visible: fld.icon !== ""; x: 16; anchors.verticalCenter: parent.verticalCenter; name: fld.icon; size: 20; color: M3.Md.surfaceVariantInk }
    TextInput {
        id: input
        anchors { left: lead.visible ? lead.right : parent.left; leftMargin: lead.visible ? 12 : 18; right: parent.right; rightMargin: 18; verticalCenter: parent.verticalCenter }
        echoMode: fld.secret ? TextInput.Password : TextInput.Normal
        color: M3.Md.surfaceInk
        selectionColor: M3.Md.primaryContainer
        font.family: M3.Md.font
        font.features: ({ "liga": 0, "clig": 0 })
        font.pixelSize: 15
        clip: true
        onAccepted: fld.accepted()
        Keys.onEscapePressed: fld.dismissed()
        M3.Txt { visible: input.text.length === 0; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: fld.hint; color: M3.Md.surfaceVariantInk }
    }
}
