import QtQuick

// Basic dialog: scrim, surface container high, extra large corners,
// Headline Small title, Body Medium text, text buttons at the end.
Item {
    id: d
    property bool open: false
    property string icon: ""
    property string title: ""
    property string text: ""
    default property alias actions: buttons.data
    anchors.fill: parent
    visible: opacity > 0
    opacity: open ? 1 : 0
    z: 500
    Behavior on opacity { NumberAnimation { duration: d.open ? Md.medium2 : Md.short4 } }
    Rectangle { anchors.fill: parent; color: Md.scrim; opacity: 0.32 }
    MouseArea { anchors.fill: parent; hoverEnabled: true }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 420)
        height: col.height + 48
        radius: Md.cornerXL
        color: Md.surfaceContainerHigh
        scale: d.open ? 1 : 0.9
        Behavior on scale { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate } }
        Column {
            id: col
            x: 24; y: 24
            width: parent.width - 48
            spacing: 16
            Icon { visible: d.icon !== ""; anchors.horizontalCenter: parent.horizontalCenter; name: d.icon; color: Md.secondary }
            Txt { width: parent.width; role: "headlineSmall"; text: d.title; horizontalAlignment: d.icon ? Text.AlignHCenter : Text.AlignLeft; wrapMode: Text.WordWrap; lineHeightMode: Text.ProportionalHeight; lineHeight: 1 }
            Txt { width: parent.width; role: "bodyMedium"; text: d.text; color: Md.surfaceVariantInk; wrapMode: Text.WordWrap; lineHeightMode: Text.ProportionalHeight; lineHeight: 1.1 }
            Item { width: 1; height: 8 }
            Row { id: buttons; anchors.right: parent.right; spacing: 8 }
        }
    }
}
