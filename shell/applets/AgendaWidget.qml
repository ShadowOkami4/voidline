import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The next events from the calendar, today included.
Item {
    id: root
    property var options: ({})

    implicitWidth: 300
    implicitHeight: column.implicitHeight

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
        width: parent.width
        spacing: 10

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: "event"; size: 18; color: Theme.primary }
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
                    color: line.modelData.inDays === 0 ? Theme.primary : (line.modelData.e.own ? Theme.tertiary : Theme.secondary)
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
}
