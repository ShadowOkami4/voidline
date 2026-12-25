import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.applets
import qs.services
import qs.widgets

// What the bar shows, in the arrangement of the style: the surface and the
// parts on it. Bar.qml places it in a window at a screen edge; Settings and
// tests can place it elsewhere.
Item {
    id: body
    property var screen: null
    property var window: null
    property bool atBottom: Style.barEdge === "bottom"
    property real joins: 0
    property real slideBy: 0
    readonly property bool hovered: surfaceHover.hovered
    signal hover(bool on)
    readonly property alias surface: surface

    Rectangle {
        id: surface
        y: body.atBottom ? body.joins : 0
        width: parent.width
        height: Style.barHeight
        // Pills carry the colour themselves; between them the bar is clear.
        color: Style.winPills ? "transparent" : M3.Md.barColor
        transform: Translate { y: body.slideBy }
        HoverHandler { id: surfaceHover; onHoveredChanged: body.hover(hovered) }

        Loader {
            id: layoutLoader
            anchors.fill: parent
            sourceComponent: Style.winPills ? pillsLayout : Style.windows ? windowsLayout : (Style.macos ? macLayout : voidlineLayout)
        }
        // Text and symbols pick sharp, scalable glyphs when they are made
        // (Theme.scaledUp), so the Voidline bar is made anew at a new size.
        Connections {
            target: Style
            function onVoidScaleChanged() {
                if (!Style.voidline) return
                layoutLoader.active = false
                layoutLoader.active = true
            }
        }
    }


    // ---- Voidline: clock | launcher + workspaces | tray + status ----------
    Component {
        id: voidlineLayout
        // Laid out at the normal size, then scaled to the size picked.
        Item {
        Item {
            width: parent.width / Style.voidScale
            height: parent.height / Style.voidScale
            scale: Style.voidScale
            transformOrigin: Item.TopLeft
            // Enlarged or shrunk: sharp glyphs and pictures (Theme.scaledUp).
            readonly property bool sharpen: Style.voidScale !== 1
            BarGroup {
                anchors.left: parent.left
                anchors.leftMargin: 40
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "left" }
                WindowButtons { anchors.verticalCenter: parent.verticalCenter }
                BarWidgets { screen: body.screen; zone: "left"; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.centerIn: parent
                spacing: 10
                // The launcher: a pill in the primary colour.
                Pressable {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44; height: 30
                    restRadius: 15; pressedRadius: 10
                    color: selected ? M3.Md.primaryContainer : M3.Md.primary
                    tint: selected ? M3.Md.primaryContainerInk : M3.Md.primaryInk
                    selected: Shell.panel === "launcher"
                    label: Lang.t("Apps")
                    onClicked: Shell.toggle("launcher", body.screen)
                    Behavior on color { Tint {} }
                    MIcon { anchors.centerIn: parent; icon: "apps"; size: 20; color: parent.selected ? M3.Md.primaryContainerInk : M3.Md.primaryInk }
                }
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "center" }
                BarWidgets { screen: body.screen; zone: "center"; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.right: parent.right
                anchors.rightMargin: 36
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10
                IconBtn {
                    visible: Config.tabletMode
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "keyboard"
                    size: 30
                    selected: Config.onScreenKeyboard
                    label: Lang.t("On-screen keyboard")
                    onClicked: Config.onScreenKeyboard = !Config.onScreenKeyboard
                }
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "right" }
                BarWidgets { screen: body.screen; anchors.verticalCenter: parent.verticalCenter }
                Tray { window: body.window; anchors.verticalCenter: parent.verticalCenter }
                Status { screen: body.screen; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        }
    }

    // ---- Windows: centred start, search + tasks | tray, status, clock, bell --
    // Windows 11's layout in Material 3: a hairline on top, the start tile
    // in the primary container, a tonal search pill, apps in tonal cells
    // with a pill for running ones, the status symbols in one tonal pill.
    Component {
        id: windowsLayout
        Item {
            id: win
            readonly property bool leftAligned: Config.winAlign === "left"
            Rectangle {
                y: body.atBottom ? 0 : parent.height - 1
                width: parent.width; height: 1
                color: M3.Md.barPal.line
            }
            BarGroup {
                id: tasks
                // Centred like Windows 11, or on the left like Windows 10.
                // Placed by x: switching anchors back and forth gets stuck.
                x: win.leftAligned ? 10 : Math.round((parent.width - width) / 2)
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                StartTile { screen: body.screen; anchors.verticalCenter: parent.verticalCenter }
                SearchPill { visible: Style.winSize !== "small"; screen: body.screen; anchors.verticalCenter: parent.verticalCenter }
                TaskList { anchors.verticalCenter: parent.verticalCenter; cell: Style.taskCell; iconSize: Style.taskIconSize }
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "center" }
                BarWidgets { screen: body.screen; zone: "center"; contained: false; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.right: parent.right
                anchors.rightMargin: 4
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                IconBtn {
                    visible: Config.tabletMode
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "keyboard"
                    size: 30
                    selected: Config.onScreenKeyboard
                    label: Lang.t("On-screen keyboard")
                    onClicked: Config.onScreenKeyboard = !Config.onScreenKeyboard
                }
                BarWidgets { screen: body.screen; contained: false; bell: false; anchors.verticalCenter: parent.verticalCenter }
                Tray { window: body.window; anchors.verticalCenter: parent.verticalCenter }
                Status { screen: body.screen; contained: false; anchors.verticalCenter: parent.verticalCenter }
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "right" }
                Bell { visible: Config.bellZone === "right"; screen: body.screen; anchors.verticalCenter: parent.verticalCenter }
                Item { width: 8; height: 1 }
            }
            // Left of the buttons when they are centred, after them when
            // they sit on the left.
            BarGroup {
                x: win.leftAligned ? tasks.x + tasks.width + 16 : 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                Item { width: 8; height: 1 }
                WindowButtons { anchors.verticalCenter: parent.verticalCenter }
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "left" }
                BarWidgets { screen: body.screen; zone: "left"; contained: false; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    // ---- macOS: logo, focused app | workspaces | symbols, control centre, clock --
    Component {
        id: macLayout
        Item {
            BarGroup {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 18
                Pressable {
                    id: macStart
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28; height: 26
                    restRadius: 13
                    tint: M3.Md.barPal.ink
                    selected: Shell.panel === "launcher"
                    label: Lang.t("Apps")
                    onClicked: Shell.toggle("launcher", body.screen)
                    MIcon { anchors.centerIn: parent; visible: Config.startIcon === "symbol"; icon: "blur_on"; size: 18; color: M3.Md.barPal.ink }
                    LogoMark {
                        anchors.centerIn: parent
                        visible: Config.startIcon !== "symbol"
                        mono: Config.startIcon === "mono"
                        tint: M3.Md.barPal.ink
                        size: 18
                    }
                }
                WindowButtons { anchors.verticalCenter: parent.verticalCenter }
                M3.Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 420)
                    elide: Text.ElideRight
                    role: "labelLarge"
                    font.weight: Font.Bold
                    color: M3.Md.barPal.ink
                    text: Compositor.focusedWindow ? (Apps.forAppId(Compositor.focusedWindow.appId)?.name || Compositor.focusedWindow.title || Compositor.focusedWindow.appId) : Lang.t("Desktop")
                }
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "left" }
                BarWidgets { screen: body.screen; zone: "left"; contained: false; chipHeight: 26; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.centerIn: parent
                spacing: 10
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "center" }
                BarWidgets { screen: body.screen; zone: "center"; contained: false; chipHeight: 26; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 16
                IconBtn {
                    visible: Config.tabletMode
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "keyboard"
                    size: 30
                    selected: Config.onScreenKeyboard
                    label: Lang.t("On-screen keyboard")
                    onClicked: Config.onScreenKeyboard = !Config.onScreenKeyboard
                }
                BarWidgets { screen: body.screen; contained: false; chipHeight: 26; anchors.verticalCenter: parent.verticalCenter }
                Tray { window: body.window; anchors.verticalCenter: parent.verticalCenter }
                Status { screen: body.screen; contained: false; anchors.verticalCenter: parent.verticalCenter }
                ClockWorkspaces { monitor: body.screen?.name ?? ""; zone: "right" }
            }
        }
    }

    // ---- Windows, pills: three floating groups, each with what you put in it --
    Component {
        id: pillsLayout
        Item {
            id: pillsRow
            // Floating pills at the taskbar's height, 12 px off the edge.
            readonly property int pillHeight: Style.barHeight - 12
            Repeater {
                model: ["left", "center", "right"]
                Rectangle {
                    id: pill
                    required property string modelData
                    readonly property string side: modelData
                    readonly property var parts: Style.pills[side]
                    visible: parts.length > 0 || Widgets.inZone(side).length > 0
                    y: body.atBottom ? 0 : 12
                    height: pillsRow.pillHeight
                    width: pillContent.implicitWidth + (side === "center" ? 16 : 28)
                    x: side === "left" ? 12 : side === "right" ? pillsRow.width - width - 12 : Math.round((pillsRow.width - width) / 2)
                    radius: height / 2
                    color: M3.Md.barColor
                    border.width: 1
                    border.color: M3.Md.alpha(M3.Md.barPal.line, 0.6)
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Row {
                        id: pillContent
                        anchors.centerIn: parent
                        height: parent.height
                        spacing: Style.pillGap
                        Repeater {
                            model: pill.parts
                            Loader {
                                required property string modelData
                                anchors.verticalCenter: parent.verticalCenter
                                sourceComponent: ({ start: partStart, tasks: partTasks, workspaces: partWorkspaces, clock: partClock,
                                    tray: partTray, status: partStatus, windows: partWindows })[modelData] ?? null
                            }
                        }
                        BarWidgets { screen: body.screen; zone: pill.side; contained: false; bell: pill.side !== "right"; chipHeight: Math.min(30, pill.height - 8); anchors.verticalCenter: parent.verticalCenter }
                        Bell { visible: pill.side === "right" && Config.bellZone === "right"; screen: body.screen; anchors.verticalCenter: parent.verticalCenter }
                    }
                }
            }
        }
    }
    Component {
        id: partStart
        Row {
            spacing: 4
            StartTile { screen: body.screen; cell: Math.min(Style.startSize, Style.barHeight - 20); anchors.verticalCenter: parent.verticalCenter }
            SearchPill { visible: Style.winSize !== "small"; screen: body.screen; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    Component { id: partTasks; TaskList { cell: Math.min(Style.taskCell, Style.barHeight - 20); iconSize: Style.taskIconSize } }
    Component { id: partWorkspaces; Workspaces { outputName: body.screen?.name ?? ""; implicitHeight: 28 } }
    Component { id: partClock; Clock { layout: Style.clockLayout } }
    Component { id: partTray; Tray { window: body.window } }
    Component { id: partStatus; Status { screen: body.screen; contained: false } }
    Component { id: partWindows; WindowButtons {} }
}
