import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Window-manager settings. The shared part looks the same on every
// compositor; below it are the extras of the one that is running.
ColumnLayout {
    id: page
    spacing: 24

    readonly property bool hypr: Compositor.name === "hyprland"
    readonly property bool niri: Compositor.name === "niri"
    readonly property string wmName: hypr ? "Hyprland" : (niri ? "Niri" : "")
    readonly property var d: Config.desktop
    readonly property bool live: d.managed
    readonly property string borderMode: WmConfig.borderMode
    readonly property var activeList: WmConfig.borderList.map(c => "#" + c)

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
        implicitHeight: 92
        color: page.live ? Theme.primaryContainer : Theme.surfaceContainerHigh
        restRadius: page.live ? Theme.cornerXXL : Theme.cornerXL
        pressedRadius: Theme.cornerL
        Behavior on color { Tint {} }
        onClicked: page.d.managed = !page.d.managed

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 24
            spacing: 16
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    text: Lang.t("Let Voidline manage ") + page.wmName
                    font.pixelSize: Theme.textTitle + 4
                    font.weight: Font.Black
                    color: page.live ? Theme.inkOnPrimaryContainer : Theme.ink
                }
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.textLabel + 1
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
        spacing: 24
        enabled: page.live
        opacity: page.live ? 1 : 0.45
        Behavior on opacity { Fade {} }

        // ---- preview: three windows drawn with the settings below -----------------
        Rectangle {
            id: preview
            Layout.fillWidth: true
            implicitHeight: 230
            radius: Theme.cornerXL
            clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.surfaceContainer }
                GradientStop { position: 1; color: Theme.alpha(Theme.primaryContainer, 0.9) }
            }

            // The preview is a small desktop, about half size.
            readonly property real k: 0.6
            readonly property real gap: Math.max(0, page.d.gaps * k)
            readonly property real inner: page.hypr && page.d.windowGaps >= 0 ? page.d.windowGaps * k : gap
            readonly property real line: page.d.border > 0 ? Math.max(1, page.d.border * k) : 0
            readonly property real round: page.d.rounding * k
            readonly property real barH: 22   // a sliver of bar

            Rectangle {
                width: parent.width
                height: preview.barH
                color: Style.barColor
                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: 5
                        Rectangle { required property int index; width: index === 0 ? 14 : 5; height: 5; radius: 3; color: index === 0 ? Theme.primary : Theme.outlineVariant }
                    }
                }
            }

            Repeater {
                // Left: the focused window. Right: two stacked.
                model: [
                    { x: 0, y: 0, w: 0.55, h: 1, focused: true, icon: "terminal" },
                    { x: 0.55, y: 0, w: 0.45, h: 0.5, focused: false, icon: "folder" },
                    { x: 0.55, y: 0.5, w: 0.45, h: 0.5, focused: false, icon: "music_note" }
                ]
                Rectangle {
                    id: win
                    required property var modelData
                    readonly property real areaW: preview.width - 2 * preview.gap
                    readonly property real areaH: preview.height - preview.barH - 2 * preview.gap
                    x: preview.gap + modelData.x * areaW + (modelData.x > 0 ? preview.inner / 2 : 0)
                    y: preview.barH + preview.gap + modelData.y * areaH + (modelData.y > 0 ? preview.inner / 2 : 0)
                    width: modelData.w * areaW - (modelData.x > 0 || modelData.w < 1 ? preview.inner / 2 : 0)
                    height: modelData.h * areaH - (modelData.h < 1 ? preview.inner / 2 : 0)
                    radius: Math.min(preview.round, height / 2)
                    color: Theme.surfaceContainerHigh
                    border.width: preview.line
                    border.color: modelData.focused
                        ? (page.borderMode === "theme" ? Theme.primary : (page.borderMode === "custom" ? (page.activeList[0] ?? "#d0d0d0") : "#d0d0d0"))
                        : (page.borderMode === "theme" ? Theme.outlineVariant : (page.borderMode === "custom" ? page.d.borderInactive : "#595959"))
                    opacity: modelData.focused || !(page.hypr && Config.hyprland.dimInactive) ? 1 : 0.8
                    Behavior on x { Spring {} }
                    Behavior on y { Spring {} }
                    Behavior on width { Spring {} }
                    Behavior on height { Spring {} }
                    Behavior on radius { Spring {} }

                    MIcon {
                        x: 12 + preview.line
                        y: 10 + preview.line
                        icon: win.modelData.icon
                        size: 18
                        color: win.modelData.focused ? Theme.primary : Theme.inkMuted
                    }
                    Column {
                        x: 12 + preview.line
                        y: 38 + preview.line
                        spacing: 7
                        Repeater {
                            model: win.modelData.h < 1 ? 2 : 5
                            Rectangle {
                                required property int index
                                width: (win.width - 24 - 2 * preview.line) * [0.8, 0.55, 0.7, 0.4, 0.6][index]
                                height: 6
                                radius: 3
                                color: Theme.alpha(Theme.ink, 0.12)
                            }
                        }
                    }
                }
            }
        }

        // ---- windows (shared) ----------------------------------------------------
        SegGroup {
            title: Lang.t("Windows##wm")
            SliderItem {
                icon: "space_dashboard"
                hue: 0
                lobes: 4
                title: page.hypr ? Lang.t("Screen gap") : Lang.t("Gaps")
                description: page.hypr ? Lang.t("Space between the windows and the screen edge.") : Lang.t("Space between windows and around the screen edge.")
                from: 0; to: 40; step: 1; suffix: " px"
                value: page.d.gaps
                onChanged: v => page.d.gaps = v
            }
            SliderItem {
                visible: page.hypr
                icon: "view_column_2"
                hue: 5
                lobes: 6
                title: Lang.t("Window gap")
                description: Lang.t("Space between two windows side by side.")
                from: 0; to: 40; step: 2; suffix: " px"
                value: page.d.windowGaps >= 0 ? page.d.windowGaps : page.d.gaps
                onChanged: v => page.d.windowGaps = v
            }
            SliderItem {
                icon: "border_style"
                hue: 1
                lobes: 8
                title: page.niri ? Lang.t("Focus ring") : Lang.t("Border")
                description: Lang.t("Outline around windows. 0 hides it.")
                from: 0; to: 8; step: 1; suffix: " px"
                value: page.d.border
                onChanged: v => page.d.border = v
            }
            SliderItem {
                icon: "rounded_corner"
                hue: 2
                lobes: 0
                title: Lang.t("Corner rounding")
                from: 0; to: 30; step: 1; suffix: " px"
                value: page.d.rounding
                onChanged: v => page.d.rounding = v
            }
            SegItem {
                visible: !page.hypr
                icon: "format_color_fill"
                hue: 3
                lobes: 5
                title: Lang.t("Borders follow the theme")
                description: Lang.t("Use the accent colour for the focused window.")
                Toggle { checked: page.d.themedBorders; onToggled: v => page.d.themedBorders = v }
            }
            SegItem {
                visible: page.hypr
                icon: "format_color_fill"
                hue: 3
                lobes: 5
                title: Lang.t("Border colours")
                description: page.borderMode === "theme" ? Lang.t("The accent colour for the focused window.")
                    : (page.borderMode === "custom" ? Lang.t("Your own colours; two or three make a gradient.") : Lang.t("The colours from your hyprland.lua."))
                Choice {
                    segmentWidth: 96
                    value: page.borderMode
                    options: [{ value: "theme", label: Lang.t("Theme") }, { value: "custom", label: Lang.t("Own") }, { value: "wm", label: "Hyprland" }]
                    onPicked: v => { page.d.borderColours = v; page.d.themedBorders = v === "theme" }
                }
                extra: BorderColours {
                    visible: page.borderMode === "custom"
                    Layout.fillWidth: true
                }
            }
            SegItem {
                icon: "animation"
                hue: 4
                lobes: 8
                title: Lang.t("Window animations")
                description: page.niri ? Lang.t("Switching this on only works if your config.kdl does not turn animations off.") : ""
                Toggle { checked: page.d.animations; onToggled: v => page.d.animations = v }
                extra: RowLayout {
                    visible: page.hypr && page.d.animations
                    Layout.fillWidth: true
                    spacing: 12
                    Dropdown {
                        Layout.preferredWidth: 220
                        value: Config.hyprland.animStyle
                        options: [
                            { value: "own", label: Lang.t("From hyprland.lua") },
                            { value: "smooth", label: Lang.t("Smooth") },
                            { value: "pop", label: Lang.t("Pop") },
                            { value: "slide", label: Lang.t("Slide") },
                            { value: "fade", label: Lang.t("Fade") },
                            { value: "bouncy", label: Lang.t("Bouncy") },
                            { value: "unfold", label: Lang.t("Unfold") },
                            { value: "fast", label: Lang.t("Fast") }
                        ]
                        onPicked: v => Config.hyprland.animStyle = v
                    }
                    Item { Layout.fillWidth: true }
                    Choice {
                        visible: Config.hyprland.animStyle !== "own"
                        segmentWidth: 84
                        value: Config.hyprland.animSpeed
                        options: [{ value: "slow", label: Lang.t("Slow") }, { value: "normal", label: Lang.t("Normal") }, { value: "fast", label: Lang.t("Fast") }]
                        onPicked: v => Config.hyprland.animSpeed = v
                    }
                }
            }
        }

        // ---- input (shared) --------------------------------------------------------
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
        }

        // ---- Hyprland only -------------------------------------------------------
        SegGroup {
            visible: page.hypr
            title: "Hyprland"
            SegItem {
                icon: "view_quilt"
                hue: 4
                lobes: 8
                title: "Layout"
                description: Config.hyprland.layout === "master" ? Lang.t("One main window with a stack beside it.")
                    : (Config.hyprland.layout === "scrolling" ? Lang.t("Columns on an endless strip, like Niri.")
                        : Lang.t("Each new window splits the focused one."))
                extra: Choice {
                    Layout.fillWidth: true
                    value: Config.hyprland.layout
                    options: [
                        { value: "dwindle", label: "Dwindle" },
                        { value: "master", label: "Master" },
                        { value: "scrolling", label: "Scrolling" }
                    ]
                    onPicked: v => Config.hyprland.layout = v
                }
            }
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
                description: Lang.t("Makes windows without focus slightly transparent.")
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

        // ---- Niri only -------------------------------------------------------------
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
