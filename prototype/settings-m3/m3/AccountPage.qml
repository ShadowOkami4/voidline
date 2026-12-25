import Quickshell
import QtQuick
import qs.widgets

// Konto & Zeit: user, password and keyring, language and region, date,
// time and time zone, world clock and alarms — four pages before. The
// person is the hero, a live clock card sits beside them. Name, time zone
// and languages are this PC's; changes are simulated. No password or
// keyring content is ever read.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    readonly property string user: Quickshell.env("USER") || "du"
    property bool h24: true
    property bool secs: false
    property bool autoTime: true
    property var now: new Date()
    Timer { interval: 1000; running: page.visible; repeat: true; onTriggered: page.now = new Date() }
    readonly property var world: [{ c: "Tokio", off: 8 }, { c: "New York", off: -6 }, { c: "London", off: -1 }]

    Column {
        width: parent.width
        spacing: 32

        Grid {
            id: top
            width: parent.width
            columns: page.wide ? 2 : 1
            spacing: 16
            readonly property real colW: page.wide ? (width - spacing) / 2 : width

            Card {
                width: top.colW; height: 232
                variant: "primary"; radius: Md.cornerXXL
                Blob { id: av; x: 28; y: 28; size: 96; lobes: 9; fill: Md.primary
                    Txt { anchors.centerIn: parent; role: "displaySmall"; emphasized: true; text: page.user.charAt(0).toUpperCase(); color: Md.primaryInk } }
                Column {
                    anchors { left: av.right; leftMargin: 20; verticalCenter: av.verticalCenter }
                    Txt { role: "headlineMedium"; emphasized: true; text: page.user; color: Md.primaryContainerInk }
                    Txt { role: "bodyMedium"; text: "Administrator · dieser PC"; color: Md.primaryContainerInk; opacity: 0.85 }
                }
                Row {
                    x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 24
                    spacing: 8
                    Button { variant: "filled"; icon: "password"; text: "Passwort ändern"; onClicked: page.Window.window.snack("Würde ein Terminal öffnen, das nach altem und neuem Passwort fragt") }
                    Button { variant: "tonal"; icon: "add_a_photo"; text: "Bild" }
                }
            }

            Card {
                width: top.colW; height: 232
                variant: "secondary"; radius: Md.cornerXXL
                Column {
                    x: 28; y: 24
                    Txt { role: "labelLarge"; text: "Europa/Berlin · " + (page.autoTime ? "mit Internetzeit abgeglichen" : "von Hand"); color: Md.secondaryContainerInk }
                    Txt { role: "displayLarge"; emphasized: true; color: Md.secondaryContainerInk
                        text: Qt.formatTime(page.now, page.h24 ? (page.secs ? "HH:mm:ss" : "HH:mm") : (page.secs ? "h:mm:ss AP" : "h:mm AP")) }
                    Txt { role: "titleMedium"; color: Md.secondaryContainerInk; text: page.now.toLocaleDateString(Qt.locale("de_DE"), "dddd, d. MMMM yyyy") }
                }
                Row {
                    x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
                    spacing: 8
                    Repeater {
                        model: page.world
                        Rectangle {
                            required property var modelData
                            width: wc.implicitWidth + 24; height: 44; radius: Md.cornerM
                            color: Md.alpha(Md.secondaryContainerInk, 0.1)
                            Column { id: wc; anchors.centerIn: parent
                                Txt { role: "labelSmall"; text: modelData.c; color: Md.secondaryContainerInk; opacity: 0.8 }
                                Txt { role: "labelLarge"; emphasized: true; color: Md.secondaryContainerInk
                                    text: Qt.formatTime(new Date(page.now.getTime() + modelData.off * 3600000), page.h24 ? "HH:mm" : "h:mm AP") } }
                        }
                    }
                }
            }
        }

        Grid {
            id: g
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 32
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            Column {
                width: g.colW
                spacing: 8
                Section { title: "Sprache und Region" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "translate"; accent: 0; lobes: 8; headline: "Sprache von Voidline"; value: "Deutsch"; chevron: true }
                    ListItem { icon: "language"; accent: 2; lobes: 5; headline: "Sprache des Systems"; supporting: "Apps ohne eigene Wahl"; value: "English (US)"; chevron: true }
                    ListItem { icon: "keyboard"; accent: 4; lobes: 4; headline: "Tastatur"; value: "Deutsch"; chevron: true; onClicked: Proto.page = "input" }
                    ListItem { icon: "euro"; accent: 1; lobes: 9; headline: "Formate"; supporting: "17.12.2026 · 1.234,56 € · Montag zuerst"; chevron: true }
                }
                Section { title: "Sicherheit" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "key"; accent: 3; lobes: 8; headline: "Gespeicherte Passwörter"; supporting: "Schlüsselbund für Browser und Apps"; chevron: true }
                    ListItem { icon: "lock"; accent: 5; lobes: 5; headline: "Sperren und Anmelden"; supporting: "Unter Energie & Sperre"; chevron: true; onClicked: Proto.page = "power" }
                }
            }

            Column {
                width: g.colW
                spacing: 8
                Section { title: "Datum und Uhrzeit" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "sync"; accent: 0; lobes: 9; headline: "Uhrzeit automatisch"; supporting: "Mit der Internetzeit abgleichen"; toggle: true; checked: page.autoTime; onClicked: page.autoTime = !page.autoTime }
                    ListItem { icon: "public"; accent: 2; lobes: 4; headline: "Zeitzone"; value: "Europa/Berlin"; chevron: true }
                    ListItem { icon: "schedule"; accent: 4; lobes: 8; headline: "24-Stunden-Uhr"; supporting: page.h24 ? "19:30" : "7:30 PM"; toggle: true; checked: page.h24; onClicked: page.h24 = !page.h24 }
                    ListItem { icon: "timer"; accent: 1; lobes: 5; headline: "Sekunden in der Leiste"; toggle: true; checked: page.secs; onClicked: page.secs = !page.secs }
                }
                Section { title: "Kalender, Wetter, Wecker" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "calendar_month"; accent: 3; lobes: 0; headline: "Kalender"; supporting: "Keiner verbunden"; trailing: Component { Button { variant: "tonal"; text: "Verbinden" } } }
                    ListItem { icon: "partly_cloudy_day"; accent: 5; lobes: 9; headline: "Wetter für"; value: "Automatisch"; chevron: true }
                    ListItem { icon: "alarm"; accent: 0; lobes: 4; headline: "Wecker"; supporting: "Keiner gestellt"; chevron: true }
                    ListItem { icon: "travel_explore"; accent: 2; lobes: 8; headline: "Weltuhr"; supporting: "Tokio, New York, London"; chevron: true }
                }
            }
        }
    }
}
