import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// A date-only calendar. Noon keeps day arithmetic clear of DST changes.
ColumnLayout {
    id: root
    property var options: ({})
    readonly property var pal: Widgets.palette(options.accent)
    readonly property bool week: options.style === "week"
    readonly property date today: clock.date
    readonly property int year: today.getFullYear()
    readonly property int monthIndex: today.getMonth()
    readonly property int first: Lang.locale.firstDayOfWeek % 7
    readonly property int offset: (new Date(year, monthIndex, 1, 12).getDay() - first + 7) % 7
    readonly property int days: new Date(year, monthIndex + 1, 0, 12).getDate()
    readonly property int start: week ? today.getDate() - (today.getDay() - first + 7) % 7 : 1 - offset
    spacing: 12

    SystemClock { id: clock; precision: SystemClock.Minutes }
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        Blob {
            size: 40
            lobes: 7
            fill: root.pal.soft
            MIcon { anchors.centerIn: parent; icon: "calendar_month"; size: 22; color: root.pal.onSoft }
        }
        Label {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignLeft
            text: Lang.date(root.today, "MMMM")
            font.pixelSize: Theme.textHeadline
            font.weight: Font.Black
        }
        Label { text: root.year; color: root.pal.accent; font.weight: Font.Bold }
    }
    GridLayout {
        columns: 7
        rowSpacing: 4
        columnSpacing: 4
        LayoutMirroring.enabled: false
        LayoutMirroring.childrenInherit: true
        Repeater {
            model: 7
            Label {
                required property int index
                Layout.preferredWidth: 38
                horizontalAlignment: Text.AlignHCenter
                text: Lang.date(new Date(root.year, root.monthIndex, root.start + index, 12), "ddd")
                font.pixelSize: Theme.textLabelS
                font.weight: Font.Bold
                color: Theme.inkMuted
            }
        }
        Repeater {
            model: root.week ? 7 : 7 * Math.ceil((root.offset + root.days) / 7)
            Rectangle {
                required property int index
                readonly property int day: root.start + index
                readonly property bool current: day === root.today.getDate()
                readonly property bool outside: day < 1 || day > root.days
                implicitWidth: 38
                implicitHeight: 34
                radius: 17
                color: current ? root.pal.accent : "transparent"
                Label {
                    anchors.centerIn: parent
                    text: parent.outside ? (root.week ? new Date(root.year, root.monthIndex, parent.day, 12).getDate() : "") : parent.day
                    font.weight: parent.current ? Font.Black : Font.DemiBold
                    color: parent.current ? root.pal.onAccent : parent.outside ? Theme.inkMuted : Theme.ink
                }
            }
        }
    }
}
