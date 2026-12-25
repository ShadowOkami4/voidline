import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// layout: "split" (time | date on one line, Voidline),
//         "stacked" (time over date, right aligned, Windows),
//         "inline" (date and time on one line, macOS)
// Coloured as the bar is (Md.barPal), so a tinted or accent bar keeps contrast.
Item {
    id: root

    property string layout: "split"
    readonly property string timeText: Qt.formatDateTime(clock.date, Config.clock24h ? (Config.clockSeconds ? "HH:mm:ss" : "HH:mm") : (Config.clockSeconds ? "h:mm:ss AP" : "h:mm AP"))

    implicitWidth: loader.implicitWidth
    implicitHeight: loader.implicitHeight

    Accessible.role: Accessible.Button
    Accessible.name: timeText + ", " + Qt.formatDate(clock.date, Qt.locale().dateFormat(Locale.LongFormat))
    Accessible.onPressAction: Shell.toggle("calendar", null)

    // Opens the calendar.
    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: Shell.toggle("calendar", null)
    }

    SystemClock { id: clock; precision: Config.clockSeconds ? SystemClock.Seconds : SystemClock.Minutes }

    Loader {
        id: loader
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: root.layout === "split" ? split : (root.layout === "stacked" ? stacked : inline)
    }

    readonly property var pal: M3.Md.barPal

    Component {
        id: split
        Row {
            spacing: 8
            M3.Txt {
                anchors.verticalCenter: parent.verticalCenter
                role: "titleSmall"; emphasized: true
                text: root.timeText
                color: root.pal.ink
            }
            Rectangle { width: 1.5; height: 16; color: root.pal.line; anchors.verticalCenter: parent.verticalCenter }
            M3.Txt {
                anchors.verticalCenter: parent.verticalCenter
                role: "labelLarge"
                text: Lang.date(clock.date, Lang.t("ddd dd.MM."))
                color: root.pal.inkVar
            }
        }
    }

    Component {
        id: stacked
        Column {
            rightPadding: 4; leftPadding: 4
            M3.Txt {
                anchors.right: parent.right; anchors.rightMargin: 4
                role: "labelLarge"; emphasized: true
                text: root.timeText
                color: root.pal.ink
            }
            M3.Txt {
                anchors.right: parent.right; anchors.rightMargin: 4
                role: "labelMedium"
                text: Qt.formatDateTime(clock.date, "dd.MM.yyyy")
                color: root.pal.inkVar
            }
        }
    }

    Component {
        id: inline
        M3.Txt {
            role: "labelLarge"
            text: Lang.date(clock.date, Lang.t("ddd d. MMM")) + "  " + root.timeText
            color: root.pal.ink
        }
    }
}
