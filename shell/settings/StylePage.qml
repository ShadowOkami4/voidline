import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets

ColumnLayout {
    spacing: 24

    // Three large cards with a drawn miniature of each layout.
    RowLayout {
        Layout.fillWidth: true
        spacing: 12

        Repeater {
            model: [
                { id: "voidline", name: "Voidline", text: Lang.t("Connected bar, screen frame and panels that grow out of it.") },
                { id: "windows", name: "Windows", text: Lang.t("Taskbar at the bottom with a start menu and running apps.") },
                { id: "macos", name: "macOS", text: Lang.t("Menu bar on top and a floating dock.") }
            ]

            Pressable {
                id: card
                required property var modelData
                readonly property bool current: Config.style === modelData.id
                readonly property color ink: current ? Theme.inkOnPrimaryContainer : Theme.ink

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.fillHeight: true
                implicitHeight: column.implicitHeight + 28
                color: current ? Theme.primaryContainer : Theme.surfaceContainerHigh
                restRadius: current ? Theme.cornerXXL : Theme.cornerXL
                pressedRadius: Theme.cornerL
                Behavior on color { Tint {} }
                onClicked: Config.style = modelData.id

                ColumnLayout {
                    id: column
                    x: 14
                    y: 14
                    width: parent.width - 28
                    spacing: 12

                    // Miniature screen
                    ClippingRectangle {
                        id: mini
                        Layout.fillWidth: true
                        implicitHeight: width * 0.6
                        radius: card.current ? Theme.cornerXL : Theme.cornerL
                        color: Theme.surface
                        Behavior on radius { Spring {} }

                        Rectangle {
                            anchors.fill: parent
                            gradient: Gradient {
                                GradientStop { position: 0; color: Theme.tertiaryContainer }
                                GradientStop { position: 1; color: Theme.surface }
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

                        readonly property color bar: Theme.surfaceContainerLow
                        readonly property string kind: card.modelData.id

                        // Voidline: bar + frame + attached panel
                        Item {
                            anchors.fill: parent
                            visible: mini.kind === "voidline"
                            Rectangle { width: parent.width; height: 12; color: mini.bar }
                            Rectangle { width: 3; height: parent.height; color: mini.bar }
                            Rectangle { x: parent.width - 3; width: 3; height: parent.height; color: mini.bar }
                            Rectangle { y: parent.height - 3; width: parent.width; height: 3; color: mini.bar }
                            Rectangle { x: parent.width - 3 - width; y: 12; width: parent.width * 0.28; height: parent.height * 0.5; color: mini.bar; bottomLeftRadius: 8 }
                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 4; width: 22; height: 4; radius: 2; color: Theme.primary }
                        }
                        // Windows: bottom taskbar + start menu
                        Item {
                            anchors.fill: parent
                            visible: mini.kind === "windows"
                            Rectangle { y: parent.height - 14; width: parent.width; height: 14; color: mini.bar }
                            Row {
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height - 11
                                spacing: 3
                                Repeater { model: 4; Rectangle { required property int index; width: 8; height: 8; radius: 2; color: index === 0 ? Theme.primary : Theme.inkMuted } }
                            }
                            Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 14 - height - 4; width: parent.width * 0.36; height: parent.height * 0.45; radius: 6; color: mini.bar }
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
                                    Repeater { model: 5; Rectangle { required property int index; width: 9; height: 9; radius: 3; color: index === 0 ? Theme.primary : Theme.inkMuted } }
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        Label {
                            Layout.fillWidth: true
                            text: card.modelData.name
                            font.pixelSize: Theme.textTitle + 2
                            font.weight: Font.Black
                            color: card.ink
                        }
                        Item {
                            implicitWidth: 26
                            implicitHeight: 26
                            scale: card.current ? 1 : 0
                            Behavior on scale { Spring {} }
                            Blob { anchors.fill: parent; lobes: 8; fill: Theme.primary }
                            MIcon { anchors.centerIn: parent; icon: "check"; size: 16; color: Theme.inkOnPrimary }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        Layout.leftMargin: 4
                        Layout.bottomMargin: 2
                        text: card.modelData.text
                        wrapMode: Text.Wrap
                        font.pixelSize: Theme.textLabel + 1
                        color: card.ink
                        opacity: 0.8
                    }
                }
            }
        }
    }

    // Windows and macOS: what the start button shows.
    SegGroup {
        visible: Config.style === "windows" || Config.style === "macos"
        title: Lang.t("Start button")
        SegItem {
            icon: "token"
            hue: 5
            lobes: 9
            title: Lang.t("Symbol on the start button")
            description: Style.macos ? Lang.t("For the menu in the top left and the apps button in the dock.") : Lang.t("The style's own symbol, the Voidline logo, or the logo in one colour.")
            Choice {
                segmentWidth: 104
                value: Config.startIcon
                options: [{ value: "symbol", label: Lang.t("Symbol") }, { value: "logo", label: Lang.t("Logo") }, { value: "mono", label: Lang.t("One colour") }]
                onPicked: v => Config.startIcon = v
            }
        }
    }

    // Only for the macOS style: how its dock behaves.
    SegGroup {
        visible: Config.style === "macos"
        title: Lang.t("Dock")
        SegItem {
            icon: "vertical_align_bottom"
            hue: 1
            lobes: 4
            title: Lang.t("Hide the dock automatically")
            description: Lang.t("Windows reach down to the bottom edge; the dock comes up when the pointer gets there.")
            Toggle { checked: Config.macDockAutoHide; label: Lang.t("Hide the dock automatically"); onToggled: v => Config.macDockAutoHide = v }
        }
    }

    // Only for the Windows style: how its taskbar behaves.
    SegGroup {
        visible: Config.style === "windows"
        title: Lang.t("Taskbar")
        SegItem {
            icon: "vertical_align_bottom"
            hue: 1
            lobes: 4
            title: Lang.t("Hide the taskbar automatically")
            description: Lang.t("Windows get the whole screen; the taskbar comes up when the pointer reaches the bottom edge.")
            Toggle { checked: Config.winAutoHide; label: Lang.t("Hide the taskbar automatically"); onToggled: v => Config.winAutoHide = v }
        }
        SegItem {
            icon: "format_align_center"
            hue: 2
            lobes: 8
            title: Lang.t("Taskbar buttons")
            description: Lang.t("Start and your apps in the middle, or on the left.")
            Choice {
                value: Config.winAlign
                options: [{ value: "center", label: Lang.t("Middle") }, { value: "left", label: Lang.t("Left") }]
                onPicked: v => Config.winAlign = v
            }
        }
        SegItem {
            icon: "height"
            hue: 3
            lobes: 5
            title: Lang.t("Taskbar size")
            description: Lang.t("How tall the taskbar is, and its buttons with it.")
            Choice {
                value: Style.winSize
                options: [{ value: "small", label: Lang.t("Small") }, { value: "normal", label: Lang.t("Normal") }, { value: "big", label: Lang.t("Large") }]
                onPicked: v => { Config.winSize = v; Config.winSmall = false }
            }
        }
        SegItem {
            icon: "view_carousel"
            hue: 4
            lobes: 9
            title: Lang.t("Workspaces on the taskbar")
            description: Lang.t("The dots for your workspaces next to the buttons.")
            Toggle { checked: Style.workspaceZone !== "off"; label: Lang.t("Workspaces on the taskbar"); onToggled: v => { Config.workspaceZone = ""; Config.winWorkspaces = v } }
        }
    }

    // Only for the Voidline style: how big its bar is.
    SegGroup {
        visible: Config.style === "voidline"
        title: Lang.t("Bar")
        SegItem {
            icon: "height"
            hue: 3
            lobes: 5
            title: Lang.t("Bar size")
            description: Lang.t("How tall the bar is; everything on it grows or shrinks with it.")
            Choice {
                value: Style.voidSize
                options: [{ value: "small", label: Lang.t("Small") }, { value: "normal", label: Lang.t("Normal") }, { value: "big", label: Lang.t("Large") }]
                onPicked: v => Config.voidSize = v
            }
        }
    }

    SegGroup {
        title: Lang.t("Good to know")
        SegItem {
            icon: "keyboard"
            hue: 1
            lobes: 4
            title: Lang.t("Switch from the keyboard")
            description: Lang.t("Super + Alt + S moves to the next style.")
        }
        SegItem {
            icon: "minimize"
            hue: 2
            lobes: 8
            title: Lang.t("Minimise windows")
            description: Lang.t("Super + N hides the focused window; it stays in the taskbar or dock. Super + Shift + N brings the last one back.")
        }
    }
}
