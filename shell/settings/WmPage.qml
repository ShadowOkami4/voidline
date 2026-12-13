import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Window-manager settings: a switch, a live preview of the desktop, and the
// settings in short tabs (look, motion, input, gestures or Niri's extras).
ColumnLayout {
    id: page
    spacing: 18

    readonly property bool hypr: Compositor.name === "hyprland"
    readonly property bool niri: Compositor.name === "niri"
    readonly property string wmName: hypr ? "Hyprland" : (niri ? "Niri" : "")
    readonly property var d: Config.desktop
    readonly property bool live: d.managed
    readonly property string borderMode: WmConfig.borderMode
    property int tab: 0

    // A slim row: name, slider, value. Several sit in one settings row.
    component Slim: RowLayout {
        id: slim
        property string name
        property real from: 0
        property real to: 40
        property real step: 1
        property real value: 0
        property string suffix: " px"
        signal changed(real value)
        Layout.fillWidth: true
        spacing: 14
        Label {
            Layout.preferredWidth: 150
            text: slim.name
            color: Theme.inkMuted
            elide: Text.ElideRight
        }
        ExpSlider {
            Layout.fillWidth: true
            implicitHeight: 28
            label: slim.name
            value: (slim.value - slim.from) / (slim.to - slim.from)
            onMoved: v => slim.changed(Math.round((slim.from + v * (slim.to - slim.from)) / slim.step) * slim.step)
        }
        Label {
            Layout.preferredWidth: 52
            horizontalAlignment: Text.AlignRight
            text: Math.round(slim.value) + slim.suffix
            font.weight: Font.Black
            color: Theme.primary
        }
    }

    Label {
        Layout.fillWidth: true
        visible: !Compositor.supported
        wrapMode: Text.Wrap
        color: Theme.inkMuted
        text: Lang.t("No supported window manager is running. Start Voidline inside Hyprland or Niri to change these settings.")
    }

    // ---- master switch ---------------------------------------------------------
    Pressable {
        visible: Compositor.supported
        Layout.fillWidth: true
        implicitHeight: 72
        color: page.live ? Theme.primaryContainer : Theme.surfaceContainerHigh
        restRadius: page.live ? Theme.cornerXXL : Theme.cornerXL
        pressedRadius: Theme.cornerL
        Behavior on color { Tint {} }
        onClicked: page.d.managed = !page.d.managed

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 22
            anchors.rightMargin: 22
            spacing: 16
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Label {
                    Layout.fillWidth: true
                    text: Lang.t("Let Voidline manage ") + page.wmName
                    font.pixelSize: Theme.textTitle + 2
                    font.weight: Font.Black
                    color: page.live ? Theme.inkOnPrimaryContainer : Theme.ink
                }
                Label {
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    font.pixelSize: Theme.textLabel
                    color: page.live ? Theme.inkOnPrimaryContainer : Theme.inkMuted
                    opacity: 0.85
                    text: page.live ? Lang.t("These settings override your own ") + (page.hypr ? "hyprland.lua" : "config.kdl") + "."
                        : Lang.t("Off: your own ") + (page.hypr ? "hyprland.lua" : "config.kdl") + Lang.t(" decides everything on this page.")
                }
            }
            Toggle { checked: page.live; onToggled: v => page.d.managed = v }
        }
    }

    ColumnLayout {
        visible: Compositor.supported
        Layout.fillWidth: true
        spacing: 18
        enabled: page.live
        opacity: page.live ? 1 : 0.45
        Behavior on opacity { Fade {} }

        // ---- preview: the desktop drawn with these settings -------------------------
        Rectangle {
            id: preview
            Layout.fillWidth: true
            implicitHeight: 220
            radius: Theme.cornerXL
            color: Theme.surfaceContainer
            clip: true

            readonly property real k: 0.5
            readonly property real gap: Math.max(0, page.d.gaps * k)
            readonly property real inner: page.hypr && page.d.windowGaps >= 0 ? page.d.windowGaps * k : gap
            readonly property real line: page.d.border > 0 ? Math.max(1.5, page.d.border * k) : 0
            readonly property real round: page.d.rounding * k
            readonly property real barH: 18
            readonly property bool shadows: page.hypr && Config.hyprland.shadows
            readonly property bool dim: page.hypr && Config.hyprland.dimInactive
            function previewColours(list) {
                const stops = page.niri && list.length > 2 ? [list[0], list[list.length-1]] : list
                return stops.map(c => "#" + c)
            }
            readonly property var focusedColours: page.borderMode === "theme" ? [Theme.primary]
                : (page.borderMode === "custom" ? previewColours(WmConfig.borderList) : ["#33ccff", "#00ff99"])
            readonly property var otherColours: page.borderMode === "theme" ? [Theme.outlineVariant]
                : (page.borderMode === "custom" ? previewColours(WmConfig.othersList) : ["#595959"])

            // The window animation: replayed on a change, and over and over
            // while the Motion tab is open.
            readonly property string motion: !page.d.animations ? "off" : (page.hypr ? Config.hyprland.animStyle : "smooth")
            readonly property real pace: page.hypr ? (({ slow: 1.6, fast: 0.6 })[Config.hyprland.animSpeed] ?? 1) : 1
            signal replay()
            onMotionChanged: replay()
            onPaceChanged: replay()
            Timer {
                running: page.tab === 1 && preview.motion !== "off" && preview.visible
                repeat: true
                interval: 2600 * preview.pace
                onTriggered: preview.replay()
            }

            // Your wallpaper behind it all.
            Image {
                anchors.fill: parent
                source: Config.wallpaper.length > 0 ? "file://" + Config.wallpaperPath : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 640
                asynchronous: true
                opacity: 0.85
            }
            Rectangle {
                width: parent.width
                height: preview.barH
                color: Style.barColor
                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: 5
                        Rectangle { required property int index; width: index === 0 ? 12 : 4; height: 4; radius: 2; color: index === 0 ? Theme.primary : Theme.outlineVariant }
                    }
                }
            }

            Repeater {
                model: [
                    { x: 0, y: 0, w: 0.55, h: 1, focused: true, icon: "terminal" },
                    { x: 0.55, y: 0, w: 0.45, h: 0.5, focused: false, icon: "folder" },
                    { x: 0.55, y: 0.5, w: 0.45, h: 0.5, focused: false, icon: "music_note" }
                ]
                Item {
                    id: win
                    required property var modelData
                    required property int index
                    readonly property real areaW: preview.width - 2 * preview.gap
                    readonly property real areaH: preview.height - preview.barH - 2 * preview.gap
                    readonly property real r: Math.min(preview.round, height / 2)
                    x: preview.gap + modelData.x * areaW + (modelData.x > 0 ? preview.inner / 2 : 0)
                    y: preview.barH + preview.gap + modelData.y * areaH + (modelData.y > 0 ? preview.inner / 2 : 0)
                    width: modelData.w * areaW - (modelData.x > 0 || modelData.w < 1 ? preview.inner / 2 : 0)
                    height: modelData.h * areaH - (modelData.h < 1 ? preview.inner / 2 : 0)
                    opacity: (modelData.focused || !preview.dim ? 1 : 0.78) * show.fade
                    Behavior on x { Spring {} }
                    Behavior on y { Spring {} }
                    Behavior on width { Spring {} }
                    Behavior on height { Spring {} }

                    QtObject {
                        id: show
                        property real t: 1
                        readonly property string m: preview.motion
                        readonly property real from: ({ pop: 0.6, bouncy: 0.7, smooth: 0.9, fast: 0.9 })[m] ?? 1
                        readonly property real fade: m === "slide" || m === "unfold" ? Math.min(1, t * 3) : Math.min(1, t * 1.4)
                        readonly property real scale: from + (1 - from) * t
                        readonly property real sy: m === "unfold" ? t : 1
                        readonly property real dx: m === "slide" ? (1 - t) * (win.modelData.x > 0 ? 1 : -1) * win.width * 0.6 : 0
                    }
                    SequentialAnimation {
                        id: opening
                        PropertyAction { target: show; property: "t"; value: 0 }
                        PauseAnimation { duration: 120 + win.index * 140 * preview.pace }
                        NumberAnimation {
                            target: show; property: "t"; from: 0; to: 1
                            duration: (preview.motion === "fast" ? 220 : 480) * preview.pace
                            easing.type: preview.motion === "pop" || preview.motion === "bouncy" ? Easing.OutBack : Easing.OutCubic
                            easing.overshoot: preview.motion === "bouncy" ? 3.2 : 1.8
                        }
                    }
                    Connections {
                        target: preview
                        function onReplay() { if (preview.motion !== "off") opening.restart() }
                    }
                    transform: [
                        Scale { origin.x: win.width / 2; origin.y: win.height / 2; xScale: show.scale; yScale: show.scale * show.sy },
                        Translate { x: show.dx }
                    ]

                    Rectangle {
                        id: body
                        anchors.fill: parent
                        anchors.margins: preview.line / 2
                        radius: Math.max(0, win.r - preview.line / 2)
                        color: Theme.alpha(Theme.surfaceContainerHigh, 0.94)
                        layer.enabled: preview.shadows
                        layer.effect: MultiEffect {
                            shadowEnabled: true
                            shadowBlur: 0.8
                            shadowOpacity: 0.55
                            shadowVerticalOffset: 3
                        }
                    }
                    GradientFrame {
                        visible: preview.line > 0
                        anchors.fill: parent
                        colors: win.modelData.focused ? preview.focusedColours : preview.otherColours
                        angle: page.borderMode !== "custom" ? 45 : (win.modelData.focused ? page.d.borderAngle : page.d.borderOthersAngle)
                        line: preview.line
                        radius: win.r
                    }
                    MIcon {
                        x: 10 + preview.line
                        y: 8 + preview.line
                        icon: win.modelData.icon
                        size: 16
                        color: win.modelData.focused ? Theme.primary : Theme.inkMuted
                    }
                    Column {
                        x: 10 + preview.line
                        y: 32 + preview.line
                        spacing: 6
                        Repeater {
                            model: win.modelData.h < 1 ? 2 : 5
                            Rectangle {
                                required property int index
                                width: (win.width - 20 - 2 * preview.line) * [0.8, 0.55, 0.7, 0.4, 0.6][index]
                                height: 5
                                radius: 3
                                color: Theme.alpha(Theme.ink, 0.12)
                            }
                        }
                    }
                }
            }

            IconBtn {
                visible: preview.motion !== "off"
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.margins: 10
                icon: "replay"
                size: 34
                iconSize: 18
                tonal: true
                label: Lang.t("Play the window animation")
                onClicked: preview.replay()
            }
        }

        // ---- tabs ----------------------------------------------------------------------
        Choice {
            Layout.fillWidth: true
            implicitHeight: 46
            value: page.tab
            options: [
                { value: 0, label: Lang.t("Look") },
                { value: 1, label: Lang.t("Motion") },
                { value: 2, label: Lang.t("Input") },
                { value: 3, label: page.niri ? "Niri" : Lang.t("Gestures") }
            ]
            onPicked: v => page.tab = v
        }

        StackLayout {
            Layout.fillWidth: true
            currentIndex: page.tab
            // Only as tall as the tab shown.
            Layout.preferredHeight: children[currentIndex] ? children[currentIndex].implicitHeight : 0

            // ---- look --------------------------------------------------------------------
            ColumnLayout {
                spacing: 18
                SegGroup {
                    title: Lang.t("Windows##wm")
                    SegItem {
                        visible: page.hypr
                        icon: "view_quilt"
                        hue: 4
                        lobes: 8
                        title: "Layout"
                        description: Config.hyprland.layout === "master" ? Lang.t("One main window with a stack beside it.")
                            : (Config.hyprland.layout === "scrolling" ? Lang.t("Columns on an endless strip, like Niri.")
                                : Lang.t("Each new window splits the focused one."))
                        Choice {
                            segmentWidth: 96
                            value: Config.hyprland.layout
                            options: [{ value: "dwindle", label: "Dwindle" }, { value: "master", label: "Master" }, { value: "scrolling", label: "Scrolling" }]
                            onPicked: v => Config.hyprland.layout = v
                        }
                    }
                    SegItem {
                        icon: "fit_screen"
                        hue: 0
                        lobes: 4
                        title: Lang.t("Spacing and corners")
                        extra: ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 10
                            Slim {
                                name: page.hypr ? Lang.t("Screen edge") : Lang.t("Gaps")
                                value: page.d.gaps
                                onChanged: v => page.d.gaps = v
                            }
                            Slim {
                                visible: page.hypr
                                name: Lang.t("Between windows")
                                step: 2
                                value: page.d.windowGaps >= 0 ? page.d.windowGaps : page.d.gaps
                                onChanged: v => page.d.windowGaps = v
                            }
                            Slim {
                                name: Lang.t("Corner rounding")
                                to: 30
                                value: page.d.rounding
                                onChanged: v => page.d.rounding = v
                            }
                        }
                    }
                    SegItem {
                        icon: "border_style"
                        hue: 3
                        lobes: 5
                        title: page.niri ? Lang.t("Focus ring") : Lang.t("Border")
                        description: page.borderMode === "theme" ? Lang.t("The accent colour for the focused window.")
                            : page.borderMode === "custom" ? (page.niri ? Lang.t("Niri uses the first and last colours of each gradient.") : Lang.t("Your own colours; two or three make a gradient."))
                            : (page.niri ? Lang.t("Use the colours from config.kdl.") : Lang.t("The colours from your hyprland.lua."))
                        Choice {
                            segmentWidth: 90
                            value: page.borderMode
                            options: [{ value: "theme", label: Lang.t("Theme") }, { value: "custom", label: Lang.t("Own") }, { value: "wm", label: page.wmName }]
                            onPicked: v => { page.d.borderColours = v; page.d.themedBorders = v === "theme" }
                        }
                        extra: ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 14
                            Slim {
                                name: Lang.t("Width")
                                to: 8
                                value: page.d.border
                                onChanged: v => page.d.border = v
                            }
                            BorderColours {
                                maxColours: page.niri ? 2 : 3
                                visible: page.borderMode === "custom" && page.d.border > 0
                                Layout.fillWidth: true
                            }
                        }
                    }
                }
                SegGroup {
                    visible: page.hypr
                    title: Lang.t("Effects")
                    SegItem {
                        icon: "blur_on"
                        hue: 5
                        lobes: 0
                        title: Lang.t("Blur")
                        description: Lang.t("Blur what is behind transparent windows.")
                        Toggle { checked: Config.hyprland.blur; onToggled: v => Config.hyprland.blur = v }
                    }
                    SegItem {
                        icon: "ev_shadow"
                        hue: 0
                        lobes: 4
                        title: Lang.t("Shadows")
                        Toggle { checked: Config.hyprland.shadows; onToggled: v => Config.hyprland.shadows = v }
                    }
                    SegItem {
                        icon: "opacity"
                        hue: 1
                        lobes: 5
                        title: Lang.t("Dim unfocused windows")
                        Toggle { checked: Config.hyprland.dimInactive; onToggled: v => Config.hyprland.dimInactive = v }
                    }
                    SegItem {
                        icon: "display_settings"
                        hue: 2
                        lobes: 8
                        title: Lang.t("Adaptive sync (VRR)")
                        description: Lang.t("Let the display follow the frame rate on screens that support it.")
                        Toggle { checked: Config.hyprland.vrr; onToggled: v => Config.hyprland.vrr = v }
                    }
                }
            }

            // ---- motion ------------------------------------------------------------------
            ColumnLayout {
                spacing: 18
                SegGroup {
                    SegItem {
                        icon: "animation"
                        hue: 4
                        lobes: 8
                        title: Lang.t("Window animations")
                        description: page.niri ? Lang.t("Switching this on only works if your config.kdl does not turn animations off.")
                            : Lang.t("How windows open, close and move, and how workspaces change.")
                        Toggle { checked: page.d.animations; onToggled: v => page.d.animations = v }
                    }
                    SegItem {
                        visible: page.hypr && page.d.animations
                        icon: "auto_awesome"
                        hue: 1
                        lobes: 5
                        title: Lang.t("Style")
                        extra: GridLayout {
                            Layout.fillWidth: true
                            columns: 4
                            columnSpacing: 8
                            rowSpacing: 8
                            Repeater {
                                model: [
                                    { value: "own", icon: "description", label: Lang.t("From hyprland.lua") },
                                    { value: "smooth", icon: "waves", label: Lang.t("Smooth") },
                                    { value: "pop", icon: "bubble_chart", label: Lang.t("Pop") },
                                    { value: "slide", icon: "swipe_right", label: Lang.t("Slide") },
                                    { value: "fade", icon: "gradient", label: Lang.t("Fade") },
                                    { value: "bouncy", icon: "sports_basketball", label: Lang.t("Bouncy") },
                                    { value: "unfold", icon: "unfold_more", label: Lang.t("Unfold") },
                                    { value: "fast", icon: "bolt", label: Lang.t("Fast") }
                                ]
                                Pressable {
                                    id: tile
                                    required property var modelData
                                    readonly property bool current: Config.hyprland.animStyle === modelData.value
                                    Layout.fillWidth: true
                                    Layout.preferredWidth: 1
                                    implicitHeight: 72
                                    color: current ? Theme.primary : Theme.surfaceContainerHighest
                                    tint: current ? Theme.inkOnPrimary : Theme.ink
                                    restRadius: current ? Theme.cornerXL : Theme.cornerM
                                    role: Accessible.RadioButton
                                    checkable: true
                                    selected: current
                                    label: modelData.label
                                    Behavior on color { Tint {} }
                                    onClicked: { Config.hyprland.animStyle = modelData.value; preview.replay() }
                                    Column {
                                        anchors.centerIn: parent
                                        width: parent.width - 12
                                        spacing: 4
                                        MIcon {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            icon: tile.modelData.icon
                                            size: 22
                                            color: tile.current ? Theme.inkOnPrimary : Theme.primary
                                        }
                                        Label {
                                            width: parent.width
                                            horizontalAlignment: Text.AlignHCenter
                                            elide: Text.ElideRight
                                            text: tile.modelData.label
                                            font.pixelSize: Theme.textLabel
                                            font.weight: Font.DemiBold
                                            color: tile.current ? Theme.inkOnPrimary : Theme.ink
                                        }
                                    }
                                }
                            }
                        }
                    }
                    SegItem {
                        visible: page.hypr && page.d.animations && Config.hyprland.animStyle !== "own"
                        icon: "speed"
                        hue: 2
                        lobes: 0
                        title: Lang.t("Speed")
                        Choice {
                            segmentWidth: 84
                            value: Config.hyprland.animSpeed
                            options: [{ value: "slow", label: Lang.t("Slow") }, { value: "normal", label: Lang.t("Normal") }, { value: "fast", label: Lang.t("Fast") }]
                            onPicked: v => Config.hyprland.animSpeed = v
                        }
                    }
                }
            }

            // ---- input -------------------------------------------------------------------
            ColumnLayout {
                spacing: 18
            SegGroup {
                title: Lang.t("Keyboard and pointer")
                SegItem {
                    icon: "keyboard"
                    hue: 5
                    lobes: 4
                    title: Lang.t("Keyboard layout")
                    description: Lang.t("XKB layout code such as us, de or us,de. Empty keeps your current one.")
                    Rectangle {
                        width: 150
                        height: 44
                        radius: layoutField.activeFocus ? Theme.cornerM : height / 2
                        color: Theme.surfaceContainerHighest
                        border.width: layoutField.activeFocus ? 2 : 0
                        border.color: Theme.primary
                        Behavior on radius { Spring {} }
                        TextInput {
                            id: layoutField
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 16
                            verticalAlignment: TextInput.AlignVCenter
                            text: page.d.kbLayout
                            color: Theme.ink
                            selectionColor: Theme.primaryContainer
                            font.family: Theme.font
                            font.features: ({ "liga": 0, "clig": 0 })
                            font.pixelSize: Theme.textBody
                            clip: true
                            validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9_,]*/ }
                            onEditingFinished: page.d.kbLayout = text.trim()
                        }
                    }
                }
                SliderItem {
                    icon: "speed"
                    hue: 0
                    lobes: 0
                    title: Lang.t("Pointer speed")
                    from: -1; to: 1; step: 0.05; decimals: 2
                    value: page.d.pointerSpeed
                    onChanged: v => page.d.pointerSpeed = v
                }
                SegItem {
                    icon: "touch_app"
                    hue: 1
                    lobes: 8
                    title: Lang.t("Tap to click")
                    description: page.niri ? Lang.t("Niri: can be switched on here, but not off if config.kdl enables it.") : ""
                    Toggle { checked: page.d.tapToClick; onToggled: v => page.d.tapToClick = v }
                }
                SegItem {
                    icon: "swipe_vertical"
                    hue: 2
                    lobes: 4
                    title: Lang.t("Natural scrolling")
                    description: page.niri ? Lang.t("Niri: can be switched on here, but not off if config.kdl enables it.") : Lang.t("Touchpad content follows your fingers.")
                    Toggle { checked: page.d.naturalScroll; onToggled: v => page.d.naturalScroll = v }
                }
                SegItem {
                    icon: "ads_click"
                    hue: 3
                    lobes: 5
                    title: Lang.t("Focus follows the pointer")
                    description: Lang.t("The window under the pointer gets keyboard focus.")
                    Toggle { checked: page.d.focusFollowsMouse; onToggled: v => page.d.focusFollowsMouse = v }
                }
                SegItem {
                    visible: page.niri && page.d.focusFollowsMouse
                    title: Lang.t("Limit scrolling on focus")
                    description: Lang.t("Limit how far Niri may scroll to focus a window. Turn off to use your configuration.")
                    icon: "swap_horiz"
                    Toggle { checked: Config.niri.focusScroll >= 0; onToggled: v => Config.niri.focusScroll = v ? 33 : -1 }
                }
                SliderItem {
                    visible: page.niri && page.d.focusFollowsMouse && Config.niri.focusScroll >= 0
                    title: Lang.t("Maximum scroll distance")
                    description: Lang.t("At 0% only fully visible windows receive focus.")
                    icon: "straighten"
                    suffix: "%"
                    value: Math.max(0, Math.min(100, Config.niri.focusScroll))
                    onChanged: v => Config.niri.focusScroll = v
                }
            }

            }

            // ---- gestures (Hyprland) or Niri's extras --------------------------------------
            ColumnLayout {
                spacing: 18
            SegGroup {
                visible: page.hypr
                title: Lang.t("Touchpad gestures")
                SegItem {
                    icon: "swipe"
                    hue: 3
                    lobes: 0
                    title: Lang.t("Fingers")
                    description: Lang.t("How many fingers a swipe needs.")
                    Choice {
                        value: Config.hyprland.gestureFingers
                        options: [{ value: 3, label: Lang.t("Three") }, { value: 4, label: Lang.t("Four") }]
                        onPicked: v => Config.hyprland.gestureFingers = v
                    }
                }
                SegItem {
                    icon: "swipe_left"
                    hue: 4
                    lobes: 4
                    title: Lang.t("Swipe sideways")
                    description: Keybinds.gestureTaken("horizontal") ? Lang.t("Set in your own hyprland.lua, which stays in charge.")
                        : Lang.t("Moves between workspaces; the windows follow your fingers.")
                    Toggle { enabled: !Keybinds.gestureTaken("horizontal"); opacity: enabled ? 1 : 0.5; checked: Config.hyprland.gestureWorkspaces; onToggled: v => Config.hyprland.gestureWorkspaces = v }
                }
                SegItem {
                    icon: "swipe_up"
                    hue: 5
                    lobes: 8
                    title: Lang.t("Swipe up")
                    description: Keybinds.gestureTaken("up") ? Lang.t("Set in your own hyprland.lua, which stays in charge.") : ""
                    Dropdown {
                        width: 220
                        value: Config.hyprland.gestureUp
                        options: Keybinds.gestureActions
                        onPicked: v => Config.hyprland.gestureUp = v
                    }
                }
                SegItem {
                    icon: "swipe_down"
                    hue: 0
                    lobes: 5
                    title: Lang.t("Swipe down")
                    description: Keybinds.gestureTaken("down") ? Lang.t("Set in your own hyprland.lua, which stays in charge.") : ""
                    Dropdown {
                        width: 220
                        value: Config.hyprland.gestureDown
                        options: Keybinds.gestureActions
                        onPicked: v => Config.hyprland.gestureDown = v
                    }
                }
            }

            SegGroup {
                visible: page.niri
                title: "Niri"
                SegItem {
                    icon: "web_asset_off"
                    hue: 4
                    lobes: 8
                    title: Lang.t("Hide app title bars")
                    description: Lang.t("Ask apps not to draw their own title bar and buttons. Applies to newly opened windows.")
                    Toggle { checked: Config.niri.hideTitleBars; onToggled: v => Config.niri.hideTitleBars = v }
                }
                SegItem {
                    icon: "width_normal"
                    hue: 5
                    lobes: 4
                    title: Lang.t("New window width")
                    description: Lang.t("Share of the screen a new column takes.")
                    extra: Choice {
                        Layout.fillWidth: true
                        value: Config.niri.columnWidth
                        options: [
                            { value: 0.33, label: Lang.t("Third") },
                            { value: 0.5, label: Lang.t("Half") },
                            { value: 0.67, label: Lang.t("Two thirds") },
                            { value: 1.0, label: Lang.t("Full") }
                        ]
                        onPicked: v => Config.niri.columnWidth = v
                    }
                }
                SegItem {
                    icon: "align_horizontal_center"
                    hue: 0
                    lobes: 0
                    title: Lang.t("Centre the focused column")
                    extra: Choice {
                        Layout.fillWidth: true
                        value: Config.niri.centerColumn
                        options: [
                            { value: "never", label: Lang.t("Never") },
                            { value: "on-overflow", label: Lang.t("When it overflows") },
                            { value: "always", label: Lang.t("Always") }
                        ]
                        onPicked: v => Config.niri.centerColumn = v
                    }
                }
            }
            }
        }
    }
}
