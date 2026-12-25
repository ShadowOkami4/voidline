import QtQuick
import qs.widgets

// The shortcut overview (KeysPanel, Super + H) and the on-screen keyboard
// (Keyboard), redone. Shortcuts in three cards by what they do, keys as
// caps; the two new ones (Super + G, Super + W) are marked. The keyboard
// sits at the bottom edge with large rounded keys, never takes the focus,
// and windows make room above it. Shortcuts are the shell's own (Keybinds).
Item {
    id: km
    width: 1920; height: 1200

    DeskBg { dim: 0.55 }

    component Cap: Rectangle {
        property string k: ""
        width: Math.max(38, ct.implicitWidth + 20); height: 36; radius: 10
        color: Md.surfaceContainerHighest
        border.width: 1; border.color: Md.outlineVariant
        Txt { id: ct; anchors.centerIn: parent; role: "labelLarge"; text: parent.k }
    }

    readonly property var groups: [
        { t: "Öffnen", i: "apps", items: [["Starter", "Super Leertaste"], ["Schnelleinstellungen", "Super A"], ["Einstellungen", "Super I"], ["Terminal", "Super T"],
            ["Zwischenablage", "Super Shift V"], ["Emoji", "Super ."], ["Spiele", "Super G", true], ["Hintergrund", "Super W", true]] },
        { t: "Fenster", i: "select_window", items: [["Fensterwechsler", "Super Tab"], ["Anordnen", "Super Z"], ["Minimieren", "Super N"], ["Zurückholen", "Super Shift N"],
            ["Minimierte zeigen", "Super Strg N"], ["Vollbild zurück", "Super Shift F11"], ["Nächster Style", "Super Alt S"]] },
        { t: "System", i: "settings", items: [["Sperren", "Super L"], ["Bildschirmfoto", "Druck"], ["Bereich", "Shift Druck"], ["Aufnahme", "Super Alt R"],
            ["Farbe aufnehmen", "Super Shift C"], ["Lupe", "Super Alt +"], ["Tastatur", "Super Alt K"], ["Diese Übersicht", "Super H"]] }
    ]

    // ---- shortcuts ----
    Item {
        x: 120; y: 82
        width: parent.width - 240; height: 640
        Row {
            id: kh
            spacing: 16
            Blob { size: 56; lobes: 8; fill: Md.primaryContainer
                Icon { anchors.centerIn: parent; name: "keyboard_command_key"; size: 28; color: Md.primaryContainerInk } }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineMedium"; color: "#ffffff"; text: "Tastenkürzel" }
        }
        Rectangle {
            anchors.right: parent.right; y: 2
            width: 420; height: 52; radius: 26
            color: Md.surfaceContainerHigh
            Row { x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: Md.surfaceVariantInk }
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.surfaceVariantInk; text: "Was willst du tun?" } }
        }
        Row {
            y: 84
            spacing: 20
            Repeater {
                model: km.groups
                Rectangle {
                    id: grp
                    required property var modelData
                    width: (km.width - 240 - 40) / 3; height: 540
                    radius: 36
                    color: Md.surfaceContainerLow
                    Column {
                        x: 24; y: 24; width: parent.width - 48
                        spacing: 6
                        Row { spacing: 10; bottomPadding: 8
                            Icon { anchors.verticalCenter: parent.verticalCenter; name: grp.modelData.i; size: 22; color: Md.primary }
                            Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; text: grp.modelData.t } }
                        Repeater {
                            model: grp.modelData.items
                            Item {
                                required property var modelData
                                width: parent.width; height: 50
                                Row { anchors.verticalCenter: parent.verticalCenter; spacing: 10
                                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: modelData[0] }
                                    Rectangle { visible: modelData[2] === true; anchors.verticalCenter: parent.verticalCenter; width: nw.implicitWidth + 14; height: 22; radius: 11; color: Md.tertiaryContainer
                                        Txt { id: nw; anchors.centerIn: parent; role: "labelSmall"; color: Md.tertiaryContainerInk; text: "neu" } } }
                                Row { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                    Repeater { model: modelData[1].split(" ").map(x => x === "Leertaste" ? "Leertaste" : x); Cap { required property string modelData; k: modelData } } }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- on-screen keyboard ----
    Rectangle {
        id: kb
        y: parent.height - 430
        width: parent.width; height: 470
        radius: 44
        color: Md.surfaceContainerLow
        readonly property real gap: 10
        readonly property real unit: (width - 80 - 13 * gap) / 14.6
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 64; height: 6; radius: 3; color: Md.outlineVariant }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 40; y: 4
            spacing: 6
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "language"; size: 18; color: Md.surfaceVariantInk }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: "Deutsch (QWERTZ)" }
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "keyboard_hide"; size: 22; color: Md.surfaceVariantInk; leftPadding: 16 }
        }
        Column {
            x: 40; y: 36
            spacing: kb.gap
            Repeater {
                // [label, width in units, kind]  kind: "" letter, "f" function, "p" primary
                model: [
                    [["^"], ["1"], ["2"], ["3"], ["4"], ["5"], ["6"], ["7"], ["8"], ["9"], ["0"], ["ß"], ["´"], ["backspace", 1.6, "f"]],
                    [["keyboard_tab", 1.6, "f"], ["q"], ["w"], ["e"], ["r"], ["t"], ["z"], ["u"], ["i"], ["o"], ["p"], ["ü"], ["+"], ["keyboard_return", 1, "p"]],
                    [["keyboard_capslock", 1.9, "f"], ["a"], ["s"], ["d"], ["f"], ["g"], ["h"], ["j"], ["k"], ["l"], ["ö"], ["ä"], ["#", 1.7]],
                    [["shift", 1.4, "f"], ["<"], ["y"], ["x"], ["c"], ["v"], ["b"], ["n"], ["m"], [","], ["."], ["-"], ["shift", 2.2, "f"]],
                    [["Strg", 1.4, "f"], ["mood", 1.2, "f"], ["Alt", 1.2, "f"], ["", 6.4, "s"], ["AltGr", 1.2, "f"], ["chevron_left", 1, "f"], ["chevron_right", 1, "f"], ["keyboard_hide", 1.2, "f"]]
                ]
                Row {
                    required property var modelData
                    required property int index
                    spacing: kb.gap
                    Repeater {
                        model: modelData
                        Rectangle {
                            id: key
                            required property var modelData
                            readonly property string label: modelData[0]
                            readonly property real span: modelData[1] || 1
                            readonly property string kind: modelData[2] || ""
                            readonly property bool sym: label.length > 3 && label !== "AltGr" && label !== "Strg"
                            visible: kind !== "x"
                            width: kb.unit * span + kb.gap * (span - 1); height: 68
                            radius: kind === "p" ? 24 : kind === "s" ? 34 : 18
                            color: kind === "p" ? Md.primary : kind === "f" ? Md.secondaryContainer : Md.surfaceContainerHighest
                            Txt { visible: !key.sym; anchors.centerIn: parent; font.pixelSize: key.kind === "f" ? 22 : 30; font.weight: Font.Medium; text: key.label
                                color: key.kind === "f" ? Md.secondaryContainerInk : Md.surfaceInk }
                            Icon { visible: key.sym; anchors.centerIn: parent; name: key.label; size: 30; color: key.kind === "p" ? Md.primaryInk : Md.secondaryContainerInk }
                            Txt { visible: key.kind === "s"; anchors.centerIn: parent; role: "labelLarge"; color: Md.surfaceVariantInk; text: "Leertaste" }
                        }
                    }
                }
            }
        }
    }
}
