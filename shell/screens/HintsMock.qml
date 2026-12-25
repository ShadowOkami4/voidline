import QtQuick
import qs.widgets

// Hints over the desktop, redone (NotificationPopups, NotificationCard, Osd,
// ReloadNotice). Notifications: a stack top right, the newest open with its
// actions and a reply field, older ones of one app folded into a group. The
// OSD: one pill at the bottom in the middle – level with a thick track, or a
// short on/off. The reload notice stays a small bar bottom left that never
// enters the history. Lower left shows the other OSD kinds for comparison.
Item {
    id: h
    width: 1920; height: 1200

    DeskBg {}
    MockWin { x: 200; y: 150; width: 1000; height: 470; title: Proto.t("Dateien"); appIcon: "org.gnome.Nautilus"; symbol: "folder"; kind: "files"; focused: true }

    component Card: Rectangle {
        width: 460
        radius: 32
        color: Md.surfaceContainer
        border.width: 1; border.color: Md.alpha(Md.outlineVariant, 0.6)
    }
    component Head: Row {
        property string icon: ""
        property int tint: 0
        property string app: ""
        property string when: ""
        spacing: 10
        Blob { size: 30; lobes: 6; fill: Md.accent(parent.tint)
            Icon { anchors.centerIn: parent; name: parent.parent.icon; size: 16; filled: true; color: Md.accentInk(parent.parent.tint) } }
        Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: parent.app }
        Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: "·  " + parent.when }
    }

    // ---- notifications ----
    Column {
        x: h.width - 460 - 28; y: 76
        spacing: 12
        Card {
            height: n1.height + 40
            Column {
                id: n1
                x: 20; y: 20; width: parent.width - 40
                spacing: 14
                Item {
                    width: parent.width; height: 30
                    Head { icon: "chat"; tint: 0; app: Proto.t("Nachrichten"); when: Proto.t("jetzt") }
                    Icon { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; name: "close"; size: 20; color: Md.surfaceVariantInk }
                }
                Row {
                    spacing: 14
                    Rectangle { width: 52; height: 52; radius: 26; color: Md.tertiaryContainer
                        Icon { anchors.centerIn: parent; name: "person"; filled: true; size: 28; color: Md.tertiaryContainerInk } }
                    Column {
                        width: n1.width - 66
                        spacing: 2
                        Txt { role: "titleMedium"; text: Proto.t("Neue Nachricht") }
                        Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.surfaceVariantInk; text: Proto.t("Bist du heute Abend online? Wir wollten um acht anfangen.") }
                    }
                }
                Rectangle {
                    width: parent.width; height: 52; radius: 26
                    color: Md.surfaceContainerHighest
                    Txt { x: 20; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.surfaceVariantInk; text: Proto.t("Antworten …") }
                    Rectangle { anchors.right: parent.right; anchors.rightMargin: 6; anchors.verticalCenter: parent.verticalCenter; width: 40; height: 40; radius: 20; color: Md.primary
                        Icon { anchors.centerIn: parent; name: "send"; size: 20; filled: true; color: Md.primaryInk } }
                }
                Row { spacing: 8
                    Button { variant: "tonal"; text: Proto.t("Als gelesen markieren") }
                    Button { variant: "text"; text: Proto.t("Stumm für 1 Std.") } }
            }
        }
        Card {
            height: n2.height + 40
            Column {
                id: n2
                x: 20; y: 20; width: parent.width - 40
                spacing: 12
                Head { icon: "download_done"; tint: 2; app: Proto.t("Dateien"); when: Proto.t("vor 2 Min.") }
                Row {
                    spacing: 14
                    Rectangle { width: 52; height: 52; radius: 16; color: Md.secondaryContainer
                        Icon { anchors.centerIn: parent; name: "folder_zip"; size: 26; color: Md.secondaryContainerInk } }
                    Column { anchors.verticalCenter: parent.verticalCenter; spacing: 2
                        Txt { role: "titleMedium"; text: Proto.t("Download fertig") }
                        Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; text: "voidline-0.4.2.tar.zst · 18 MB" } }
                }
                Row { spacing: 8
                    Button { variant: "tonal"; text: Proto.t("Öffnen") }
                    Button { variant: "text"; text: Proto.t("Im Ordner zeigen") } }
            }
        }
        Item {   // a folded group: older ones of one app
            width: 460; height: 92
            Rectangle { x: 24; y: 16; width: parent.width - 48; height: 76; radius: 28; color: Md.surfaceContainerHigh; opacity: 0.6 }
            Rectangle { x: 12; y: 8; width: parent.width - 24; height: 76; radius: 30; color: Md.surfaceContainerHigh; opacity: 0.85 }
            Card {
                height: 76
                Head { x: 20; anchors.verticalCenter: parent.verticalCenter; icon: "sports_esports"; tint: 4; app: "Steam"; when: Proto.t("3 Benachrichtigungen") }
                Rectangle { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                    width: 40; height: 40; radius: 20; color: Md.surfaceContainerHighest
                    Icon { anchors.centerIn: parent; name: "expand_more"; size: 22 } }
            }
        }
    }

    // ---- the OSD: one pill, bottom middle ----
    Rectangle {
        id: osd
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 136
        width: 520; height: 84; radius: 42
        color: Md.surfaceContainerHigh
        border.width: 1; border.color: Md.alpha(Md.outlineVariant, 0.6)
        Blob { x: 14; anchors.verticalCenter: parent.verticalCenter; size: 56; lobes: 9; fill: Md.primaryContainer
            Icon { anchors.centerIn: parent; name: "volume_up"; filled: true; size: 28; color: Md.primaryContainerInk } }
        Column {
            x: 86; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 86 - 84
            spacing: 8
            Txt { role: "labelLarge"; color: Md.surfaceVariantInk; text: Proto.t("Lautstärke · Headset") }
            Rectangle {
                width: parent.width; height: 16; radius: 8
                color: Md.secondaryContainer
                Rectangle { width: parent.width * 0.62; height: parent.height; radius: 8; color: Md.primary }
                Rectangle { x: parent.width * 0.62 + 6; anchors.verticalCenter: parent.verticalCenter; width: 4; height: 28; radius: 2; color: Md.primary }
            }
        }
        Txt { anchors.right: parent.right; anchors.rightMargin: 26; anchors.verticalCenter: parent.verticalCenter; role: "headlineSmall"; text: "62" }
    }

    // ---- the other kinds, for comparison ----
    Column {
        x: 40; y: parent.height - 404
        spacing: 14
        Rectangle {
            width: cap.implicitWidth + 20; height: 28; radius: 14
            color: Md.alpha(Md.inverseSurface, 0.85)
            Txt { id: cap; anchors.centerIn: parent; role: "labelMedium"; color: Md.inverseSurfaceInk; text: Proto.t("Weitere Anzeigen (zum Vergleich)") }
        }
        Repeater {
            model: [{ i: "mic_off", t: Proto.t("Mikrofon aus"), warn: true }, { i: "keyboard_capslock", t: Proto.t("Feststelltaste an"), warn: false }, { i: "brightness_6", t: Proto.t("Helligkeit · PD156"), level: 0.45 }]
            Rectangle {
                required property var modelData
                height: 64; radius: 32
                width: modelData.level !== undefined ? 360 : kr.implicitWidth + 30
                color: modelData.warn ? Md.errorContainer : Md.surfaceContainerHigh
                Row {
                    id: kr
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    Blob { size: 48; lobes: modelData.warn ? 4 : 7; fill: modelData.warn ? Md.error : Md.secondaryContainer
                        Icon { anchors.centerIn: parent; name: modelData.i; filled: true; size: 24; color: modelData.warn ? Md.errorInk : Md.secondaryContainerInk } }
                    Txt { visible: modelData.level === undefined; anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: modelData.t; color: modelData.warn ? Md.errorContainerInk : Md.surfaceInk }
                    Rectangle {
                        visible: modelData.level !== undefined
                        anchors.verticalCenter: parent.verticalCenter
                        width: 260; height: 14; radius: 7; color: Md.secondaryContainer
                        Rectangle { width: parent.width * (modelData.level || 0); height: parent.height; radius: 7; color: Md.primary }
                    }
                }
            }
        }
    }

    // ---- reload notice: a small bar, never in the history ----
    Rectangle {
        x: 40; y: parent.height - 92
        width: rn.implicitWidth + 40; height: 60; radius: 20
        color: Md.inverseSurface
        Row {
            id: rn
            x: 20; anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "refresh"; size: 22; color: Md.inverseSurfaceInk }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: Md.inverseSurfaceInk; text: Proto.t("Shell neu geladen · 2 Warnungen") }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.inversePrimary; text: Proto.t("Log ansehen"); leftPadding: 10 }
            Icon { anchors.verticalCenter: parent.verticalCenter; name: "close"; size: 20; color: Md.inverseSurfaceInk }
        }
    }
}
