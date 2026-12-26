import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Agenda: the day as a large number with its name ("today"), then the next
// events as rows; "list" shows only the rows. From the Events service (your
// own events and the calendars you added); an empty stretch says so.
Item {
    id: w
    property var options: ({})
    property bool live: true
    readonly property string variant: options.style === "list" ? "list" : "today"
    readonly property var pal: Widgets.palette(options.accent)
    // What the events are stays hidden (the lock screen's default): only
    // when they are.
    readonly property bool hideTitles: options.hideTitles === true
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: w.live }
    readonly property date now: clock.date
    readonly property date today: new Date(now.getFullYear(), now.getMonth(), now.getDate())
    // [{ date, e, inDays }], at most three.
    readonly property var next: {
        void Events.all
        const out = []
        const days = Number(options.days) || 7
        for (let i = 0; i < days && out.length < 3; ++i) {
            const d = new Date(today.getFullYear(), today.getMonth(), today.getDate() + i)
            for (const e of Events.on(d)) if (out.length < 3) out.push({ date: d, e: e, inDays: i })
        }
        return out
    }
    function when(item) {
        const day = item.inDays === 0 ? "" : item.inDays === 1 ? Lang.t("Tomorrow") : Lang.date(item.date, "ddd d")
        return [day, item.e.time || ""].filter(x => x).join(" ") || Lang.t("All day")
    }
    implicitWidth: 330; implicitHeight: variant === "list" ? 180 : 240
    readonly property real cardRadius: M3.Md.cornerXXL

    Row {
        visible: w.variant === "today"
        x: 20; y: 14; spacing: 12
        WNum { px: 76; text: w.now.getDate(); color: w.pal.accent }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            M3.Txt { role: "titleLarge"; text: Lang.date(w.now, "dddd") }
            M3.Txt { role: "bodyMedium"; color: M3.Md.surfaceVariantInk; text: Lang.date(w.now, "MMMM yyyy") }
        }
    }
    Column {
        x: 16; y: w.variant === "list" ? 16 : 112; width: parent.width - 32
        spacing: 6
        Repeater {
            model: w.next
            Rectangle {
                id: row
                required property var modelData
                required property int index
                width: parent.width; height: 36; radius: 18
                color: index === 0 ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHighest
                Rectangle { x: 6; y: 6; width: 24; height: 24; radius: 12; color: [w.pal.accent, M3.Md.tertiary, M3.Md.secondary][row.index] }
                M3.Txt { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 40 - when.width - 24; role: "labelLarge"; text: w.hideTitles ? Lang.t("Event") : row.modelData.e.title; elide: Text.ElideRight }
                M3.Txt { id: when; anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } role: "labelMedium"; color: M3.Md.surfaceVariantInk; text: w.when(row.modelData) }
            }
        }
        Rectangle {
            visible: w.next.length === 0
            width: parent.width; height: w.variant === "list" ? 148 : 104; radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerHighest
            Row { anchors.centerIn: parent; spacing: 12
                Blob { size: 48; lobes: 9; fill: M3.Md.tertiaryContainer
                    M3.Icon { anchors.centerIn: parent; name: "event_available"; filled: true; color: M3.Md.tertiaryContainerInk } }
                Column { anchors.verticalCenter: parent.verticalCenter
                    M3.Txt { role: "titleSmall"; text: Lang.t("No events") }
                    M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("The day is yours") } } }
        }
    }
}
