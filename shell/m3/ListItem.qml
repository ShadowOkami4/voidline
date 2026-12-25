import QtQuick
import qs.widgets

// Expressive list item: the whole row is the target. Leading symbol in a
// shaped, coloured container; headline (Body Large) and supporting text
// (Body Medium); trailing switch, value, chevron or any item (`trailing`).
// In a ListGroup the outer corners are large and the inner ones small.
Interactive {
    id: li
    property string icon: ""
    property int accent: 0
    property int lobes: 0
    property string headline: ""
    property string supporting: ""
    property string value: ""
    property bool toggle: false
    property bool checked: false
    property bool chevron: false
    property bool copyable: false
    property Component trailing: null
    property real textInset: 0          // room for a leading item of your own
    property bool first: true
    property bool last: true
    width: parent ? parent.width : 400
    implicitHeight: Math.max(supporting ? 72 : 56, texts.implicitHeight + 24)
    restRadius: 0
    pressedRadius: 0
    radius: 0
    topLeftRadius: first ? Md.cornerL : Md.cornerXS
    topRightRadius: first ? Md.cornerL : Md.cornerXS
    bottomLeftRadius: last ? Md.cornerL : Md.cornerXS
    bottomRightRadius: last ? Md.cornerL : Md.cornerXS
    color: Md.surfaceContainer

    Blob {
        id: lead
        x: 16; anchors.verticalCenter: parent.verticalCenter
        size: 40; lobes: li.lobes
        fill: Md.accent(li.accent)
        visible: li.icon !== ""
        Icon { anchors.centerIn: parent; name: li.icon; size: 22; filled: true; color: Md.accentInk(li.accent) }
    }
    Column {
        id: texts
        anchors { left: lead.visible ? lead.right : parent.left; leftMargin: 16 + li.textInset; right: tail.left; rightMargin: 16; verticalCenter: parent.verticalCenter }
        Txt { width: parent.width; role: "bodyLarge"; text: li.headline }
        Txt { width: parent.width; role: "bodyMedium"; text: li.supporting; color: Md.surfaceVariantInk; visible: text !== ""; wrapMode: Text.WordWrap; maximumLineCount: 3 }
    }
    Row {
        id: tail
        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
        spacing: 8
        Txt { visible: li.value !== ""; text: li.value; role: "labelLarge"; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
        Loader { active: li.trailing !== null; sourceComponent: li.trailing; anchors.verticalCenter: parent.verticalCenter }
        Switch { visible: li.toggle; checked: li.checked; interactive: false; anchors.verticalCenter: parent.verticalCenter }
        Icon { visible: li.chevron; name: "chevron_right"; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
    }
}
