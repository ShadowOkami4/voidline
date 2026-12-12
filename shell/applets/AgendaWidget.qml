import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The next events from the calendar, today included.
// Variants (options.style): "list", "sheet" (today's date as a calendar
// sheet next to the list) and "next" (only the next event, large).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["sheet", "next"].includes(options.style) ? options.style : "list"

    implicitWidth: look === "sheet" ? 360 : 300
    implicitHeight: look === "list" ? column.implicitHeight : (look === "sheet" ? sheet.implicitHeight : nextLook.implicitHeight)

    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date today: new Date(clock.date.getFullYear(), clock.date.getMonth(), clock.date.getDate())
    // [{ date, e, inDays }], at most six.
    readonly property var upcoming: {
        void Events.all
        const out = []
        const days = Number(root.options.days) || 7
        for (let i = 0; i < days && out.length < 6; ++i) {
            const d = new Date(today.getFullYear(), today.getMonth(), today.getDate() + i)
            for (const e of Events.on(d)) if (out.length < 6) out.push({ date: d, e: e, inDays: i })
        }
        return out
    }
    function when(item) {
        const day = item.inDays === 0 ? Lang.t("Today") : (item.inDays === 1 ? Lang.t("Tomorrow") : Lang.date(item.date, "ddd d"))
        return item.e.time ? day + ", " + item.e.time : day
    }

    ColumnLayout {
        id: column
        visible: root.look === "list"
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: "event"; size: 18; color: root.pal.accent }
            Label { Layout.fillWidth: true; text: Lang.t("Agenda"); font.weight: Font.Bold }
            IconBtn {
                icon: "add"
                size: 30
                label: Lang.t("Calendar")
                onClicked: Shell.toggle("calendar", null)
            }
        }

        Label {
            visible: root.upcoming.length === 0
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.inkMuted
            text: Lang.t("Nothing planned.")
        }

        Repeater {
            model: root.upcoming
            RowLayout {
                id: line
                required property var modelData
                Layout.fillWidth: true
                spacing: 10
                Rectangle {
                    implicitWidth: 4
                    Layout.fillHeight: true
                    radius: 2
                    color: line.modelData.inDays === 0 ? root.pal.accent : (line.modelData.e.own ? Theme.tertiary : Theme.secondary)
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: line.modelData.e.title; font.weight: Font.DemiBold }
                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: root.when(line.modelData); font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                }
            }
        }
    }

    // ---- sheet: a calendar sheet and the list ----------------------------------------
    RowLayout {
        id: sheet
        visible: root.look === "sheet"
        width: parent.width
        spacing: 16
        Rectangle {
            Layout.alignment: Qt.AlignTop
            implicitWidth: 96
            implicitHeight: 108
            radius: Theme.cornerL
            color: Theme.surfaceContainerHighest
            clip: true
            Rectangle {
                width: parent.width
                height: 30
                color: root.pal.accent
                Label {
                    anchors.centerIn: parent
                    text: Lang.date(clock.date, "MMMM")
                    font.pixelSize: Theme.textLabel
                    font.weight: Font.Black
                    color: root.pal.onAccent
                }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 30
                text: clock.date.getDate()
                font.pixelSize: 52
                font.weight: Font.Black
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 6
                text: Lang.date(clock.date, "dddd")
                font.pixelSize: Theme.textLabelS
                color: Theme.inkMuted
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 8
            Label {
                visible: root.upcoming.length === 0
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.inkMuted
                text: Lang.t("Nothing planned.")
            }
            Repeater {
                model: root.upcoming.slice(0, 4)
                ColumnLayout {
                    id: item
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 0
                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: item.modelData.e.title; font.weight: Font.DemiBold }
                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: root.when(item.modelData); font.pixelSize: Theme.textLabelS; color: item.modelData.inDays === 0 ? root.pal.accent : Theme.inkMuted }
                }
            }
        }
    }

    // ---- next: the next event, large --------------------------------------------------
    ColumnLayout {
        id: nextLook
        visible: root.look === "next"
        width: parent.width
        spacing: 4
        readonly property var first: root.upcoming.length > 0 ? root.upcoming[0] : null
        Label {
            text: nextLook.first ? root.when(nextLook.first) : Lang.t("Agenda")
            font.pixelSize: Theme.textLabel
            font.weight: Font.Black
            color: root.pal.accent
        }
        Label {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            text: nextLook.first ? nextLook.first.e.title : Lang.t("Nothing planned.")
            font.pixelSize: Theme.textHeadline
            font.weight: Font.Black
            color: nextLook.first ? Theme.ink : Theme.inkMuted
        }
        Label {
            visible: root.upcoming.length > 1
            text: Lang.t("then %1", root.upcoming.length > 1 ? root.upcoming[1].e.title : "")
            font.pixelSize: Theme.textLabel
            color: Theme.inkMuted
            elide: Text.ElideRight
            Layout.fillWidth: true
        }
    }
}
