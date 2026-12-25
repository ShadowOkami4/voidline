import QtQuick
import qs.widgets

// Benachrichtigungen. "Bitte nicht stören" is the hero with its three ways
// (now, for a while, at night); beside it a live popup that shows how long
// and where popups stay. Below: per app. Simulated.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property string dnd: "off"            // off | 1h | morning
    property bool night: true
    property int secs: 5
    property bool urgent: true
    property bool showing: true
    property var apps: [
        { n: "Discord", i: "forum", on: true, s: "Popups und Ton" },
        { n: "Steam", i: "sports_esports", on: true, s: "Nur Popups" },
        { n: "Firefox", i: "language", on: false, s: "Aus" },
        { n: "Handy", i: "smartphone", on: true, s: "Popups, im Spiel still" },
        { n: "System", i: "settings", on: true, s: "Updates, Laufwerke, Akkus" }
    ]
    Timer { id: hide; interval: page.secs * 1000; onTriggered: page.showing = false }
    Timer { interval: page.secs * 1000 + 1200; running: page.visible; repeat: true; onTriggered: { page.showing = true; hide.restart() } }

    Column {
        width: parent.width
        spacing: 32

        Hero {
            width: parent.width
            variant: page.dnd === "off" ? "primary" : "tertiary"
            icon: page.dnd === "off" ? "notifications_active" : "do_not_disturb_on"
            label: "Bitte nicht stören"
            big: page.dnd === "off" ? "Popups an" : page.dnd === "1h" ? "Still bis 19:42" : "Still bis morgen 7:00"
            text: page.night ? "Nachts von 22:00 bis 7:00 von selbst still. Dringendes kommt " + (page.urgent ? "trotzdem durch." : "auch nicht durch.") : "Nachts nicht von selbst still."
            sideWidth: 0.5
            slotHeight: 150
            Item {
                anchors.fill: parent
                // live popup preview
                Rectangle {
                    id: pop
                    width: Math.min(parent.width, 360); height: 84
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: page.showing && page.dnd === "off" ? 0 : -20
                    opacity: page.showing && page.dnd === "off" ? 1 : 0
                    Behavior on y { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate } }
                    Behavior on opacity { NumberAnimation { duration: Md.medium2 } }
                    radius: Md.cornerL
                    color: Md.surfaceContainerHigh
                    Blob { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 40; lobes: 8; fill: Md.secondaryContainer
                        Icon { anchors.centerIn: parent; name: "forum"; size: 20; filled: true; color: Md.secondaryContainerInk } }
                    Column {
                        x: 66; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 80
                        Txt { role: "titleSmall"; text: "Discord" }
                        Txt { width: parent.width; role: "bodySmall"; color: Md.surfaceVariantInk; text: "Lust auf eine Runde THE FINALS?"; elide: Text.ElideRight }
                    }
                    Rectangle {   // time left
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 10 }
                        height: 3; radius: 1.5; color: Md.surfaceContainerHighest
                        Rectangle { id: bar; height: 3; radius: 1.5; color: Md.primary; width: parent.width
                            NumberAnimation on width { id: drain; running: page.showing; from: bar.parent.width; to: 0; duration: page.secs * 1000 } }
                    }
                }
                Segmented {
                    anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
                    value: page.dnd; onPicked: id => page.dnd = id
                    options: [{ id: "off", label: "Aus" }, { id: "1h", label: "1 Stunde" }, { id: "morning", label: "Bis morgen" }]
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
                Section { title: "Popups" }
                Rectangle {
                    width: parent.width; height: 112
                    radius: Md.cornerXL; color: Md.surfaceContainer
                    Txt { x: 20; y: 16; role: "labelLarge"; text: "Wie lange sie bleiben" }
                    Segmented { x: 20; y: 52; width: parent.width - 40; fill: true; value: page.secs; onPicked: id => { page.secs = id; page.showing = true; hide.restart() }
                        options: [3, 5, 8, 15].map(s => ({ id: s, label: s + " s" })) }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "bedtime"; accent: 4; lobes: 5; headline: "Nachts still"; supporting: "22:00 bis 7:00, jeden Tag"; toggle: true; checked: page.night; onClicked: page.night = !page.night }
                    ListItem { icon: "priority_high"; accent: 5; lobes: 9; headline: "Dringendes immer zeigen"; supporting: "Bleibt, bis du es wegklickst"; toggle: true; checked: page.urgent; onClicked: page.urgent = !page.urgent }
                    ListItem { icon: "sports_esports"; accent: 3; lobes: 4; headline: "Im Spiel still"; supporting: "Solange der Spielmodus an ist"; toggle: true; checked: true }
                    ListItem { icon: "lock"; accent: 0; lobes: 8; headline: "Im Sperrbildschirm"; value: "Nur Anzahl"; chevron: true }
                }
                Button { variant: "tonal"; icon: "send"; text: "Test-Benachrichtigung"; onClicked: { page.dnd = "off"; page.showing = true; hide.restart() } }
            }

            Column {
                width: g.colW
                spacing: 8
                Section { title: "Nach App" }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: page.apps
                        ListItem {
                            required property var modelData
                            required property int index
                            first: index === 0; last: index === page.apps.length - 1
                            icon: modelData.i; accent: index; lobes: [8, 4, 9, 5, 0][index]
                            headline: modelData.n; supporting: modelData.on ? modelData.s : "Aus – landet nur in der Liste"
                            toggle: true; checked: modelData.on
                            onClicked: { const a = page.apps.slice(); a[index] = Object.assign({}, modelData, { on: !modelData.on }); page.apps = a }
                        }
                    }
                }
            }
        }
    }
}
