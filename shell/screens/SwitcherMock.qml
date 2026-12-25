import QtQuick
import qs.widgets

// Window overview (Switcher, Super + Tab), redone: every window of every
// workspace, grouped by workspace in rows, as live pictures. The one in
// focus is larger with a ring; minimised windows are paler with a chip.
// Typing filters, Delete closes, a number sends it to that workspace.
Item {
    id: sw
    width: 1920; height: 1200

    DeskBg { dim: 0.62 }

    readonly property var spaces: [
        { n: 1, wins: [{ t: Proto.t("Dateien"), k: "files", i: "folder", a: "org.gnome.Nautilus" }, { t: "Browser", k: "browser", i: "web", a: "firefox", focus: true }, { t: "Terminal", k: "terminal", i: "terminal", a: "kitty" }] },
        { n: 2, wins: [{ t: "Editor", k: "editor", i: "code", a: "code" }, { t: "Terminal", k: "terminal", i: "terminal", a: "kitty" }] },
        { n: 3, name: Proto.t("Musik"), wins: [{ t: Proto.t("Musik"), k: "player", i: "music_note", a: "", min: true }] }
    ]

    // search: typing filters
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        y: 96
        width: 620; height: 64; radius: 32
        color: Md.surfaceContainerHigh
        Row { x: 24; anchors.verticalCenter: parent.verticalCenter; spacing: 14
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 26; color: Md.surfaceVariantInk }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.surfaceVariantInk; text: Proto.t("Tippen zum Filtern") } }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
            width: cnt.implicitWidth + 24; height: 44; radius: 22; color: Md.secondaryContainer
            Txt { id: cnt; anchors.centerIn: parent; role: "labelLarge"; color: Md.secondaryContainerInk; text: Proto.t("6 Fenster") } }
    }

    Column {
        x: 120; y: 196
        width: parent.width - 240
        spacing: 24
        Repeater {
            model: sw.spaces
            Column {
                id: row
                required property var modelData
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12
                Row {
                    spacing: 12
                    Rectangle { width: 40; height: 40; radius: 20; color: row.modelData.n === 1 ? Md.primary : Md.surfaceContainerHighest
                        Txt { anchors.centerIn: parent; role: "titleMedium"; text: String(row.modelData.n); color: row.modelData.n === 1 ? Md.primaryInk : Md.surfaceInk } }
                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; color: "#ffffff"; text: row.modelData.name ? Proto.t("Arbeitsfläche ") + row.modelData.n + " · " + row.modelData.name : Proto.t("Arbeitsfläche ") + row.modelData.n }
                }
                Row {
                    spacing: 24
                    Repeater {
                        model: row.modelData.wins
                        Column {
                            id: wc
                            required property var modelData
                            spacing: 12
                            Item {
                                width: wc.modelData.focus ? 380 : 300
                                height: width * 9 / 16
                                opacity: wc.modelData.min ? 0.55 : 1
                                Rectangle {
                                    visible: !!wc.modelData.focus
                                    anchors.fill: parent; anchors.margins: -10
                                    radius: 30; color: "transparent"
                                    border.width: 5; border.color: Md.primary
                                }
                                MockWin { width: 1280; height: 720; scale: parent.width / 1280; transformOrigin: Item.TopLeft; radius: 64
                                    title: wc.modelData.t; appIcon: wc.modelData.a; symbol: wc.modelData.i; kind: wc.modelData.k }
                                Rectangle {
                                    visible: !!wc.modelData.focus
                                    anchors.right: parent.right; anchors.top: parent.top; anchors.margins: -18
                                    width: 44; height: 44; radius: 22; color: Md.errorContainer
                                    Icon { anchors.centerIn: parent; name: "close"; size: 22; color: Md.errorContainerInk }
                                }
                            }
                            Row {
                                spacing: 8
                                Txt { anchors.verticalCenter: parent.verticalCenter; role: wc.modelData.focus ? "titleMedium" : "titleSmall"; color: "#ffffff"; text: wc.modelData.t }
                                Rectangle { visible: !!wc.modelData.min; anchors.verticalCenter: parent.verticalCenter
                                    width: mt.implicitWidth + 16; height: 26; radius: 13; color: Md.surfaceContainerHighest
                                    Txt { id: mt; anchors.centerIn: parent; role: "labelMedium"; text: Proto.t("minimiert") } }
                            }
                        }
                    }
                }
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 70
        spacing: 26
        Repeater {
            model: [{ k: "Tab", t: Proto.t("weiter") }, { k: "Enter", t: Proto.t("wechseln") }, { k: Proto.t("Entf"), t: Proto.t("schließen") }, { k: "1 – 9", t: Proto.t("auf Arbeitsfläche") }, { k: "Esc", t: Proto.t("zurück") }]
            Row {
                required property var modelData
                spacing: 10
                Rectangle { anchors.verticalCenter: parent.verticalCenter; width: kc.implicitWidth + 22; height: 36; radius: 10; color: Md.surfaceContainerHighest
                    border.width: 1; border.color: Md.outlineVariant
                    Txt { id: kc; anchors.centerIn: parent; role: "labelLarge"; text: modelData.k } }
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: "#ffffff"; text: modelData.t }
            }
        }
    }
}
