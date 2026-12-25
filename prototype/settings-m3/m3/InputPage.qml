import QtQuick
import qs.widgets

// Tastatur & Maus: the keyboard layout, pointer and touchpad (from the
// window manager page) and every keyboard shortcut (its own page before).
// Shortcuts are shown as key caps; a click would wait for new keys.
// Simulated.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property real speed: 0.5
    property bool natural: false
    property string filter: ""
    property string waiting: ""
    readonly property var binds: [
        { g: "Apps und Panels", items: [["Apps öffnen", ["Super"]], ["Schnelleinstellungen", ["Super", "A"]], ["Einstellungen", ["Super", "I"]], ["Terminal", ["Super", "Enter"]]] },
        { g: "Fenster", items: [["Schließen", ["Super", "Q"]], ["Vollbild", ["Super", "F"]], ["Minimieren", ["Super", "M"]], ["Spiel zurück ins Vollbild", ["Super", "⇧", "F11"]]] },
        { g: "Bildschirm", items: [["Sperren", ["Super", "L"]], ["Bildschirmfoto", ["Druck"]], ["Ausschnitt", ["Super", "⇧", "S"]], ["Style wechseln", ["Super", "⇧", "T"]]] }
    ]

    Column {
        width: parent.width
        spacing: 32

        Hero {
            width: parent.width
            icon: "keyboard"
            label: "Tastatur"
            big: "Deutsch"
            text: "QWERTZ · Super + Leertaste wechselt das Layout"
            sideWidth: 0.5
            slotHeight: 120
            // a small keyboard row that lights the keys of the layout
            Column {
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: ["QWERTZUIOPÜ", "ASDFGHJKLÖÄ", "YXCVBNM"]
                    Row {
                        required property string modelData
                        required property int index
                        x: index * 14
                        spacing: 6
                        Repeater {
                            model: modelData.split("")
                            Rectangle {
                                required property string modelData
                                readonly property bool special: "ZÜÖÄY".includes(modelData)
                                width: 32; height: 32; radius: 8
                                color: special ? Md.primary : Md.alpha(Md.primaryContainerInk, 0.12)
                                Txt { anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData; color: parent.special ? Md.primaryInk : Md.primaryContainerInk }
                            }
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
                Section { title: "Tastatur" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "language"; accent: 0; lobes: 8; headline: "Layouts"; trailing: Component { Row { spacing: 6
                        Chip { text: "Deutsch"; selected: true } Chip { icon: "add"; text: "Hinzufügen" } } } }
                    ListItem { icon: "keyboard_double_arrow_right"; accent: 2; lobes: 5; headline: "Wiederholen beim Halten"; value: "Normal"; chevron: true }
                    ListItem { icon: "keyboard_capslock"; accent: 4; lobes: 4; headline: "Feststelltaste"; value: "Wie immer"; chevron: true }
                }
                Section { title: "Maus" }
                Rectangle {
                    width: parent.width; height: 96
                    radius: Md.cornerXL; color: Md.surfaceContainer
                    Txt { x: 20; y: 14; role: "labelLarge"; text: "Zeigertempo" }
                    Slider { x: 20; y: 44; width: parent.width - 40; trackHeight: 32; value: page.speed; labelOf: v => v < 0.35 ? "Langsam" : v < 0.65 ? "Normal" : "Schnell"; onMoved: v => page.speed = v }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "swap_vert"; accent: 1; lobes: 9; headline: "Natürliches Scrollen"; supporting: "Inhalt folgt den Fingern"; toggle: true; checked: page.natural; onClicked: page.natural = !page.natural }
                    ListItem { icon: "arrow_selector_tool"; accent: 3; lobes: 8; headline: "Zeiger"; value: "Bibata · Normal"; chevron: true }
                    ListItem { icon: "touchpad_mouse"; accent: 5; lobes: 0; headline: "Touchpad und Gesten"; supporting: "Kein Touchpad angeschlossen" }
                }
            }

            Column {
                width: g.colW
                spacing: 8
                Section {
                    title: "Tastenkürzel"
                    Button { variant: "text"; text: "Zurücksetzen" }
                }
                SearchBar { width: parent.width; placeholder: "Kürzel oder Aktion suchen"; onTextChanged: page.filter = text.toLowerCase() }
                Repeater {
                    model: page.binds
                    Column {
                        id: grp
                        required property var modelData
                        readonly property var shown: modelData.items.filter(it => !page.filter || it[0].toLowerCase().includes(page.filter) || it[1].join(" ").toLowerCase().includes(page.filter))
                        visible: shown.length > 0
                        width: g.colW
                        spacing: 2
                        Txt { x: 16; topPadding: 12; bottomPadding: 6; role: "labelLarge"; color: Md.surfaceVariantInk; text: grp.modelData.g }
                        Repeater {
                            model: grp.shown
                            Interactive {
                                id: kb
                                required property var modelData
                                required property int index
                                width: g.colW; height: 56
                                restRadius: 0; pressedRadius: 0; radius: 0
                                topLeftRadius: index === 0 ? Md.cornerL : Md.cornerXS; topRightRadius: topLeftRadius
                                bottomLeftRadius: index === grp.shown.length - 1 ? Md.cornerL : Md.cornerXS; bottomRightRadius: bottomLeftRadius
                                color: page.waiting === modelData[0] ? Md.secondaryContainer : Md.surfaceContainer
                                onClicked: page.waiting = page.waiting === modelData[0] ? "" : modelData[0]
                                Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: kb.modelData[0] }
                                Row {
                                    anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                    spacing: 4
                                    Txt { visible: page.waiting === kb.modelData[0]; role: "labelLarge"; color: Md.primary; text: "Tasten drücken…"; anchors.verticalCenter: parent.verticalCenter }
                                    Repeater {
                                        model: page.waiting === kb.modelData[0] ? [] : kb.modelData[1]
                                        Rectangle {   // key cap
                                            required property string modelData
                                            height: 28; width: Math.max(28, kt.implicitWidth + 16); radius: 7
                                            color: Md.surfaceContainerHighest
                                            border.width: 1; border.color: Md.outlineVariant
                                            Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 3; radius: 7; color: Md.outlineVariant }
                                            Txt { id: kt; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; role: "labelMedium"; text: parent.modelData }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
