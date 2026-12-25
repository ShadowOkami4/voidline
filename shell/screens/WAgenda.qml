import QtQuick
import qs.services
import qs.widgets

// Agenda: the day as a big number with its name, then the next events as
// rows with a coloured bar for their length. From the Events service; an
// empty day says so.
WSurface {
    id: w
    property string variant: "today"
    property var opts: ({})
    property var now: new Date()
    readonly property var next: Events.all.filter(e => e && e.start && new Date(e.start) >= new Date(now.getFullYear(), now.getMonth(), now.getDate())).slice(0, 3)
    implicitWidth: 330; implicitHeight: variant === "list" ? 180 : 240
    radius: Md.cornerXXL
    Row {
        visible: w.variant === "today"
        x: 20; y: 14; spacing: 12
        Num { px: 76; text: w.now.getDate(); color: Md.primary }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Txt { role: "titleLarge"; text: w.now.toLocaleDateString(Proto.locale, "dddd") }
            Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; text: w.now.toLocaleDateString(Proto.locale, "MMMM yyyy") }
        }
    }
    Column {
        x: 16; y: w.variant === "list" ? 16 : 112; width: parent.width - 32
        spacing: 6
        Repeater {
            model: w.next
            Rectangle {
                required property var modelData
                required property int index
                width: parent.width; height: 36; radius: 18
                color: index === 0 ? Md.secondaryContainer : Md.surfaceContainerHighest
                Rectangle { x: 6; y: 6; width: 24; height: 24; radius: 12; color: [Md.primary, Md.tertiary, Md.secondary][index] }
                Txt { x: 40; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 110; role: "labelLarge"; text: modelData.title || modelData.summary || Proto.t("Termin"); elide: Text.ElideRight }
                Txt { anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } role: "labelMedium"; color: Md.surfaceVariantInk; text: Qt.formatTime(new Date(modelData.start), "HH:mm") }
            }
        }
        Rectangle {
            visible: w.next.length === 0
            width: parent.width; height: 104; radius: Md.cornerXL
            color: Md.surfaceContainerHighest
            Row { anchors.centerIn: parent; spacing: 12
                Blob { size: 48; lobes: 9; fill: Md.tertiaryContainer
                    Icon { anchors.centerIn: parent; name: "event_available"; filled: true; color: Md.tertiaryContainerInk } }
                Column { anchors.verticalCenter: parent.verticalCenter
                    Txt { role: "titleSmall"; text: Proto.t("Keine Termine") }
                    Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: Proto.t("Der Tag gehört dir") } } }
        }
    }
}
