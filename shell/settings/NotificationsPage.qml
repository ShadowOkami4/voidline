import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Notifications (Starlight): "do not disturb" is the hero with its ways
// (off, on, for a while, until morning); beside it a live popup that shows
// how long popups stay. Below: popups and night on one side, per app on the
// other.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860
    readonly property bool dnd: Config.doNotDisturb
    // Which "for a while" was picked last (for the segmented button).
    property var quietPick: Config.dndUntil > 0 ? "timed" : (dnd ? "on" : "off")

    // The live popup in the hero comes back every few seconds.
    property bool showing: true
    Timer { id: hide; interval: Config.notifTimeout * 1000; onTriggered: page.showing = false }
    Timer { interval: Config.notifTimeout * 1000 + 1200; running: page.visible && !page.dnd; repeat: true; onTriggered: { page.showing = true; hide.restart() } }

    M3.Hero {
        Layout.fillWidth: true
        variant: page.dnd ? "tertiary" : "primary"
        icon: page.dnd ? "do_not_disturb_on" : "notifications_active"
        label: Lang.t("Do not disturb")
        big: !page.dnd ? Lang.t("Notifications are on")
            : Config.dndUntil > 0 ? Lang.t("Quiet until ") + Lang.date(new Date(Config.dndUntil), "ddd HH:mm") : Lang.t("Do not disturb")
        text: !page.dnd ? Lang.t("They pop up as they arrive.") : Lang.t("Notifications are collected quietly.")
        sideWidth: 0.5
        slotHeight: 150
        Item {
            anchors.fill: parent
            // A popup as it looks with these settings.
            Rectangle {
                id: pop
                width: Math.min(parent.width, 360); height: 84
                anchors.horizontalCenter: parent.horizontalCenter
                y: page.showing && !page.dnd ? 0 : -20
                opacity: page.showing && !page.dnd ? 1 : 0
                Behavior on y { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasizedDecelerate } }
                Behavior on opacity { NumberAnimation { duration: M3.Md.medium2 } }
                radius: M3.Md.cornerL
                color: M3.Md.surfaceContainerHigh
                Blob { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 40; lobes: 8; fill: M3.Md.secondaryContainer
                    M3.Icon { anchors.centerIn: parent; name: "notifications"; size: 20; filled: true; color: M3.Md.secondaryContainerInk } }
                Column {
                    x: 66; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80
                    M3.Txt { role: "titleSmall"; text: Lang.t("Test notification") }
                    M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("This is what a notification looks like.") }
                }
                Rectangle {   // time left
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                    height: 3; radius: 1.5; color: M3.Md.surfaceContainerHighest
                    Rectangle { id: bar; height: 3; radius: 1.5; color: M3.Md.primary; width: parent.width
                        NumberAnimation on width { running: page.showing && !page.dnd; from: bar.parent.width; to: 0; duration: Config.notifTimeout * 1000 } }
                }
            }
            M3.Segmented {
                anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                value: page.quietPick
                onPicked: id => {
                    if (id === "off") { Config.dndUntil = 0; Config.doNotDisturb = false }
                    else if (id === "on") { Config.dndUntil = 0; Config.doNotDisturb = true }
                    else Notifs.quiet(id)
                    page.quietPick = id
                }
                options: [{ id: "off", label: Lang.t("Off") }, { id: "on", label: Lang.t("On") }, { id: 1, label: Lang.t("1 h") }, { id: 3, label: Lang.t("3 h") }, { id: -1, label: Lang.t("Until 7:00") }]
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24
        rowSpacing: 32

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: "Popups" }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 112
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                M3.Txt { x: 20; y: 16; role: "labelLarge"; text: Lang.t("Time on screen") }
                M3.Segmented {
                    x: 20; y: 52; width: parent.width - 40; fill: true
                    value: Config.notifTimeout
                    onPicked: id => { Config.notifTimeout = id; page.showing = true; hide.restart() }
                    options: [3, 5, 8, 15].map(s => ({ id: s, label: s + " s" }))
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "stacks"; accent: 2; lobes: 4
                    headline: Lang.t("Shown at once")
                    supporting: Lang.t("More than this wait in the notification list.")
                    trailing: Row {
                        spacing: 4
                        M3.IconButton { variant: "tonal"; icon: "remove"; onClicked: Config.notifMaxPopups = Math.max(1, Config.notifMaxPopups - 1) }
                        M3.Txt { width: 32; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: Config.notifMaxPopups }
                        M3.IconButton { variant: "tonal"; icon: "add"; onClicked: Config.notifMaxPopups = Math.min(6, Config.notifMaxPopups + 1) }
                    }
                    interactive: false
                }
                M3.ListItem {
                    icon: "priority_high"; accent: 5; lobes: 9
                    headline: Lang.t("Keep urgent ones")
                    supporting: Lang.t("Urgent notifications stay until you dismiss them.")
                    toggle: true; checked: Config.notifKeepUrgent
                    onClicked: Config.notifKeepUrgent = !Config.notifKeepUrgent
                }
                M3.ListItem {
                    icon: "sports_esports"; accent: 3; lobes: 8
                    headline: Lang.t("Quiet in games")
                    supporting: Lang.t("While game mode is on")
                    toggle: true; checked: Config.quietInGames
                    onClicked: Config.quietInGames = !Config.quietInGames
                }
                M3.ListItem {
                    icon: "bedtime"; accent: 4; lobes: 5
                    headline: Lang.t("Quiet at night")
                    supporting: Config.dndAuto ? Lang.t("Do not disturb from %1 to %2, every day.", Config.dndFrom, Config.dndTo)
                        : Lang.t("Switch do not disturb on at night by itself.")
                    toggle: true; checked: Config.dndAuto
                    onClicked: Config.dndAuto = !Config.dndAuto
                }
                M3.ListItem {
                    visible: Config.dndAuto
                    icon: "schedule"; accent: 4; lobes: 0
                    headline: Lang.t("From – to")
                    interactive: false
                    trailing: Row {
                        spacing: 8
                        TimeField { anchors.verticalCenter: parent.verticalCenter; value: Config.dndFrom; onPicked: v => Config.dndFrom = v }
                        TimeField { anchors.verticalCenter: parent.verticalCenter; value: Config.dndTo; onPicked: v => Config.dndTo = v }
                    }
                }
            }
            Row {
                spacing: 8
                M3.Button {
                    variant: "tonal"; icon: "send"; text: Lang.t("Send a test notification")
                    onClicked: Quickshell.execDetached(["notify-send", "-a", "Voidline", "-i", "voidline-notifications_active",
                        Lang.t("Test notification"), Lang.t("This is what a notification looks like.")])
                }
                M3.Button {
                    visible: Notifs.list.length > 0
                    variant: "text"; icon: "clear_all"
                    text: Lang.t("Clear all") + " (" + Notifs.list.length + ")"
                    onClicked: Notifs.clear()
                }
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Per app") }
            M3.Txt {
                visible: Notifs.apps.length === 0
                Layout.fillWidth: true
                leftPadding: 16
                role: "bodyMedium"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                text: Lang.t("Apps show up here after their first notification.")
            }
            Column {
                Layout.fillWidth: true
                spacing: 2
                Repeater {
                    model: Notifs.apps
                    M3.ListItem {
                        required property string modelData
                        required property int index
                        readonly property bool muted: Config.notifMuted.includes(modelData)
                        first: index === 0; last: index === Notifs.apps.length - 1
                        icon: muted ? "notifications_off" : "notifications"
                        accent: index; lobes: [8, 4, 9, 5, 0][index % 5]
                        headline: modelData
                        supporting: muted ? Lang.t("Collected quietly, no popups.") : Lang.t("Popups allowed.")
                        toggle: true; checked: !muted
                        onClicked: Notifs.setMuted(modelData, !muted)
                    }
                }
            }
        }
    }
}
