import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// A large clock with the date, and the clocks for other places from
// Settings > Date & time underneath.
Item {
    id: root
    property var options: ({})

    implicitWidth: 300
    implicitHeight: column.implicitHeight

    SystemClock { id: clock; precision: root.options.seconds ? SystemClock.Seconds : SystemClock.Minutes }
    readonly property var zones: root.options.zones !== false ? Config.worldClocks : []

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 2

        Label {
            Layout.fillWidth: true
            text: Qt.formatDateTime(clock.date, Config.clock24h ? (root.options.seconds ? "HH:mm:ss" : "HH:mm") : (root.options.seconds ? "h:mm:ss AP" : "h:mm AP"))
            font.pixelSize: Theme.textDisplay + 8
            font.weight: Font.Black
            font.letterSpacing: -2
            font.features: ({ tnum: 1 })
        }
        Label {
            Layout.fillWidth: true
            visible: root.options.date !== false
            text: Lang.date(clock.date, Lang.t("dddd, d MMMM"))
            font.pixelSize: Theme.textTitle
            font.weight: Font.DemiBold
            color: Theme.primary
        }

        // Other places, one line each.
        ColumnLayout {
            visible: root.zones.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 12
            spacing: 4
            Repeater {
                model: root.zones
                RowLayout {
                    id: zone
                    required property string modelData
                    readonly property var there: Clocks.timeIn(modelData, clock.date)
                    Layout.fillWidth: true
                    spacing: 8
                    MIcon { icon: "public"; size: 16; color: Theme.inkMuted }
                    Label { Layout.fillWidth: true; elide: Text.ElideRight; text: Clocks.cityOf(zone.modelData) }
                    Label { text: Clocks.difference(zone.modelData, clock.date); font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                    Label {
                        text: zone.there ? Qt.formatDateTime(zone.there, Config.clock24h ? "HH:mm" : "h:mm AP") : "–"
                        font.weight: Font.Bold
                        font.features: ({ tnum: 1 })
                    }
                }
            }
        }
    }
}
