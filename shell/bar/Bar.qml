import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.applets
import qs.widgets

// One bar window per screen. The arrangement inside depends on the style.
PanelWindow {
    id: bar

    readonly property bool bottom: Style.barEdge === "bottom"
    readonly property int joins: Style.framed ? Style.frameRadius : 0

    anchors {
        top: !bottom
        bottom: bottom
        left: true
        right: true
    }
    implicitHeight: Style.barHeight + joins
    // A bar that hides itself keeps no room for itself: windows use the
    // whole screen and it comes up over them.
    exclusiveZone: Style.barAutoHide ? 0 : Style.barHeight
    color: "transparent"
    WlrLayershell.namespace: "voidline-bar"
    WlrLayershell.layer: WlrLayer.Top
    // Only the bar itself takes input; the join area below is click-through.
    // Hidden, only a thin strip at the edge notices the pointer.
    mask: Region { item: hit }
    // Leave the transparent span between the corner joins unblurred.
    // The painted surface slides independently of the input strip.
    BackgroundEffect.blurRegion: Region {
        y: Math.round(surface.y + bar.slideBy)
        width: Config.barBlur ? bar.width : 0
        height: Style.barHeight
    }

    // Auto-hide (Windows style): out of sight but for a thin line, up when
    // the pointer reaches the edge, down again a moment after it leaves,
    // and up as long as a panel from it is open.
    property bool reached: false
    readonly property bool tucked: Style.barAutoHide && !reached && Shell.panel === ""
    property real tuck: tucked ? Style.barHeight - 2 : 0
    Behavior on tuck { NumberAnimation { duration: bar.tucked ? 260 : 180; easing.type: Easing.OutCubic } }
    Timer {
        id: leave
        interval: 700
        onTriggered: bar.reached = false
    }
    function hover(on) {
        if (on) { leave.stop(); reached = true }
        else if (!surfaceHover.hovered && !edgeHover.hovered) leave.restart()
    }
    // What takes input: the bar, or while it is hidden a thin strip at the edge.
    Item {
        id: hit
        y: bar.tucked ? (bar.bottom ? bar.height - 3 : 0) : surface.y
        width: parent.width
        height: bar.tucked ? 3 : Style.barHeight
        HoverHandler { id: edgeHover; onHoveredChanged: bar.hover(hovered) }
    }

    // Style changes slide the bar out over its edge and the new one in.
    readonly property real slideBy: (bar.bottom ? 1 : -1) * (Style.slide * (Style.barHeight + joins + 4) + tuck)

    Rectangle {
        id: surface
        y: bar.bottom ? bar.joins : 0
        width: parent.width
        height: Style.barHeight
        color: Style.barColor
        transform: Translate { y: bar.slideBy }
        HoverHandler { id: surfaceHover; onHoveredChanged: bar.hover(hovered) }

        Loader {
            id: layoutLoader
            anchors.fill: parent
            sourceComponent: Style.windows ? windowsLayout : (Style.macos ? macLayout : voidlineLayout)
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

    // Voidline: the bar curves into the screen frame at both ends.
    ConcaveJoin {
        visible: Style.framed
        x: Style.frameWidth
        y: Style.barHeight
        corner: "tl"
        fill: Style.barColor
        transform: Translate { y: bar.slideBy }
    }
    ConcaveJoin {
        visible: Style.framed
        x: parent.width - width - Style.frameWidth
        y: Style.barHeight
        corner: "tr"
        fill: Style.barColor
        transform: Translate { y: bar.slideBy }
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
                anchors.leftMargin: 22
                anchors.verticalCenter: parent.verticalCenter
                spacing: 16
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "left" }
                WindowButtons { anchors.verticalCenter: parent.verticalCenter }
                BarWidgets { screen: bar.screen; zone: "left"; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.centerIn: parent
                spacing: 8
                IconBtn {
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "apps"
                    size: 30
                    selected: Shell.panel === "launcher"
                    label: Lang.t("Apps")
                    onClicked: Shell.toggle("launcher", bar.screen)
                }
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "center" }
                BarWidgets { screen: bar.screen; zone: "center"; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.right: parent.right
                anchors.rightMargin: 16
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                IconBtn {
                    visible: Config.tabletMode
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "keyboard"
                    size: 30
                    selected: Config.onScreenKeyboard
                    label: Lang.t("On-screen keyboard")
                    onClicked: Config.onScreenKeyboard = !Config.onScreenKeyboard
                }
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "right" }
                BarWidgets { screen: bar.screen; anchors.verticalCenter: parent.verticalCenter }
                Tray { window: bar; anchors.verticalCenter: parent.verticalCenter }
                Status { screen: bar.screen; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        }
    }

    // ---- Windows: centred start + tasks | tray, status, clock -------------
    Component {
        id: windowsLayout
        Item {
            id: win
            readonly property bool leftAligned: Config.winAlign === "left"
            BarGroup {
                id: tasks
                // Centred like Windows 11, or on the left like Windows 10.
                // Placed by x: switching anchors back and forth gets stuck.
                x: win.leftAligned ? 10 : Math.round((parent.width - width) / 2)
                Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                IconBtn {
                    id: winStart
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Config.startIcon === "symbol" ? "grid_view" : ""
                    size: Style.startSize
                    iconSize: Style.startIconSize
                    LogoMark {
                        anchors.centerIn: parent
                        visible: Config.startIcon !== "symbol"
                        mono: Config.startIcon === "mono"
                        size: Math.round(winStart.iconSize * 1.35)
                    }
                    restRadius: Theme.cornerM
                    selected: Shell.panel === "launcher"
                    label: Lang.t("Apps")
                    onClicked: Shell.toggle("launcher", bar.screen)
                }
                TaskList { anchors.verticalCenter: parent.verticalCenter; cell: Style.taskCell; iconSize: Style.taskIconSize }
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "center" }
                BarWidgets { screen: bar.screen; zone: "center"; contained: false; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.right: parent.right
                anchors.rightMargin: 14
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
                BarWidgets { screen: bar.screen; contained: false; anchors.verticalCenter: parent.verticalCenter }
                Tray { window: bar; anchors.verticalCenter: parent.verticalCenter }
                Status { screen: bar.screen; contained: false; anchors.verticalCenter: parent.verticalCenter }
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "right" }
            }
            // Left of the buttons when they are centred, after them when
            // they sit on the left.
            BarGroup {
                x: win.leftAligned ? tasks.x + tasks.width + 16 : 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                WindowButtons { anchors.verticalCenter: parent.verticalCenter }
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "left" }
                BarWidgets { screen: bar.screen; zone: "left"; contained: false; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }

    // ---- macOS: logo, focused app | workspaces | tray, status, clock ------
    Component {
        id: macLayout
        Item {
            BarGroup {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                IconBtn {
                    id: macStart
                    anchors.verticalCenter: parent.verticalCenter
                    icon: Config.startIcon === "symbol" ? "blur_on" : ""
                    size: 26
                    LogoMark {
                        anchors.centerIn: parent
                        visible: Config.startIcon !== "symbol"
                        mono: Config.startIcon === "mono"
                        size: 22
                    }
                    selected: Shell.panel === "launcher"
                    label: Lang.t("Apps")
                    onClicked: Shell.toggle("launcher", bar.screen)
                }
                WindowButtons { anchors.verticalCenter: parent.verticalCenter }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 420)
                    text: Compositor.focusedWindow ? (Compositor.focusedWindow.title || Compositor.focusedWindow.appId) : Lang.t("Desktop")
                    font.pixelSize: 13
                    font.weight: Font.Bold
                }
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "left" }
                BarWidgets { screen: bar.screen; zone: "left"; contained: false; chipHeight: 26; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.centerIn: parent
                spacing: 10
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "center" }
                BarWidgets { screen: bar.screen; zone: "center"; contained: false; chipHeight: 26; anchors.verticalCenter: parent.verticalCenter }
            }
            BarGroup {
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                IconBtn {
                    visible: Config.tabletMode
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "keyboard"
                    size: 30
                    selected: Config.onScreenKeyboard
                    label: Lang.t("On-screen keyboard")
                    onClicked: Config.onScreenKeyboard = !Config.onScreenKeyboard
                }
                BarWidgets { screen: bar.screen; contained: false; chipHeight: 26; anchors.verticalCenter: parent.verticalCenter }
                Tray { window: bar; anchors.verticalCenter: parent.verticalCenter }
                Status { screen: bar.screen; contained: false; implicitHeight: 26; anchors.verticalCenter: parent.verticalCenter }
                ClockWorkspaces { monitor: bar.screen?.name ?? ""; zone: "right" }
            }
        }
    }
}
