import QtQuick
import qs.widgets

// Geräte: everything you plug in or pair, on one page (Bluetooth, phone,
// printers and scanners, drawing tablet, Stream Deck, drives). On top what
// is connected now as large tiles; below one section per kind. Kinds that
// are not connected shrink to a single row. Names are this PC's; pairing,
// printing and ejecting are simulated.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property bool bt: true
    property bool scanning: true
    property var ejected: []
    readonly property var now: [
        { name: "ULT WEAR", kind: "Kopfhörer · Bluetooth", icon: "headphones", pct: 40, accent: 0 },
        { name: "G502 X PLUS", kind: "Maus · Funk", icon: "mouse", pct: 3, accent: 5 },
        { name: "PCM2900C", kind: "Lautsprecher · USB", icon: "speaker", pct: -1, accent: 2 },
        { name: "Handy", kind: "In der Nähe · nicht gekoppelt", icon: "smartphone", pct: -1, accent: 3 }
    ]
    readonly property var drives: [
        { name: "System", path: "/", used: 69, size: 147, icon: "hard_drive", fixed: true },
        { name: "Spiele", path: "/mnt/games", used: 863, size: 932, icon: "sports_esports", fixed: true },
        { name: "Dokumente", path: "/mnt/voidline/dokumente", used: 885, size: 3700, icon: "folder", fixed: true }
    ]
    function gb(v) { return v >= 1000 ? (v / 1000).toFixed(1).replace(".", ",") + " TB" : v + " GB" }

    Column {
        width: parent.width
        spacing: 32

        // ---- connected now ----
        Column {
            width: parent.width
            spacing: 12
            Item {
                width: parent.width; height: 48
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineSmall"; text: "Jetzt verbunden" }
                Button { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; size: "medium"; icon: "add"; text: "Gerät hinzufügen"
                    onClicked: page.Window.window.snack("Würde nach Bluetooth-Geräten, Handys und Druckern suchen") }
            }
            Grid {
                id: tiles
                width: parent.width
                columns: page.wide ? 4 : 2
                spacing: 12
                Repeater {
                    model: page.now
                    Interactive {
                        id: t
                        required property var modelData
                        required property int index
                        readonly property bool low: modelData.pct >= 0 && modelData.pct <= 15
                        width: (tiles.width - tiles.spacing * (tiles.columns - 1)) / tiles.columns
                        height: 176
                        restRadius: index === 0 ? Md.cornerXXL : Md.cornerXL
                        pressedRadius: Md.cornerL
                        color: index === 0 ? Md.primaryContainer : low ? Md.errorContainer : Md.surfaceContainer
                        ink: index === 0 ? Md.primaryContainerInk : low ? Md.errorContainerInk : Md.surfaceInk
                        Blob { x: 20; y: 20; size: 52; lobes: [9, 8, 5, 4][t.index]
                            fill: t.index === 0 ? Md.primary : t.low ? Md.error : Md.accent(t.modelData.accent)
                            Icon { anchors.centerIn: parent; size: 26; name: t.modelData.icon; filled: true; color: t.index === 0 ? Md.primaryInk : t.low ? Md.errorInk : Md.accentInk(t.modelData.accent) } }
                        // battery as a ring-less number in the corner
                        Txt { visible: t.modelData.pct >= 0; anchors { right: parent.right; top: parent.top; margins: 20 } role: "titleLarge"; emphasized: true; text: t.modelData.pct + " %"; color: t.ink }
                        Button { visible: t.modelData.pct < 0 && t.index === 3; anchors { right: parent.right; top: parent.top; margins: 16 } variant: "tonal"; text: "Koppeln"
                            onClicked: page.Window.window.snack("Würde einen Code auf dem Handy anzeigen") }
                        Column {
                            x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 18
                            width: parent.width - 40
                            Txt { role: "titleMedium"; emphasized: true; text: t.modelData.name; color: t.ink }
                            Txt { role: "bodySmall"; text: t.low ? "Fast leer – bald laden" : t.modelData.kind; color: t.ink; opacity: 0.8 }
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

            // ---- Bluetooth ----
            Column {
                width: g.colW
                spacing: 8
                Section {
                    title: "Bluetooth"
                    Switch { checked: page.bt; onToggled: page.bt = !page.bt }
                }
                ListGroup {
                    width: parent.width
                    visible: page.bt
                    ListItem { icon: "headphones"; accent: 0; lobes: 9; headline: "ULT WEAR"; supporting: "Verbunden · 40 % · Hohe Qualität"; chevron: true }
                }
                Rectangle {
                    visible: page.bt
                    width: parent.width; height: 64
                    radius: Md.cornerL
                    color: Md.surfaceContainerLow
                    border.width: 1; border.color: Md.outlineVariant
                    Row {
                        x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        // scanning: three dots that breathe
                        Row {
                            spacing: 4; anchors.verticalCenter: parent.verticalCenter
                            Repeater { model: 3
                                Rectangle { required property int index; width: 8; height: 8; radius: 4; color: Md.primary
                                    SequentialAnimation on opacity { running: page.scanning; loops: Animation.Infinite
                                        PauseAnimation { duration: index * 160 } NumberAnimation { to: 0.2; duration: 420 } NumberAnimation { to: 1; duration: 420 } } } }
                        }
                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyMedium"; color: Md.surfaceVariantInk; text: "Sucht in der Nähe – Kopfhörer in den Kopplungsmodus versetzen" }
                    }
                }
            }

            // ---- phone ----
            Column {
                width: g.colW
                spacing: 8
                Section { title: "Handy" }
                Rectangle {
                    width: parent.width; height: ph.height + 40
                    radius: Md.cornerXL
                    color: Md.surfaceContainer
                    Column {
                        id: ph
                        x: 20; y: 20; width: parent.width - 40
                        spacing: 12
                        Row {
                            spacing: 12
                            Blob { size: 48; lobes: 5; fill: Md.tertiaryContainer
                                Icon { anchors.centerIn: parent; name: "smartphone"; filled: true; color: Md.tertiaryContainerInk } }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Txt { role: "titleMedium"; text: "Ein Handy ist in der Nähe" }
                                Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: "Über KDE Connect im selben WLAN" }
                            }
                        }
                        Txt { role: "labelLarge"; color: Md.surfaceVariantInk; text: "Nach dem Koppeln kann dein Handy:" }
                        Flow {
                            width: parent.width; spacing: 8
                            Repeater {
                                model: [{ i: "notifications", t: "Benachrichtigungen zeigen" }, { i: "content_paste", t: "Zwischenablage teilen" }, { i: "upload_file", t: "Dateien senden" },
                                        { i: "ring_volume", t: "Klingeln lassen" }, { i: "battery_5_bar", t: "Akku zeigen" }, { i: "sms", t: "SMS beantworten" }]
                                Chip { required property var modelData; icon: modelData.i; text: modelData.t; selected: true }
                            }
                        }
                    }
                }
            }

            // ---- drives ----
            Column {
                width: g.colW
                spacing: 8
                Section { title: "Laufwerke" }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: page.drives
                        Rectangle {
                            id: dr
                            required property var modelData
                            required property int index
                            readonly property real share: modelData.used / modelData.size
                            readonly property bool full: share > 0.9
                            width: parent.width; height: 84
                            topLeftRadius: index === 0 ? Md.cornerL : Md.cornerXS; topRightRadius: topLeftRadius
                            bottomLeftRadius: index === page.drives.length - 1 ? Md.cornerL : Md.cornerXS; bottomRightRadius: bottomLeftRadius
                            color: Md.surfaceContainer
                            Blob { x: 16; y: 16; size: 40; lobes: [4, 8, 5][dr.index]; fill: dr.full ? Md.errorContainer : Md.accent(dr.index + 2)
                                Icon { anchors.centerIn: parent; name: dr.modelData.icon; size: 20; filled: true; color: dr.full ? Md.errorContainerInk : Md.accentInk(dr.index + 2) } }
                            Txt { x: 72; y: 14; role: "bodyLarge"; text: dr.modelData.name }
                            Txt { anchors { right: parent.right; rightMargin: 16 } y: 14; role: "labelLarge"; color: dr.full ? Md.error : Md.surfaceVariantInk
                                text: page.gb(dr.modelData.size - dr.modelData.used) + " frei" + (dr.full ? " · fast voll" : "") }
                            Item {
                                x: 72; y: 46; width: parent.width - 88; height: 10
                                Rectangle { width: parent.width * dr.share; height: 10; radius: 5; color: dr.full ? Md.error : Md.primary }
                                Rectangle { x: parent.width * dr.share + 3; width: parent.width - x; height: 10; radius: 5; color: Md.surfaceContainerHighest }
                            }
                            Txt { x: 72; y: 60; role: "labelSmall"; color: Md.surfaceVariantInk; text: page.gb(dr.modelData.used) + " von " + page.gb(dr.modelData.size) + " · " + dr.modelData.path }
                        }
                    }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "usb"; accent: 1; lobes: 9; headline: "USB-Sticks automatisch öffnen"; supporting: "Zeigt den Inhalt, sobald einer steckt"; toggle: true; checked: true }
                }
            }

            // ---- the rest, small until connected ----
            Column {
                width: g.colW
                spacing: 8
                Section { title: "Drucken, Zeichnen, Steuern" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "print"; accent: 4; lobes: 8; headline: "Drucker und Scanner"; supporting: "Keine eingerichtet"; trailing: Component { Button { variant: "tonal"; text: "Hinzufügen" } } }
                    ListItem { icon: "stylus"; accent: 2; lobes: 5; headline: "Zeichentablett"; supporting: "Gaomon PD1561 · Stiftdisplay · OpenTabletDriver"; chevron: true; onClicked: Proto.page = "tablet" }
                    ListItem { icon: "grid_view"; accent: 0; lobes: 4; headline: "Stream Deck"; supporting: "Stream Deck MK.2 · 15 Tasten · StreamController"; chevron: true; onClicked: Proto.page = "streamdeck" }
                    ListItem { icon: "keyboard"; accent: 3; lobes: 9; headline: "Tastatur und Maus"; supporting: "Layout, Zeiger, Tastenkürzel"; chevron: true; onClicked: Proto.page = "input" }
                }
                Txt { x: 16; width: parent.width - 32; wrapMode: Text.WordWrap; role: "bodySmall"; color: Md.surfaceVariantInk
                    text: "Tablett und Stream Deck haben je eine eigene Seite mit allen Einstellungen." }
            }
        }
    }
}
