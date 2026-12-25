import QtQuick
import qs.widgets

// The bar's panels, redone (CalendarPanel, ClipboardPanel, EmojiPanel). In
// the Voidline style they hang from the bar like the launcher and quick
// settings (BarPanel): the calendar out of the left edge under the clock,
// the clipboard in the middle, emoji out of the right edge. A search or a
// header on top, large targets below. Shown side by side; one at a time in use.
// The calendar shows December 2026 with its holidays, the clipboard only
// examples, never what you copied.
Item {
    id: pm
    width: 1920; height: 1200

    DeskBg {}

    component Panel: BarPanel { width: 500 }
    component Search: Rectangle {
        property string hint: Proto.t("Suchen")
        width: parent ? parent.width : 400; height: 56; radius: 28
        color: Md.surfaceContainerHighest
        Row { x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 12
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: Md.surfaceVariantInk }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.surfaceVariantInk; text: parent.parent.hint } }
    }

    // ---- calendar, under the clock ----
    Panel {
        side: "left"; x: 8
        height: cal.height + 56
        Column {
            id: cal
            x: 28; y: 28; width: parent.width - 56
            spacing: 16
            Item {
                width: parent.width; height: 48
                Column { anchors.verticalCenter: parent.verticalCenter
                    Txt { role: "headlineSmall"; text: Proto.t("Dezember") }
                    Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; text: Proto.t("2026 · KW 51") } }
                Row { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; spacing: 4
                    IconButton { icon: "chevron_left" }
                    IconButton { icon: "chevron_right" } }
            }
            Grid {
                id: days
                columns: 7
                readonly property real cell: cal.width / 7
                Repeater {
                    model: ["Mo", Proto.t("Di"), Proto.t("Mi"), Proto.t("Do"), "Fr", "Sa", Proto.t("So")]
                    Txt { required property string modelData; width: days.cell; height: 36; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: modelData }
                }
                Repeater {
                    // 1 December 2026 is a Tuesday
                    model: 1 + 31
                    Item {
                        id: dc
                        required property int index
                        readonly property int day: index
                        readonly property bool today: day === 18
                        readonly property bool event: [21, 24, 25, 26, 31].includes(day)
                        width: days.cell; height: days.cell - 6
                        Blob { visible: dc.today; anchors.centerIn: parent; size: parent.height - 4; lobes: 9; fill: Md.primary }
                        Rectangle { visible: dc.day === 24 && !dc.today; anchors.centerIn: parent; width: parent.height - 8; height: width; radius: width / 2; color: "transparent"; border.width: 2; border.color: Md.primary }
                        Txt { visible: dc.day > 0; anchors.centerIn: parent; role: dc.today ? "titleMedium" : "bodyLarge"; text: String(dc.day)
                            color: dc.today ? Md.primaryInk : (dc.index + 0) % 7 === 5 || (dc.index + 0) % 7 === 6 ? Md.surfaceVariantInk : Md.surfaceInk }
                        Rectangle { visible: dc.event && !dc.today; anchors.horizontalCenter: parent.horizontalCenter; anchors.bottom: parent.bottom; anchors.bottomMargin: 2; width: 6; height: 6; radius: 3; color: Md.tertiary }
                    }
                }
            }
            Rectangle { width: parent.width; height: 1; color: Md.outlineVariant }
            Txt { role: "titleMedium"; text: Proto.t("Freitag, 18. Dezember") }
            Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; text: Proto.t("Nichts geplant") }
            Column {
                width: parent.width; spacing: 4
                Repeater {
                    model: [{ d: Proto.t("Mo 21."), t: Proto.t("Winteranfang") }, { d: Proto.t("Do 24."), t: Proto.t("Heiligabend") }, { d: Proto.t("Fr 25."), t: Proto.t("1. Weihnachtstag") }]
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: parent.width; height: 56
                        radius: index === 0 ? Md.cornerL : Md.cornerXS
                        color: Md.surfaceContainerHigh
                        Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 28; radius: 2; color: Md.tertiary }
                        Txt { x: 30; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: modelData.d }
                        Txt { x: 100; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: modelData.t }
                    }
                }
            }
            Button { variant: "tonal"; icon: "add"; text: Proto.t("Termin hinzufügen") }
        }
    }

    // ---- clipboard ----
    Panel {
        x: (pm.width - width) / 2
        height: clipCol.height + 56
        Column {
            id: clipCol
            x: 24; y: 28; width: parent.width - 48
            spacing: 14
            Item {
                width: parent.width; height: 40
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; text: Proto.t("Zwischenablage") }
                Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: kc.implicitWidth + 20; height: 32; radius: 10
                    color: Md.surfaceContainerHighest; border.width: 1; border.color: Md.outlineVariant
                    Txt { id: kc; anchors.centerIn: parent; role: "labelMedium"; text: "Super + Shift + V" } }
            }
            Search { hint: Proto.t("Verlauf durchsuchen") }
            Txt { role: "labelLarge"; color: Md.primary; text: Proto.t("Angeheftet"); leftPadding: 4 }
            Rectangle {
                width: parent.width; height: 64; radius: Md.cornerL
                color: Md.surfaceContainerHigh
                Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "keep"; filled: true; size: 20; color: Md.primary }
                Txt { x: 52; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: Proto.t("Voidline 0.4.2 „Starlight“") }
            }
            Txt { role: "labelLarge"; color: Md.primary; text: Proto.t("Zuletzt"); leftPadding: 4 }
            Column {
                width: parent.width; spacing: 4
                Rectangle {
                    width: parent.width; height: 64; radius: Md.cornerXL
                    color: Md.secondaryContainer
                    Rectangle { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 36; height: 36; radius: 12; color: "#8E6BFF" }
                    Txt { x: 64; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.secondaryContainerInk; text: "#8E6BFF" }
                    Txt { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.secondaryContainerInk; text: "Enter" }
                }
                Rectangle {
                    width: parent.width; height: 120; radius: Md.cornerXS
                    color: Md.surfaceContainerHigh
                    Item { x: 14; anchors.verticalCenter: parent.verticalCenter; width: 160; height: 90
                        layer.enabled: true; layer.effect: RoundMask { radius: 14 }
                        Image { anchors.fill: parent; source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 320; asynchronous: true } }
                    Column { x: 192; anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "bodyLarge"; text: Proto.t("Bild") }
                        Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: "PNG · 1920 × 1080" } }
                }
                Repeater {
                    model: [{ i: "terminal", t: "hyprctl monitors" }, { i: "notes", t: Proto.t("Einkaufen: Milch, Brot, Kaffee") }, { i: "link", t: "wiki.hypr.land/configuring" }]
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: parent.width; height: 60
                        radius: index === 2 ? Md.cornerL : Md.cornerXS
                        color: Md.surfaceContainerHigh
                        Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: modelData.i; size: 20; color: Md.surfaceVariantInk }
                        Txt { x: 52; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 70; elide: Text.ElideRight; role: "bodyLarge"; text: modelData.t
                            font.family: modelData.i === "terminal" ? "monospace" : font.family }
                    }
                }
            }
            Item {
                width: parent.width; height: 44
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodySmall"; color: Md.surfaceVariantInk; text: Proto.t("Beispiele · 30 Einträge, 1 angeheftet") }
                Button { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; variant: "text"; icon: "delete_sweep"; text: Proto.t("Leeren") }
            }
        }
    }

    // ---- emoji ----
    Panel {
        side: "right"; x: pm.width - width - 8
        height: emo.height + 56
        Column {
            id: emo
            x: 24; y: 28; width: parent.width - 48
            spacing: 14
            Search { hint: Proto.t("Emoji suchen") }
            Row {
                spacing: 6
                Repeater {
                    model: ["schedule", "mood", "pets", "restaurant", "sports_soccer", "flight", "lightbulb", "favorite"]
                    Rectangle {
                        required property string modelData
                        required property int index
                        width: 50; height: 44; radius: index === 1 ? 22 : 14
                        color: index === 1 ? Md.secondaryContainer : "transparent"
                        Icon { anchors.centerIn: parent; name: modelData; size: 22; color: index === 1 ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                    }
                }
            }
            Txt { role: "labelLarge"; color: Md.primary; text: Proto.t("Zuletzt"); leftPadding: 4 }
            Grid {
                id: eg
                columns: 7
                readonly property real cell: emo.width / 7
                Repeater {
                    model: ["😀", "😂", "🥹", "😍", "😎", "🤔", "👍", "🎮", "✨", "🌙", "🪐", "💜", "🔥", "🎉"]
                    Rectangle {
                        required property string modelData
                        required property int index
                        width: eg.cell; height: eg.cell
                        radius: index === 10 ? Md.cornerL : width / 2
                        color: index === 10 ? Md.secondaryContainer : "transparent"
                        Text { anchors.centerIn: parent; text: modelData; font.family: "Noto Color Emoji"; font.pixelSize: 34 }
                    }
                }
            }
            Txt { role: "labelLarge"; color: Md.primary; text: Proto.t("Smileys & Gefühle"); leftPadding: 4 }
            Grid {
                columns: 7
                Repeater {
                    model: ["😃", "😄", "😁", "😆", "😅", "🤣", "😊", "😇", "🙂", "🙃", "😉", "😌", "😋", "😛", "😜", "🤪", "🤨", "🧐", "🤓", "🥳", "😏"]
                    Item {
                        required property string modelData
                        width: eg.cell; height: eg.cell
                        Text { anchors.centerIn: parent; text: modelData; font.family: "Noto Color Emoji"; font.pixelSize: 34 }
                    }
                }
            }
            Rectangle {
                width: parent.width; height: 56; radius: 28
                color: Md.surfaceContainerHigh
                Text { x: 20; anchors.verticalCenter: parent.verticalCenter; text: "🪐"; font.family: "Noto Color Emoji"; font.pixelSize: 28 }
                Column { x: 64; anchors.verticalCenter: parent.verticalCenter
                    Txt { role: "titleSmall"; text: Proto.t("Ringplanet") }
                    Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: Proto.t("Enter kopiert · Strg + V fügt ein") } }
            }
        }
    }
}
