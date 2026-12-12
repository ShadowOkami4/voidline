import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// A large clock with the date, and the clocks for other places from
// Settings > Date & time underneath. Variants (options.style): "classic",
// "stacked" (hours over minutes, large) and "analog" (a dial with hands).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["stacked", "analog"].includes(options.style) ? options.style : "classic"

    implicitWidth: look === "classic" ? 300 : (look === "stacked" ? stacked.implicitWidth : analog.implicitWidth)
    implicitHeight: look === "classic" ? column.implicitHeight : (look === "stacked" ? stacked.implicitHeight : analog.implicitHeight)

    SystemClock { id: clock; precision: root.options.seconds ? SystemClock.Seconds : SystemClock.Minutes }
    readonly property var zones: root.options.zones !== false ? Config.worldClocks : []

    ColumnLayout {
        id: column
        visible: root.look === "classic"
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
            color: root.pal.accent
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

    // ---- stacked: hours over minutes ------------------------------------------
    RowLayout {
        id: stacked
        visible: root.look === "stacked"
        spacing: 18
        ColumnLayout {
            spacing: -26
            Label {
                text: Qt.formatDateTime(clock.date, Config.clock24h ? "HH" : "hh")
                font.pixelSize: 96
                font.weight: Font.Black
                font.letterSpacing: -4
                font.features: ({ tnum: 1 })
                color: root.pal.accent
            }
            Label {
                text: Qt.formatDateTime(clock.date, "mm")
                font.pixelSize: 96
                font.weight: Font.Black
                font.letterSpacing: -4
                font.features: ({ tnum: 1 })
            }
        }
        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Label {
                visible: root.options.seconds === true
                text: Qt.formatDateTime(clock.date, "ss")
                font.pixelSize: Theme.textHeadline
                font.weight: Font.Black
                font.features: ({ tnum: 1 })
                color: Theme.tertiary
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, "dddd")
                font.pixelSize: Theme.textTitle
                font.weight: Font.Bold
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, Lang.t("d MMMM"))
                color: Theme.inkMuted
            }
            Label {
                visible: !Config.clock24h
                text: Qt.formatDateTime(clock.date, "AP")
                color: Theme.inkMuted
                font.weight: Font.Bold
            }
        }
    }

    // ---- analog: a dial with hands --------------------------------------------
    RowLayout {
        id: analog
        visible: root.look === "analog"
        spacing: 20
        Item {
            id: dial
            implicitWidth: 150
            implicitHeight: 150
            readonly property real h: clock.date.getHours() % 12 + clock.date.getMinutes() / 60
            readonly property real m: clock.date.getMinutes() + clock.date.getSeconds() / 60
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: Theme.alpha(Theme.ink, 0.05)
                border.width: 2
                border.color: Theme.alpha(Theme.ink, 0.1)
            }
            Repeater {
                model: 12
                Rectangle {
                    required property int index
                    readonly property bool major: index % 3 === 0
                    x: dial.width / 2 - width / 2
                    y: 8
                    width: major ? 4 : 2
                    height: major ? 12 : 7
                    radius: width / 2
                    color: major ? Theme.ink : Theme.inkMuted
                    transform: Rotation { origin.x: width / 2; origin.y: dial.height / 2 - 8; angle: index * 30 }
                }
            }
            Rectangle {
                x: dial.width / 2 - width / 2; y: dial.height / 2 - 40
                width: 6; height: 48; radius: 3; color: Theme.ink; antialiasing: true
                transform: Rotation { origin.x: 3; origin.y: 40; angle: dial.h * 30 }
            }
            Rectangle {
                x: dial.width / 2 - width / 2; y: dial.height / 2 - 58
                width: 4; height: 66; radius: 2; color: root.pal.accent; antialiasing: true
                transform: Rotation { origin.x: 2; origin.y: 58; angle: dial.m * 6 }
            }
            Rectangle {
                visible: root.options.seconds === true
                x: dial.width / 2 - width / 2; y: dial.height / 2 - 62
                width: 2; height: 74; radius: 1; color: Theme.tertiary; antialiasing: true
                transform: Rotation { origin.x: 1; origin.y: 62; angle: clock.date.getSeconds() * 6 }
            }
            Rectangle { anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: root.pal.accent }
        }
        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Label {
                text: Qt.formatDateTime(clock.date, Config.clock24h ? "HH:mm" : "h:mm AP")
                font.pixelSize: Theme.textHeadline
                font.weight: Font.Black
                font.features: ({ tnum: 1 })
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, "dddd")
                font.weight: Font.Bold
                color: root.pal.accent
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, Lang.t("d MMMM"))
                color: Theme.inkMuted
            }
        }
    }
}
