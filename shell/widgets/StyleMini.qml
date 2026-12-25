import QtQuick
import qs.core
import qs.m3 as M3

// A small picture of one desktop style over your wallpaper: a window, and the
// bars of "voidline" (bar, frame, attached panel), "windows" (taskbar and
// start menu) or "macos" (menu bar and dock). Used by Settings > Styles and
// the welcome screen. Draw it at about 16:10.
Item {
    id: mini
    // "voidline" | "windows" | "macos"
    property string kind: "voidline"

    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0; color: M3.Md.tertiaryContainer }
            GradientStop { position: 1; color: M3.Md.surface }
        }
    }
    // Your own wallpaper, so the choice looks like your desktop.
    Image {
        anchors.fill: parent
        visible: Config.wallpaper.length > 0
        source: visible ? "file://" + Config.wallpaperPath : ""
        sourceSize.width: 600
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
    }

    readonly property color bar: M3.Md.surfaceContainerLow
    readonly property color panel: M3.Md.surfaceContainer
    readonly property color rim: Theme.alpha(M3.Md.surfaceInk, 0.14)
    
    // A window, so the bars sit around something.
    Rectangle {
        x: mini.kind === "macos" ? parent.width * 0.1 : parent.width * 0.08
        y: mini.kind === "voidline" ? 18 : (mini.kind === "macos" ? 14 : 8)
        width: parent.width * 0.5
        height: parent.height * 0.5
        radius: 6
        color: mini.panel
        border.width: 1
        border.color: mini.rim
        Rectangle { width: parent.width - 2; height: 9; x: 1; y: 1; radius: 5; color: M3.Md.surfaceContainerHigh
            Row { x: 5; anchors.verticalCenter: parent.verticalCenter; spacing: 2
                Repeater { model: 3; Rectangle { width: 3; height: 3; radius: 1.5; color: index === 0 ? M3.Md.primary : M3.Md.surfaceVariantInk; required property int index } } } }
        Column { x: 6; y: 16; spacing: 3
            Repeater { model: 4; Rectangle { required property int index; width: (mini.width * 0.5 - 12) * [0.9, 0.7, 0.8, 0.5][index]; height: 3; radius: 1.5; color: Theme.alpha(M3.Md.surfaceInk, index === 0 ? 0.5 : 0.22) } } }
    }

    // Voidline: bar + frame + attached panel
    Item {
        anchors.fill: parent
        visible: mini.kind === "voidline"
        Rectangle { width: parent.width; height: 12; color: mini.bar }
        Rectangle { width: 3; height: parent.height; color: mini.bar }
        Rectangle { x: parent.width - 3; width: 3; height: parent.height; color: mini.bar }
        Rectangle { y: parent.height - 3; width: parent.width; height: 3; color: mini.bar }
        Rectangle { x: parent.width - 3 - width; y: 12; width: parent.width * 0.28; height: parent.height * 0.5; color: mini.bar; bottomLeftRadius: 8
            Grid { x: 6; y: 8; columns: 2; spacing: 3
                Repeater { model: 4; Rectangle { required property int index; width: 14; height: 14; radius: 4; color: index === 0 ? M3.Md.primaryContainer : M3.Md.surfaceContainerHigh } } } }
        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 4; width: 22; height: 4; radius: 2; color: M3.Md.primary }
    }
    // Windows: bottom taskbar + start menu
    Item {
        anchors.fill: parent
        visible: mini.kind === "windows"
        Rectangle { visible: !Style.winPills; y: parent.height - 14; width: parent.width; height: 14; color: mini.bar }
        Repeater {
            model: Style.winPills ? [0.04, 0.5, 0.96] : []
            Rectangle {
                required property real modelData
                width: modelData === 0.5 ? 46 : 26
                height: 10
                radius: 5
                x: (mini.width - width) * modelData
                y: mini.height - 13
                color: mini.bar
            }
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - 11
            spacing: 3
            Repeater { model: 4; Rectangle { required property int index; width: 8; height: 8; radius: 2; color: index === 0 ? M3.Md.primary : M3.Md.surfaceVariantInk } }
        }
        Rectangle { x: (parent.width - width) * (Config.winAlign === "left" || Style.winPills ? 0.04 : 0.5); y: parent.height - 14 - height - 4; width: parent.width * 0.36; height: parent.height * 0.45; radius: 6; color: mini.panel; border.width: 1; border.color: mini.rim
            Grid { x: 6; y: 7; columns: 4; spacing: 3
                Repeater { model: 8; Rectangle { required property int index; width: 13; height: 11; radius: 3; color: index % 3 === 0 ? M3.Md.primaryContainer : M3.Md.surfaceContainerHigh } } } }
    }
    // macOS: menu bar + dock
    Item {
        anchors.fill: parent
        visible: mini.kind === "macos"
        Rectangle { width: parent.width; height: 8; color: mini.bar; opacity: 0.85 }
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - height - 4
            width: parent.width * 0.42
            height: 16
            radius: 6
            color: mini.bar
            Row {
                anchors.centerIn: parent
                spacing: 3
                Repeater { model: 5; Rectangle { required property int index; width: 9; height: 9; radius: 3; color: index === 0 ? M3.Md.primary : M3.Md.surfaceVariantInk } }
            }
        }
    }
}
