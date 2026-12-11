import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The weather now and for the next days, for the town set in
// Settings > Date & time (open-meteo.com).
Item {
    id: root
    property var options: ({})

    implicitWidth: 300
    implicitHeight: column.implicitHeight

    ColumnLayout {
        id: column
        width: parent.width
        spacing: 12

        // No town yet, or no answer.
        RowLayout {
            visible: !Weather.ready
            Layout.fillWidth: true
            spacing: 12
            MIcon { icon: "partly_cloudy_day"; size: 30; color: Theme.inkMuted }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.inkMuted
                text: !Weather.wanted ? Lang.t("Type your town in Settings > Date & time.") : (Weather.problem || Lang.t("Getting the weather…"))
            }
            IconBtn {
                visible: !Weather.wanted
                icon: "settings"
                size: 40
                tonal: true
                label: Lang.t("Date & time")
                onClicked: Shell.openSettings("datetime")
            }
        }

        RowLayout {
            visible: Weather.ready
            Layout.fillWidth: true
            spacing: 14
            MIcon { icon: Weather.icon(Weather.code); filled: true; size: 46; color: Theme.primary }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { text: Weather.temperature + "°"; font.pixelSize: Theme.textDisplay - 8; font.weight: Font.Black; font.letterSpacing: -1 }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: Weather.words(Weather.code) + ", " + Weather.where
                    font.pixelSize: Theme.textLabel
                    color: Theme.inkMuted
                }
            }
        }

        // The next days.
        RowLayout {
            visible: Weather.ready && root.options.forecast !== false && Weather.days.length > 1
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Weather.days.slice(1)
                Rectangle {
                    id: day
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: dayColumn.implicitHeight + 16
                    radius: Theme.cornerL
                    color: Theme.alpha(Theme.ink, 0.06)
                    ColumnLayout {
                        id: dayColumn
                        anchors.centerIn: parent
                        spacing: 2
                        Label { Layout.alignment: Qt.AlignHCenter; text: day.modelData.day; font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                        MIcon { Layout.alignment: Qt.AlignHCenter; icon: Weather.icon(day.modelData.code); size: 22; color: Theme.ink }
                        Label { Layout.alignment: Qt.AlignHCenter; text: day.modelData.max + "° " + day.modelData.min + "°"; font.pixelSize: Theme.textLabel; font.weight: Font.DemiBold }
                    }
                }
            }
        }
    }
}
