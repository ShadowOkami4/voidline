import Quickshell
import Quickshell.Widgets
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// One notification, as the prototype draws it (HintsMock): a header with the
// app in a small tinted shape, its name and when; below it the sender's
// picture (a contact, a cover) and the title and text. Messengers get a
// reply field right in the card; the other actions are buttons under it,
// the first one tonal. Clicking the card does what the app does on a click.
Rectangle {
    id: root

    required property var notification
    property color base: M3.Md.surfaceContainer
    signal dismissed()

    // Messengers let you answer right here.
    readonly property bool canReply: !!notification && notification.hasInlineReply === true
    // Typing: the popup stays while the field has the focus.
    readonly property bool replying: answer.activeFocus || answer.text.length > 0
    onReplyingChanged: Notifs.hold(notification ? notification.id : -1, replying)
    Component.onDestruction: if (replying && notification) Notifs.hold(notification.id, false)
    function send() {
        const t = answer.text.trim()
        if (t.length === 0) return
        notification.sendInlineReply(t)
        answer.text = ""
        root.dismissed()
    }

    // ---- what the notification brings -------------------------------------------------------
    // Voidline's own notifications name one of the shell's symbols
    // ("voidline-alarm"), so they never depend on the icon theme.
    readonly property string iconName: notification ? Notifs.iconOf(notification) : ""
    readonly property string own: iconName.startsWith("voidline-") ? iconName.slice(9) : ""
    // A real picture (a contact's photo, a cover). An "image://icon/..."
    // address is only the icon name again.
    readonly property string picture: {
        const img = String((notification && notification.image) || "")
        return img.length > 0 && !img.startsWith("image://icon/") ? img : ""
    }
    // The app's own icon: the one the notification names, else its desktop entry's.
    readonly property string appIconSource: {
        if (own.length > 0) return ""
        const n = iconName
        const named = n.length === 0 ? "" : (n.startsWith("/") ? "file://" + n : (n.startsWith("file://") ? n : Quickshell.iconPath(n, true)))
        if (named.length > 0) return named
        const e = notification ? Notifs.entryOf(notification) : null
        return e && e.icon ? Quickshell.iconPath(e.icon, true) : ""
    }
    readonly property string app: notification ? Notifs.appTitle(notification) : ""
    // Each app keeps its own tint of the palette.
    readonly property int tint: {
        let h = 0
        for (let i = 0; i < app.length; ++i) h = (h * 31 + app.charCodeAt(i)) % 997
        return h % 6
    }
    // The click on the card itself; not shown as a button.
    readonly property var defaultAction: notification ? (notification.actions.find(a => a.identifier === "default") ?? null) : null
    readonly property var buttons: notification ? notification.actions.filter(a => a.identifier !== "default" && String(a.text).length > 0) : []

    implicitHeight: col.implicitHeight + 40
    radius: 32
    color: base

    // Click anywhere on the card.
    MouseArea {
        id: area
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.defaultAction ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: if (root.defaultAction && !root.replying) { root.defaultAction.invoke(); root.dismissed() }
    }
    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: M3.Md.surfaceInk
        opacity: area.containsMouse && root.defaultAction ? 0.06 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    Column {
        id: col
        x: 20; y: 20
        width: parent.width - 40
        spacing: 14

        // ---- header: the app, when, close ----
        Item {
            width: parent.width; height: 30
            Row {
                spacing: 10
                width: parent.width - 40
                Blob {
                    size: 30; lobes: 6; fill: M3.Md.accent(root.tint)
                    IconImage {
                        id: appIcon
                        anchors.centerIn: parent
                        width: 18; height: 18
                        source: root.appIconSource
                        visible: source.toString().length > 0 && status !== Image.Error && status !== Image.Null
                    }
                    M3.Icon {
                        anchors.centerIn: parent
                        visible: !appIcon.visible
                        name: root.own.length > 0 ? root.own : "notifications"
                        size: 16; filled: true
                        color: M3.Md.accentInk(root.tint)
                    }
                }
                M3.Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - 40 - whenTxt.implicitWidth)
                    elide: Text.ElideRight
                    role: "labelLarge"
                    text: root.app
                }
                M3.Txt {
                    id: whenTxt
                    anchors.verticalCenter: parent.verticalCenter
                    visible: text.length > 0
                    role: "labelLarge"
                    color: M3.Md.surfaceVariantInk
                    text: root.notification && Notifs.age(root.notification) ? "·  " + Notifs.age(root.notification) : ""
                }
            }
            M3.IconButton {
                anchors.right: parent.right; anchors.rightMargin: -8
                anchors.verticalCenter: parent.verticalCenter
                icon: "close"
                tip: Lang.t("Close")
                onClicked: root.dismissed()
            }
        }

        // ---- picture and text ----
        Row {
            width: parent.width
            spacing: 14
            Item {
                id: pic
                visible: root.picture.length > 0 || root.own.length > 0
                width: 52; height: 52
                ClippingRectangle {
                    anchors.fill: parent
                    radius: 26
                    color: M3.Md.tertiaryContainer
                    visible: root.picture.length > 0 && photo.status !== Image.Error
                    Image {
                        id: photo
                        anchors.fill: parent
                        source: root.picture
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(104, 104)
                        asynchronous: true
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: 16
                    color: M3.Md.secondaryContainer
                    visible: root.picture.length === 0 || photo.status === Image.Error
                    M3.Icon {
                        anchors.centerIn: parent
                        name: root.own.length > 0 ? root.own : "notifications"
                        size: 26; filled: true
                        color: M3.Md.secondaryContainerInk
                    }
                }
            }
            Column {
                id: textCol
                width: parent.width - (pic.visible ? 66 : 0)
                spacing: 2
                M3.Txt {
                    width: parent.width
                    elide: Text.ElideRight
                    role: "titleMedium"
                    text: root.notification ? (root.notification.summary || root.app) : ""
                }
                M3.Txt {
                    width: parent.width
                    visible: text.length > 0
                    role: "bodyMedium"
                    color: M3.Md.surfaceVariantInk
                    text: root.notification ? root.notification.body : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                }
            }
        }

        // ---- answer right here ----
        Rectangle {
            visible: root.canReply
            width: parent.width; height: 52; radius: 26
            color: M3.Md.surfaceContainerHighest
            border.width: answer.activeFocus ? 2 : 0
            border.color: M3.Md.primary
            TextInput {
                id: answer
                x: 20
                width: parent.width - 20 - 56
                height: parent.height
                verticalAlignment: TextInput.AlignVCenter
                color: M3.Md.surfaceInk
                selectionColor: M3.Md.primaryContainer
                font.family: M3.Md.font
                font.pixelSize: 16
                clip: true
                Keys.onReturnPressed: root.send()
                Keys.onEnterPressed: root.send()
                Keys.onEscapePressed: { text = ""; focus = false }
                M3.Txt {
                    visible: answer.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodyLarge"
                    color: M3.Md.surfaceVariantInk
                    text: root.notification && root.notification.inlineReplyPlaceholder ? root.notification.inlineReplyPlaceholder : Lang.t("Reply …")
                }
            }
            M3.Interactive {
                anchors.right: parent.right; anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 40; height: 40
                restRadius: 20; pressedRadius: 12
                color: M3.Md.primary; ink: M3.Md.primaryInk
                enabled: answer.text.trim().length > 0
                opacity: enabled ? 1 : 0.5
                Accessible.name: Lang.t("Send")
                onClicked: root.send()
                M3.Icon { anchors.centerIn: parent; name: "send"; size: 20; filled: true; color: M3.Md.primaryInk }
            }
        }

        // ---- what the app offers (Mark as read, Open, ...) ----
        Flow {
            width: parent.width
            visible: root.buttons.length > 0
            spacing: 8
            Repeater {
                model: root.buttons
                M3.Button {
                    required property var modelData
                    required property int index
                    variant: index === 0 ? "tonal" : "text"
                    text: modelData.text
                    onClicked: { modelData.invoke(); root.dismissed() }
                }
            }
        }
    }
}
