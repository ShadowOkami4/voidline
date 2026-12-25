import QtQuick
import qs.m3 as M3
import qs.widgets

// A full dialog over the settings window (Material 3 "full-screen dialog"
// on a desktop: a large card): a shaped symbol, title and a line under it,
// content that scrolls, the buttons at the bottom. Escape or a click on
// the scrim closes it (closing() then; the owner sets open to false).
Item {
    id: sh
    property bool open: false
    property string icon: ""
    property int accent: 0
    property int lobes: 8
    property string title: ""
    property string subtitle: ""
    property real most: 580
    default property alias content: body.data
    property alias actions: buttons.data
    property alias leading: lead.data
    signal closing()
    // Takes no room where it is declared (layouts skip hidden items).
    visible: false
    onOpenChanged: if (open) { flick.contentY = 0; card.forceActiveFocus() }

    // The sheet stays where it is declared; what it shows is moved over the
    // whole window.
    Item {
    id: layer
    parent: sh.Window.window ? sh.Window.window.contentItem : sh
    anchors.fill: parent
    z: 500
    visible: opacity > 0
    opacity: sh.open ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: sh.open ? M3.Md.medium2 : M3.Md.short4 } }

    Rectangle { anchors.fill: parent; color: M3.Md.scrim; opacity: 0.32 }
    MouseArea { anchors.fill: parent; hoverEnabled: true; onClicked: sh.closing() }
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: Math.min(layer.width - 48, sh.most)
        height: Math.min(layer.height - 64, head.height + body.height + foot.height + 48)
        radius: M3.Md.cornerXL
        color: M3.Md.surfaceContainerHigh
        scale: sh.open ? 1 : 0.92
        Behavior on scale { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasizedDecelerate } }
        Keys.onEscapePressed: sh.closing()
        MouseArea { anchors.fill: parent }
        Row {
            id: head
            x: 24; y: 24
            width: parent.width - 48
            spacing: 16
            Blob {
                visible: sh.icon !== ""
                size: 52; lobes: sh.lobes
                fill: M3.Md.accent(sh.accent)
                M3.Icon { anchors.centerIn: parent; name: sh.icon; filled: true; color: M3.Md.accentInk(sh.accent) }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - (sh.icon !== "" ? 68 : 0)
                M3.Txt { width: parent.width; role: "headlineSmall"; text: sh.title; elide: Text.ElideRight }
                M3.Txt { visible: text !== ""; width: parent.width; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; text: sh.subtitle; wrapMode: Text.WordWrap }
            }
        }
        Flickable {
            id: flick
            anchors { top: head.bottom; topMargin: 16; bottom: foot.top; left: parent.left; right: parent.right }
            clip: true
            contentHeight: body.height + 8
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: body
                x: 24
                width: flick.width - 48
                spacing: 16
            }
        }
        Item {
            id: foot
            anchors { bottom: parent.bottom; left: parent.left; right: parent.right }
            height: 72
            Rectangle { width: parent.width; height: 1; color: M3.Md.outlineVariant; visible: flick.contentHeight > flick.height }
            Row { id: lead; x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 8 }
            Row { id: buttons; anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } spacing: 8 }
        }
    }
    }
}
