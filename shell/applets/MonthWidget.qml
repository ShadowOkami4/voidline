import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Month: the name large, the weekdays and the days; today sits on a
// cookie, weekends are quieter. "week" shows only this week.
Item {
    id: w
    property var options: ({})
    property bool live: true
    readonly property string variant: options.style === "week" ? "week" : "month"
    readonly property var pal: Widgets.palette(options.accent)
    SystemClock { id: clock; precision: SystemClock.Hours; enabled: w.live }
    readonly property date now: clock.date
    // Where the week starts (0 Sunday … 6 Saturday), from your language.
    readonly property int weekStart: Lang.locale.firstDayOfWeek % 7
    readonly property int first: (new Date(now.getFullYear(), now.getMonth(), 1).getDay() - weekStart + 7) % 7
    readonly property int days: new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
    readonly property var start: { const d = new Date(now.getFullYear(), now.getMonth(), now.getDate()); d.setDate(d.getDate() - (d.getDay() - weekStart + 7) % 7); return d }
    function weekday(i, format) { return Lang.locale.dayName((weekStart + i) % 7, format) }
    function quiet(i) { const d = (weekStart + i) % 7; return d === 0 || d === 6 }
    implicitWidth: variant === "week" ? 420 : 330; implicitHeight: variant === "week" ? 150 : 340
    readonly property real cardRadius: M3.Md.cornerXXL

    M3.Txt { x: 22; y: 16; role: "headlineMedium"; emphasized: true; text: Lang.date(w.now, "MMMM"); color: w.pal.accent }
    Row {
        visible: w.variant === "week"
        anchors.centerIn: parent; anchors.verticalCenterOffset: 14
        spacing: 6
        Repeater {
            model: 7
            Column {
                id: wd
                required property int index
                readonly property var day: new Date(w.start.getFullYear(), w.start.getMonth(), w.start.getDate() + index)
                readonly property bool today: day.getDate() === w.now.getDate() && day.getMonth() === w.now.getMonth()
                spacing: 6
                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; color: M3.Md.surfaceVariantInk; text: w.weekday(wd.index, Locale.ShortFormat).slice(0, 2) }
                Item { width: 50; height: 50
                    Blob { anchors.centerIn: parent; size: 50; lobes: wd.today ? 8 : 0; fill: wd.today ? w.pal.accent : M3.Md.surfaceContainerHighest }
                    WNum { anchors.centerIn: parent; px: 20; text: wd.day.getDate(); color: wd.today ? w.pal.onAccent : M3.Md.surfaceInk } }
            }
        }
    }
    Grid {
        visible: w.variant === "month"
        x: 14; y: 66
        columns: 7; columnSpacing: 0; rowSpacing: 0
        Repeater {
            model: 7
            M3.Txt { required property int index; width: 43; height: 28; horizontalAlignment: Text.AlignHCenter; role: "labelMedium"; color: M3.Md.surfaceVariantInk
                text: w.weekday(index, Locale.NarrowFormat) }
        }
        Repeater {
            model: w.first + w.days
            Item {
                id: cell
                required property int index
                readonly property int day: index - w.first + 1
                readonly property bool today: day === w.now.getDate()
                width: 43; height: 40
                Blob { visible: cell.today; anchors.centerIn: parent; size: 40; lobes: 8; fill: w.pal.accent }
                M3.Txt { visible: cell.day > 0; anchors.centerIn: parent; role: cell.today ? "titleMedium" : "bodyMedium"; emphasized: cell.today; text: cell.day
                    color: cell.today ? w.pal.onAccent : (w.quiet(cell.index % 7) ? M3.Md.surfaceVariantInk : M3.Md.surfaceInk) }
            }
        }
    }
}
