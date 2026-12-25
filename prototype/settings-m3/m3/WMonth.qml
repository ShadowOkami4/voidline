import QtQuick
import qs.widgets

// Month: the name large, the weekdays, and the days; today sits on a primary
// cookie, weekends are quieter.
WSurface {
    id: w
    property string variant: "month"
    property var opts: ({})
    property var now: new Date()
    readonly property int first: (new Date(now.getFullYear(), now.getMonth(), 1).getDay() + 6) % 7
    readonly property int days: new Date(now.getFullYear(), now.getMonth() + 1, 0).getDate()
    implicitWidth: variant === "week" ? 420 : 330; implicitHeight: variant === "week" ? 150 : 340
    radius: Md.cornerXXL
    readonly property var monday: { const d = new Date(now); d.setDate(d.getDate() - (d.getDay() + 6) % 7); return d }
    Row {
        visible: w.variant === "week"
        anchors.centerIn: parent; anchors.verticalCenterOffset: 14
        spacing: 6
        Repeater {
            model: 7
            Column {
                required property int index
                readonly property var day: new Date(w.monday.getFullYear(), w.monday.getMonth(), w.monday.getDate() + index)
                readonly property bool today: day.getDate() === w.now.getDate()
                spacing: 6
                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; color: Md.surfaceVariantInk; text: ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"][index] }
                Item { width: 50; height: 50
                    Blob { anchors.centerIn: parent; size: 50; lobes: parent.parent.today ? 8 : 0; fill: parent.parent.today ? Md.primary : Md.surfaceContainerHighest }
                    Num { anchors.centerIn: parent; px: 20; text: parent.parent.day.getDate(); color: parent.parent.today ? Md.primaryInk : Md.surfaceInk } }
            }
        }
    }
    Txt {
        x: 22; y: 16; role: "headlineMedium"; emphasized: true; text: w.now.toLocaleDateString(Qt.locale("de_DE"), "MMMM"); color: Md.primary }
    Grid {
        visible: w.variant === "month"
        x: 14; y: 66
        columns: 7; columnSpacing: 0; rowSpacing: 0
        Repeater {
            model: ["M", "D", "M", "D", "F", "S", "S"]
            Txt { required property string modelData; width: 43; height: 28; horizontalAlignment: Text.AlignHCenter; role: "labelMedium"; color: Md.surfaceVariantInk; text: modelData }
        }
        Repeater {
            model: w.first + w.days
            Item {
                required property int index
                readonly property int day: index - w.first + 1
                readonly property bool today: day === w.now.getDate()
                width: 43; height: 40
                Blob { visible: parent.today; anchors.centerIn: parent; size: 40; lobes: 8; fill: Md.primary }
                Txt { visible: parent.day > 0; anchors.centerIn: parent; role: parent.today ? "titleMedium" : "bodyMedium"; emphasized: parent.today; text: parent.day
                    color: parent.today ? Md.primaryInk : (index % 7 >= 5 ? Md.surfaceVariantInk : Md.surfaceInk) }
            }
        }
    }
}
