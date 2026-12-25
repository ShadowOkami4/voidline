import QtQuick

// Displays: supporting-pane layout. The arrangement editor is the primary
// pane; the chosen monitor's settings are the supporting pane beside it
// (wide) or below it (narrow). Apply is simulated: a dialog asks to keep
// the layout and restores the old one after 15 seconds without an answer.
Scroller {
    id: page
    maxWidth: 1600
    readonly property bool wide: bodyWidth >= 900
    readonly property alias arranger: arr
    readonly property var mon: Proto.monitors[Proto.selected]
    property int countdown: 0
    property var before: null

    Column {
        width: parent.width
        spacing: 16

        // Which monitor: filter chips, also the keyboard way to pick one.
        Flow {
            width: parent.width
            spacing: 8
            Repeater {
                model: Proto.monitors
                Chip {
                    required property var modelData
                    required property int index
                    text: (index + 1) + "  " + modelData.name
                    icon: modelData.turn ? "crop_portrait" : "crop_landscape"
                    selected: Proto.selected === index
                    onClicked: Proto.selected = index
                }
            }
        }

        Grid {
            id: split
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24
            rowSpacing: 24
            readonly property real side: page.wide ? 360 : width
            readonly property real main: page.wide ? width - side - columnSpacing : width

            Arranger {
                id: arr
                width: split.main
                height: page.wide ? Math.max(480, page.height - 140) : 440
            }

            Column {
                width: split.side
                spacing: 24

                Row {
                    spacing: 16
                    Rectangle {
                        width: 56; height: 56; radius: Md.cornerL
                        color: Md.primary
                        Txt { anchors.centerIn: parent; role: "headlineSmall"; emphasized: true; text: Proto.selected + 1; color: Md.primaryInk }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "headlineSmall"; text: page.mon.name }
                        Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; text: page.mon.model + " · " + page.mon.hz + " Hz" }
                    }
                }
                Section {
                    title: "Ausrichtung"
                    Segmented {
                        width: parent.width; fill: true
                        options: [{ id: 0, label: "Quer", icon: "crop_landscape" }, { id: 90, label: "Hochkant", icon: "crop_portrait" }]
                        value: page.mon.turn
                        onPicked: id => { Proto.update(Proto.selected, { turn: id }); arr.place(Proto.selected, page.mon.x, page.mon.y) }
                    }
                }
                Section {
                    title: "Skalierung"
                    Segmented {
                        width: parent.width; fill: true
                        options: [1, 1.25, 1.5, 2].map(v => ({ id: v, label: Math.round(v * 100) + " %" }))
                        value: page.mon.scale
                        onPicked: id => { Proto.update(Proto.selected, { scale: id }); arr.place(Proto.selected, page.mon.x, page.mon.y) }
                    }
                }
                Section {
                    title: "An der Kante des Nachbarn ausrichten"
                    Row {
                        spacing: 8
                        Button { variant: "outlined"; icon: "vertical_align_top"; text: "Anfang"; onClicked: arr.align("start") }
                        Button { variant: "outlined"; icon: "vertical_align_center"; text: "Mitte"; onClicked: arr.align("middle") }
                        Button { variant: "outlined"; icon: "vertical_align_bottom"; text: "Ende"; onClicked: arr.align("end") }
                    }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "star"; accent: 3; lobes: 8; headline: "Hauptbildschirm"; supporting: "Leiste und neue Fenster"; toggle: true; checked: page.mon.primary
                        onClicked: { if (page.mon.primary) return; Proto.monitors = Proto.monitors.map((m, i) => Object.assign({}, m, { primary: i === Proto.selected })); arr.normalise() } }
                    ListItem { icon: "aspect_ratio"; accent: 1; lobes: 4; headline: "Auflösung"; value: page.mon.w + " × " + page.mon.h; chevron: true }
                    ListItem { icon: "speed"; accent: 2; lobes: 5; headline: "Bildwiederholrate"; value: page.mon.hz + " Hz"; chevron: true }
                }
            }
        }
        Item { width: 1; height: 72 }
    }

    // Apply (simulated): an extended FAB while there are changes.
    Row {
        parent: page
        z: 20
        anchors.right: parent.right; anchors.rightMargin: 24
        y: Proto.dirty ? page.height - height - 24 : page.height + 24
        Behavior on y { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Proto.dirty ? Md.emphasizedDecelerate : Md.emphasizedAccelerate } }
        spacing: 12
        Button { size: "medium"; variant: "tonal"; icon: "undo"; text: "Verwerfen"; onClicked: Proto.monitors = JSON.parse(JSON.stringify(Proto.applied)) }
        Interactive {
            width: fabRow.implicitWidth + 40; height: 56
            restRadius: Md.cornerL; pressedRadius: Md.cornerM
            color: Md.primaryContainer
            ink: Md.primaryContainerInk
            onClicked: {
                page.before = JSON.parse(JSON.stringify(Proto.applied))
                Proto.applied = JSON.parse(JSON.stringify(Proto.monitors))
                page.countdown = 15; tick.start()
            }
            Rectangle { z: -1; anchors.fill: parent; anchors.topMargin: 3; anchors.bottomMargin: -3; radius: parent.radius; color: Md.alpha(Md.scrim, 0.25) }
            Row { id: fabRow; anchors.centerIn: parent; spacing: 12
                Icon { name: "check"; color: Md.primaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                Txt { role: "titleMedium"; text: "Anwenden"; color: Md.primaryContainerInk; anchors.verticalCenter: parent.verticalCenter } }
        }
    }
    Dialog {
        parent: page.Window.window ? page.Window.window.contentItem : page
        open: page.countdown > 0
        icon: "desktop_windows"
        title: "Anordnung behalten?"
        text: "Die neue Anordnung ist angewendet. Ohne Antwort geht sie in " + page.countdown + " Sekunden zurück."
        Button { variant: "text"; text: "Zurücksetzen"; onClicked: page.revert() }
        Button { variant: "text"; text: "Behalten"; onClicked: { tick.stop(); page.countdown = 0; page.Window.window.snack("Anordnung gespeichert") } }
    }
    function revert() { tick.stop(); page.countdown = 0; Proto.monitors = page.before; Proto.applied = JSON.parse(JSON.stringify(page.before)); page.Window.window.snack("Alte Anordnung wiederhergestellt") }
    Timer { id: tick; interval: 1000; repeat: true; onTriggered: if (--page.countdown <= 0) page.revert() }

    component Section: Column {
        property string title
        default property alias content: box.data
        width: parent.width
        spacing: 8
        Txt { x: 4; role: "titleSmall"; text: parent.title; color: Md.primary }
        Item { id: box; width: parent.width; height: childrenRect.height }
    }
}
