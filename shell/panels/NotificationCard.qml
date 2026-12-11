import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// One notification. A small header says which app and when; below it the
// sender's picture (a contact, a cover) in a circle, the title and the text.
// Clicking the card does what the app does on a click (opens the chat);
// the other actions are buttons under the text.
Rectangle {
    id: root

    required property var notification
    property color base: Theme.surfaceContainerHigh
    signal dismissed()

    // Messengers let you answer right here (Reply on the card).
    readonly property bool canReply: !!notification && notification.hasInlineReply === true
    property bool replying: false
    // While you type, the popup stays.
    onReplyingChanged: Notifs.hold(notification ? notification.id : -1, replying)
    Component.onDestruction: if (replying && notification) Notifs.hold(notification.id, false)
    function send() {
        const t = answer.text.trim()
        if (t.length === 0) return
        notification.sendInlineReply(t)
        replying = false
        root.dismissed()
    }

    // ---- what the notification brings -------------------------------------------------------
    // Voidline's own notifications name one of the shell's symbols
    // ("voidline-alarm"), so they never depend on the icon theme. The icon's
    // name arrives as appIcon or, wrapped, as the image.
    readonly property string iconName: notification ? Notifs.iconOf(notification) : ""
    readonly property string own: iconName.startsWith("voidline-") ? iconName.slice(9) : ""
    // A real picture (a contact's photo, a cover). An "image://icon/..."
    // address is only the icon name again.
    readonly property string picture: {
        const img = String((notification && notification.image) || "")
        return img.length > 0 && !img.startsWith("image://icon/") ? img : ""
    }
    // The app's own icon for the header: the one the notification names,
    // else the one of its desktop entry.
    readonly property string appIconSource: {
        if (own.length > 0) return ""
        const n = iconName
        const named = n.length === 0 ? "" : (n.startsWith("/") ? "file://" + n : (n.startsWith("file://") ? n : Quickshell.iconPath(n, true)))
        if (named.length > 0) return named
        const e = notification ? Notifs.entryOf(notification) : null
        return e && e.icon ? Quickshell.iconPath(e.icon, true) : ""
    }
    // The click on the card itself; not shown as a button.
    readonly property var defaultAction: notification ? (notification.actions.find(a => a.identifier === "default") ?? null) : null
    readonly property var buttons: notification ? notification.actions.filter(a => a.identifier !== "default" && String(a.text).length > 0) : []

    implicitHeight: layout.implicitHeight + 26
    radius: Theme.cornerLInc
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
        color: Theme.ink
        opacity: area.containsMouse && root.defaultAction ? 0.04 : 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    ColumnLayout {
        id: layout
        x: 16
        y: 12
        width: parent.width - 32
        spacing: 8

        // ---- header: app, time, close ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 7
            Item {
                implicitWidth: 18
                implicitHeight: 18
                IconImage {
                    id: smallIcon
                    anchors.fill: parent
                    source: root.appIconSource
                    visible: source.toString().length > 0 && status !== Image.Error && status !== Image.Null
                }
                MIcon {
                    anchors.centerIn: parent
                    visible: !smallIcon.visible
                    icon: root.own.length > 0 ? root.own : "notifications"
                    filled: true
                    size: 16
                    color: Theme.primary
                }
            }
            Label {
                Layout.fillWidth: true
                elide: Text.ElideRight
                text: {
                    const app = root.notification ? Notifs.appTitle(root.notification) : ""
                    const when = root.notification ? Notifs.age(root.notification) : ""
                    return when.length > 0 ? app + "  ·  " + when : app
                }
                font.pixelSize: Theme.textLabel
                font.weight: Font.DemiBold
                color: Theme.inkMuted
            }
            IconBtn {
                visible: !root.replying
                icon: "close"
                size: 26
                Layout.topMargin: -4
                Layout.bottomMargin: -4
                Layout.rightMargin: -6
                onClicked: root.dismissed()
            }
        }

        // ---- picture and text ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Item {
                Layout.alignment: Qt.AlignTop
                visible: root.picture.length > 0 || root.own.length > 0
                implicitWidth: 46
                implicitHeight: 46
                ClippingRectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Theme.primaryContainer
                    visible: root.picture.length > 0 && photo.status !== Image.Error
                    Image {
                        id: photo
                        anchors.fill: parent
                        source: root.picture
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(92, 92)
                        asynchronous: true
                        smooth: true
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: Theme.primaryContainer
                    visible: root.picture.length === 0 || photo.status === Image.Error
                    MIcon {
                        anchors.centerIn: parent
                        icon: root.own.length > 0 ? root.own : "notifications"
                        filled: true
                        size: 22
                        color: Theme.inkOnPrimaryContainer
                    }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignVCenter
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    text: root.notification ? (root.notification.summary || Notifs.appTitle(root.notification)) : ""
                    elide: Text.ElideRight
                    font.pixelSize: Theme.textBody + 1
                    font.weight: Font.Bold
                }
                Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.notification ? root.notification.body : ""
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 4
                    elide: Text.ElideRight
                    lineHeight: 1.1
                    color: Theme.alpha(Theme.ink, 0.78)
                }
            }
        }

        // ---- what the app offers (Reply, Mark as read, ...) ----
        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 2
            visible: (root.buttons.length > 0 || root.canReply) && !root.replying
            spacing: 6
            Pressable {
                visible: root.canReply
                width: replyLabel.implicitWidth + 50
                height: 34
                color: Theme.primary
                tint: Theme.inkOnPrimary
                onClicked: { root.replying = true; answer.forceActiveFocus() }
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "reply"; size: 18; color: Theme.inkOnPrimary }
                    Label {
                        id: replyLabel
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lang.t("Reply")
                        font.pixelSize: Theme.textLabel + 1
                        font.weight: Font.DemiBold
                        color: Theme.inkOnPrimary
                    }
                }
            }
            Repeater {
                model: root.buttons
                Pressable {
                    id: act
                    required property var modelData
                    width: actLabel.implicitWidth + 28
                    height: 34
                    color: Theme.secondaryContainer
                    tint: Theme.inkOnSecondaryContainer
                    onClicked: { act.modelData.invoke(); root.dismissed() }
                    Label {
                        id: actLabel
                        anchors.centerIn: parent
                        text: act.modelData.text
                        font.pixelSize: Theme.textLabel + 1
                        font.weight: Font.DemiBold
                        color: Theme.inkOnSecondaryContainer
                    }
                }
            }
        }

        // ---- answering ----
        RowLayout {
            Layout.fillWidth: true
            visible: root.replying
            spacing: 6
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 40
                radius: Theme.cornerM
                color: Theme.surfaceContainerHighest
                border.width: 2
                border.color: Theme.primary
                TextInput {
                    id: answer
                    anchors.fill: parent
                    anchors.leftMargin: 14
                    anchors.rightMargin: 14
                    verticalAlignment: TextInput.AlignVCenter
                    color: Theme.ink
                    selectionColor: Theme.primaryContainer
                    font.family: Theme.font
                    font.features: ({ "liga": 0, "clig": 0 })
                    font.pixelSize: Theme.textLabel + 1
                    clip: true
                    Keys.onReturnPressed: root.send()
                    Keys.onEnterPressed: root.send()
                    Keys.onEscapePressed: { text = ""; root.replying = false }
                    Label {
                        visible: answer.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.notification && root.notification.inlineReplyPlaceholder ? root.notification.inlineReplyPlaceholder : Lang.t("Your answer")
                        font.pixelSize: Theme.textLabel + 1
                        color: Theme.inkMuted
                    }
                }
            }
            IconBtn { icon: "close"; size: 36; onClicked: { answer.text = ""; root.replying = false } }
            IconBtn { icon: "send"; size: 36; selected: true; onClicked: root.send() }
        }
    }
}
