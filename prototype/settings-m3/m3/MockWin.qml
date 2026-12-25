import Quickshell
import QtQuick
import qs.widgets

// A stand-in window: title bar with the app's real icon and a calm,
// content-free body in the kind of the app (files, browser, terminal,
// player, editor). Nothing personal is shown in it.
Rectangle {
    id: mw
    property string title: ""
    property string appIcon: ""
    property string symbol: "web"
    property string kind: "browser"     // files | browser | terminal | player | editor
    property bool focused: false
    radius: 20
    color: kind === "terminal" ? "#14121a" : Md.surface
    border.width: focused ? 3 : 1
    border.color: focused ? Md.primary : Md.alpha(Md.outlineVariant, 0.8)
    clip: true

    Rectangle {
        id: tb
        width: parent.width; height: 48
        color: mw.kind === "terminal" ? "#1d1a24" : Md.surfaceContainer
        radius: mw.radius
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: mw.radius; color: parent.color }
        Row {
            x: 16; anchors.verticalCenter: parent.verticalCenter
            spacing: 10
            Item {
                width: 24; height: 24; anchors.verticalCenter: parent.verticalCenter
                Image { id: ai; anchors.fill: parent; sourceSize: Qt.size(48, 48); source: mw.appIcon ? Quickshell.iconPath(mw.appIcon, true) : "" }
                Icon { visible: ai.status !== Image.Ready; anchors.centerIn: parent; name: mw.symbol; size: 22; color: Md.primary }
            }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: mw.title; color: mw.kind === "terminal" ? "#e6e0e9" : Md.surfaceInk }
        }
        Row {
            anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter }
            spacing: 8
            Repeater { model: 3; Rectangle { width: 14; height: 14; radius: 7; color: index === 2 ? Md.primary : Md.alpha(Md.surfaceVariantInk, 0.4) } }
        }
    }
    Item {
        id: body
        y: tb.height; width: parent.width; height: parent.height - tb.height
        // files: a side list and a grid of tiles
        Item {
            visible: mw.kind === "files"
            anchors.fill: parent
            Column { x: 16; y: 16; spacing: 10
                Repeater { model: 6; Rectangle { width: 150; height: 26; radius: 13; color: index === 1 ? Md.secondaryContainer : Md.surfaceContainerHigh } } }
            Grid { x: 190; y: 16; columns: Math.max(1, Math.floor((body.width - 206) / 120)); spacing: 14
                Repeater { model: 12; Column { spacing: 6
                    Rectangle { width: 106; height: 80; radius: 14; color: [Md.primaryContainer, Md.surfaceContainerHigh, Md.tertiaryContainer, Md.surfaceContainerHighest][index % 4] }
                    Rectangle { width: 70; height: 10; radius: 5; color: Md.surfaceContainerHighest } } } }
        }
        // browser: an address bar, a hero and lines
        Item {
            visible: mw.kind === "browser"
            anchors.fill: parent
            Rectangle { x: 16; y: 12; width: parent.width - 32; height: 34; radius: 17; color: Md.surfaceContainerHigh }
            Rectangle { x: 16; y: 62; width: parent.width - 32; height: Math.min(220, parent.height * 0.4); radius: 18; color: Md.primaryContainer; opacity: 0.8 }
            Column { x: 16; y: 62 + Math.min(220, body.height * 0.4) + 20; spacing: 12
                Repeater { model: 6; Rectangle { width: (body.width - 32) * [0.9, 0.75, 0.82, 0.6, 0.7, 0.4][index]; height: 12; radius: 6; color: Md.surfaceContainerHighest } } }
        }
        // terminal: a prompt and some output
        Column {
            visible: mw.kind === "terminal"
            x: 18; y: 14; spacing: 10
            Repeater { model: 9; Row { spacing: 8
                Rectangle { visible: index % 3 === 0; width: 60; height: 12; radius: 3; color: "#8e6bff" }
                Rectangle { width: [220, 340, 180, 260, 300, 120, 240, 200, 90][index]; height: 12; radius: 3; color: index % 3 === 0 ? "#e6e0e9" : "#6f6880" } } }
        }
        // player: cover and a bar
        Item {
            visible: mw.kind === "player"
            anchors.fill: parent
            Rectangle { x: 20; y: 20; width: Math.min(parent.height - 120, parent.width * 0.4); height: width; radius: 24; color: Md.tertiaryContainer
                Icon { anchors.centerIn: parent; name: "music_note"; filled: true; size: 64; color: Md.tertiaryContainerInk } }
            Rectangle { x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 30; width: parent.width - 40; height: 8; radius: 4; color: Md.surfaceContainerHighest
                Rectangle { width: parent.width * 0.38; height: parent.height; radius: 4; color: Md.primary } }
        }
        // editor: lines with a gutter
        Column {
            visible: mw.kind === "editor"
            x: 18; y: 16; spacing: 11
            Repeater { model: 14; Row { spacing: 14
                Rectangle { width: 22; height: 10; radius: 3; color: Md.surfaceContainerHighest }
                Rectangle { width: [180, 260, 120, 300, 220, 90, 340, 200, 160, 280, 110, 240, 190, 60][index] * Math.min(1.6, body.width / 520); height: 10; radius: 3
                    color: [Md.primary, Md.surfaceContainerHighest, Md.tertiary, Md.surfaceContainerHighest][index % 4]; opacity: 0.75 } } }
        }
    }
}
