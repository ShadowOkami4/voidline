import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Notifications waiting, for the lock screen: which apps wrote and how
// often, never what they wrote.
//  pill – a bell with the count, the apps' icons beside it.
//  list – one row per app: icon, name, how many, how long ago.
Item {
    id: w
    property var options: ({})
    property bool live: true
    readonly property string variant: options.style === "list" ? "list" : "pill"
    readonly property var pal: Widgets.palette(options.accent)

    // One group per app, newest first: { name, icon, count, age }.
    readonly property var groups: {
        const out = []
        for (const n of Notifs.list) {
            const name = Notifs.appTitle(n) || Lang.t("Unknown app")
            let g = out.find(x => x.name === name)
            if (!g) {
                const e = Notifs.entryOf(n)
                g = { name: name, icon: (e && e.icon) || Notifs.iconOf(n), count: 0, age: Notifs.age(n) }
                out.push(g)
            }
            g.count += 1
        }
        return out
    }
    readonly property int total: Notifs.list.length
    readonly property string countText: total === 0 ? Lang.t("No notifications")
        : total === 1 ? Lang.t("1 notification") : Lang.t("%1 notifications", total)

    implicitWidth: variant === "list" ? 340 : Math.max(220, pillRow.implicitWidth + 28)
    implicitHeight: variant === "list" ? Math.max(120, 76 + Math.min(4, groups.length) * 48 + (groups.length > 4 ? 28 : 0) + 12) : 72
    readonly property real cardRadius: variant === "pill" ? height / 2 : M3.Md.cornerXXL

    // ---- pill ----
    Row {
        id: pillRow
        visible: w.variant === "pill"
        x: 12; anchors.verticalCenter: parent.verticalCenter
        spacing: 12
        Blob {
            anchors.verticalCenter: parent.verticalCenter
            size: 48; lobes: 8; fill: w.total > 0 ? w.pal.soft : M3.Md.surfaceContainerHighest
            M3.Icon { anchors.centerIn: parent; name: w.total > 0 ? "notifications_unread" : "notifications"; filled: true; size: 24
                color: w.total > 0 ? w.pal.onSoft : M3.Md.surfaceVariantInk }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            M3.Txt { role: "titleSmall"; emphasized: true; text: w.countText }
            M3.Txt { visible: w.total > 0; role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("Content hidden") }
        }
        Row {
            visible: w.groups.length > 0
            anchors.verticalCenter: parent.verticalCenter
            spacing: -8
            Repeater {
                model: w.groups.slice(0, 5)
                Rectangle {
                    required property var modelData
                    width: 36; height: 36; radius: 18
                    color: M3.Md.surfaceContainerHighest
                    border.width: 2; border.color: M3.Md.surfaceContainer
                    AppIcon { anchors.centerIn: parent; size: 24; icon: parent.modelData.icon; name: parent.modelData.name }
                }
            }
            Rectangle {
                visible: w.groups.length > 5
                width: 36; height: 36; radius: 18
                color: M3.Md.secondaryContainer
                M3.Txt { anchors.centerIn: parent; role: "labelMedium"; color: M3.Md.secondaryContainerInk; text: "+" + (w.groups.length - 5) }
            }
        }
    }

    // ---- list ----
    Item {
        visible: w.variant === "list"
        anchors.fill: parent
        Row {
            x: 20; y: 18
            spacing: 12
            Blob {
                anchors.verticalCenter: parent.verticalCenter
                size: 40; lobes: 8; fill: w.total > 0 ? w.pal.soft : M3.Md.surfaceContainerHighest
                M3.Icon { anchors.centerIn: parent; name: w.total > 0 ? "notifications_unread" : "notifications"; filled: true; size: 20
                    color: w.total > 0 ? w.pal.onSoft : M3.Md.surfaceVariantInk }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                M3.Txt { role: "titleSmall"; emphasized: true; text: w.countText }
                M3.Txt { role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("Content hidden") }
            }
        }
        Column {
            x: 12; y: 76; width: parent.width - 24
            spacing: 4
            Repeater {
                model: w.groups.slice(0, 4)
                Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    width: parent.width; height: 44; radius: 22
                    color: index === 0 ? M3.Md.alpha(M3.Md.secondaryContainer, 0.8) : M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.7)
                    AppIcon { x: 10; anchors.verticalCenter: parent.verticalCenter; size: 26; icon: row.modelData.icon; name: row.modelData.name }
                    M3.Txt { x: 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 46 - tail.width - 20
                        role: "labelLarge"; text: row.modelData.name; elide: Text.ElideRight }
                    Row {
                        id: tail
                        anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                        spacing: 8
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: row.modelData.age }
                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.max(28, cnt.implicitWidth + 14); height: 28; radius: 14
                            color: w.pal.accent
                            M3.Txt { id: cnt; anchors.centerIn: parent; role: "labelMedium"; emphasized: true; color: w.pal.onAccent; text: row.modelData.count }
                        }
                    }
                }
            }
            M3.Txt {
                visible: w.groups.length > 4
                x: 12; height: 24; verticalAlignment: Text.AlignVCenter
                role: "labelMedium"; color: M3.Md.surfaceVariantInk
                text: Lang.t("and %1 more apps", w.groups.length - 4)
            }
            Rectangle {
                visible: w.groups.length === 0
                width: parent.width; height: 44; radius: 22
                color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.7)
                M3.Txt { anchors.centerIn: parent; role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("All caught up") }
            }
        }
    }
}
