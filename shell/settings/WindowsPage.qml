import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell.Widgets
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Windows & bar, as one page: what was "Interface" (size, font, bar, clock,
// workspaces) and the window manager's look and motion (layout, gaps,
// corners, border, blur, animations). A live picture on top answers the
// changes at once. Keyboard, pointer and gestures are on Keyboard & mouse.
ColumnLayout {
    id: page
    spacing: 32

    readonly property bool hypr: Compositor.name === "hyprland"
    readonly property bool niri: Compositor.name === "niri"
    readonly property string wmName: hypr ? "Hyprland" : (niri ? "Niri" : "")
    readonly property var d: Config.desktop
    readonly property bool live: d.managed
    readonly property string borderMode: WmConfig.borderMode
    readonly property bool wide: width >= 900
    readonly property var zones: [
        { value: "", label: Lang.t("Style default") }, { value: "left", label: Lang.t("Left") },
        { value: "center", label: Lang.t("Centre") }, { value: "right", label: Lang.t("Right") },
        { value: "off", label: Lang.t("Off") }
    ]

    // A row with a name, its value and a slider, inside a list group.
    component SliderRow: Rectangle {
        id: sr
        property bool first: false
        property bool last: false
        property string icon: ""
        property int accent: 0
        property string headline: ""
        property real from: 0
        property real to: 40
        property real step: 1
        property real value: 0
        property string suffix: " px"
        signal changed(real value)
        width: parent?.width ?? 0
        height: 60
        topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS
        topRightRadius: topLeftRadius
        bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS
        bottomRightRadius: bottomLeftRadius
        color: M3.Md.surfaceContainer
        M3.Txt {
            id: srName
            x: 16
            width: Math.min(implicitWidth, parent.width * 0.42)
            anchors.verticalCenter: parent.verticalCenter
            role: "bodyLarge"
            elide: Text.ElideRight
            text: sr.headline
        }
        M3.Slider {
            x: Math.max(srName.x + srName.width + 16, parent.width * 0.42)
            width: parent.width - x - 76
            anchors.verticalCenter: parent.verticalCenter
            trackHeight: 28
            value: (sr.value - sr.from) / (sr.to - sr.from)
            labelOf: v => Math.round(sr.from + v * (sr.to - sr.from)) + sr.suffix
            onMoved: v => sr.changed(Math.round((sr.from + v * (sr.to - sr.from)) / sr.step) * sr.step)
        }
        M3.Txt {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            role: "labelLarge"
            color: M3.Md.primary
            text: Math.round(sr.value) + sr.suffix
        }
    }
    // One slider in the card: the name on the left, a long slider.
    component CardSlider: Item {
        id: sr
        property string headline: ""
        property real from: 0
        property real to: 40
        property real step: 1
        property real value: 0
        property string suffix: " px"
        signal changed(real value)
        width: parent?.width ?? 0
        height: 54
        M3.Txt {
            id: srName
            width: 150
            anchors.verticalCenter: parent.verticalCenter
            role: "bodyLarge"
            elide: Text.ElideRight
            text: sr.headline
        }
        M3.Slider {
            x: srName.width + 12
            width: parent.width - x
            anchors.verticalCenter: parent.verticalCenter
            trackHeight: 28
            value: (sr.value - sr.from) / (sr.to - sr.from)
            labelOf: v => Math.round(sr.from + v * (sr.to - sr.from)) + sr.suffix
            onMoved: v => sr.changed(Math.round((sr.from + v * (sr.to - sr.from)) / sr.step) * sr.step)
        }
    }
    // Choices that open under a list item.
    component Below: Rectangle {
        default property alias content: belowCol.data
        property bool first: false
        property bool last: false
        width: parent?.width ?? 0
        height: belowCol.implicitHeight + 24
        topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS
        topRightRadius: topLeftRadius
        bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS
        bottomRightRadius: bottomLeftRadius
        color: M3.Md.surfaceContainer
        Column {
            id: belowCol
            x: 16
            y: 12
            width: parent.width - 32
            spacing: 12
        }
    }
    // A colour by its code, with a dot showing it.
    component HexField: Rectangle {
        id: hf
        property string value: ""
        property color shown: "transparent"
        signal picked(string hex)
        width: 120
        height: 40
        radius: 20
        color: M3.Md.surfaceContainerHigh
        TextInput {
            id: hexIn
            x: 14
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 44
            color: M3.Md.surfaceInk
            font.family: "monospace"
            text: hf.value
            selectByMouse: true
            maximumLength: 7
            onEditingFinished: {
                if (/^#[0-9a-f]{6}$/i.test(text)) hf.picked(text)
                else text = Qt.binding(() => hf.value)
            }
        }
        Rectangle { anchors.right: parent.right; anchors.rightMargin: 8; anchors.verticalCenter: parent.verticalCenter; width: 24; height: 24; radius: 12; color: hf.shown }
    }

    M3.Txt {
        Layout.fillWidth: true
        visible: !Compositor.supported
        wrapMode: Text.WordWrap
        role: "bodyMedium"
        color: M3.Md.surfaceVariantInk
        text: Lang.t("No supported window manager is running. Start Voidline inside Hyprland or Niri to change these settings.")
    }

    // ---- live picture: your wallpaper, the bar and three windows -------------------------
    // A screen inset in a tonal card, the current choices as pills below it.
    Rectangle {
        id: head
        Layout.fillWidth: true
        implicitHeight: pic.height + 32 + factsRow.height + 12
        radius: M3.Md.cornerXXL
        color: M3.Md.surfaceContainerLow

        ClippingRectangle {
            id: pic
            x: 16
            y: 16
            width: parent.width - 32
            height: page.wide ? 320 : 240
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerHigh

            readonly property real k: 0.6
            readonly property real gap: Math.max(0, page.d.gaps * k)
            readonly property real inner: page.hypr && page.d.windowGaps >= 0 ? page.d.windowGaps * k : gap
            readonly property real line: page.d.border > 0 ? Math.max(1.5, page.d.border * k) : 0
            readonly property real round: page.d.rounding * k
            readonly property real barH: Math.round(36 * Config.uiScale / 0.75)
            readonly property bool shadows: page.hypr && Config.hyprland.shadows
            readonly property bool dim: page.hypr && Config.hyprland.dimInactive
            readonly property bool blur: page.hypr && Config.hyprland.blur
            function previewColours(list) {
                const stops = page.niri && list.length > 2 ? [list[0], list[list.length - 1]] : list
                return stops.map(c => "#" + c)
            }
            readonly property var focusedColours: page.borderMode === "theme" ? [M3.Md.primary]
                : (page.borderMode === "custom" ? previewColours(WmConfig.borderList) : ["#33ccff", "#00ff99"])
            readonly property var otherColours: page.borderMode === "theme" ? [M3.Md.outlineVariant]
                : (page.borderMode === "custom" ? previewColours(WmConfig.othersList) : ["#595959"])
            // Windows as the chosen layout places them.
            readonly property string layout: page.niri ? "scrolling" : (page.hypr ? Config.hyprland.layout : "dwindle")
            readonly property var rects: layout === "master"
                ? [[0, 0, 0.6, 1], [0.6, 0, 0.4, 0.5], [0.6, 0.5, 0.4, 0.5]]
                : layout === "scrolling"
                ? [[-0.25, 0, 0.5, 1], [0.25, 0, 0.5, 1], [0.75, 0, 0.5, 1]]
                : [[0, 0, 0.5, 1], [0.5, 0, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]]
            // The window animation, replayed on a change.
            readonly property string motion: !page.d.animations || Config.reduceMotion ? "off" : (page.hypr ? Config.hyprland.animStyle : "smooth")
            readonly property real pace: page.hypr ? (({ slow: 1.6, fast: 0.6 })[Config.hyprland.animSpeed] ?? 1) : 1
            signal replay()
            // Not while the page is being built or taken down.
            function again() { if (pic && typeof pic.replay === "function") pic.replay() }
            onMotionChanged: again()
            onPaceChanged: again()
            onLayoutChanged: again()

            Image {
                anchors.fill: parent
                source: Config.wallpaper.length > 0 ? "file://" + Config.wallpaperPath : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 1400
                asynchronous: true
            }
            // The bar: its colour, opacity, clock and workspaces where they sit.
            Rectangle {
                id: barR
                width: parent.width
                height: pic.barH
                color: M3.Md.barColor
                Behavior on height { NumberAnimation { duration: M3.Md.medium2 } }
                readonly property string clockAt: Config.clockZone === "" ? "center" : Config.clockZone
                readonly property string wsAt: Config.workspaceZone === "" ? "left" : Config.workspaceZone
                function xFor(zone, w) { return zone === "left" ? 16 : zone === "right" ? width - w - 16 : (width - w) / 2 }
                Row {
                    visible: barR.clockAt !== "off"
                    x: barR.xFor(barR.clockAt, width) + (barR.clockAt === barR.wsAt ? (Config.clockFirst ? 0 : wsRow.width + Config.barPairGap) : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Behavior on x { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    M3.Txt { role: "labelLarge"; emphasized: true; text: Qt.formatTime(new Date(), Config.clock24h ? "HH:mm" : "h:mm AP"); color: M3.Md.surfaceInk; font.family: Config.font || Theme.font }
                    M3.Txt { visible: Config.barClockLayout === "split"; role: "labelLarge"; text: "|"; color: M3.Md.outline }
                    M3.Txt { visible: Config.barClockLayout !== "stacked"; role: "labelMedium"; text: Qt.formatDate(new Date(), "ddd d.M."); color: M3.Md.surfaceVariantInk; font.family: Config.font || Theme.font }
                }
                Row {
                    id: wsRow
                    visible: barR.wsAt !== "off"
                    x: barR.xFor(barR.wsAt, width) + (barR.clockAt === barR.wsAt && Config.clockFirst ? 60 + Config.barPairGap : 0)
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Config.workspaceStep - 8
                    Behavior on x { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    Repeater {
                        model: Math.min(Config.workspaceCount, 10)
                        Rectangle { required property int index; width: index === 0 ? 18 : 7; height: 7; radius: 3.5; color: index === 0 ? M3.Md.primary : M3.Md.outline }
                    }
                }
                Row {
                    visible: Config.windowButtons && Compositor.supported
                    anchors.right: parent.right
                    anchors.rightMargin: barR.clockAt === "right" || barR.wsAt === "right" ? 120 : 14
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    Repeater {
                        model: [M3.Md.error, M3.Md.tertiary, M3.Md.primary]
                        Rectangle { required property int index; required property color modelData; width: 10; height: 10; radius: 5; color: Config.windowTones[index] || modelData }
                    }
                }
            }
            Item {
                id: area
                x: pic.gap
                y: barR.height + pic.gap
                width: parent.width - 2 * pic.gap
                height: parent.height - barR.height - 2 * pic.gap
                Repeater {
                    model: 3
                    Item {
                        id: win
                        required property int index
                        readonly property var q: pic.rects[index]
                        readonly property bool focused: index === 1
                        readonly property real r: Math.min(pic.round, height / 2)
                        x: q[0] * area.width + (q[0] > 0 ? pic.inner / 2 : 0)
                        y: q[1] * area.height + (q[1] > 0 ? pic.inner / 2 : 0)
                        width: q[2] * area.width - (q[0] > 0 ? pic.inner / 2 : 0) - (q[0] + q[2] < 1 ? pic.inner / 2 : 0)
                        height: q[3] * area.height - (q[1] > 0 ? pic.inner / 2 : 0) - (q[1] + q[3] < 1 ? pic.inner / 2 : 0)
                        opacity: (focused || !pic.dim ? 1 : 0.7) * show.fade
                        Behavior on x { NumberAnimation { duration: pic.motion === "off" ? 0 : 450 * pic.pace; easing.type: pic.motion === "bouncy" ? Easing.OutBack : Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: pic.motion === "off" ? 0 : 450 * pic.pace; easing.type: pic.motion === "bouncy" ? Easing.OutBack : Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: pic.motion === "off" ? 0 : 450 * pic.pace; easing.type: Easing.OutCubic } }

                        QtObject {
                            id: show
                            property real t: 1
                            readonly property string m: pic.motion
                            readonly property real from: ({ pop: 0.6, bouncy: 0.7, smooth: 0.9, fast: 0.9 })[m] ?? 1
                            readonly property real fade: m === "slide" || m === "unfold" ? Math.min(1, t * 3) : Math.min(1, t * 1.4)
                            readonly property real scale: from + (1 - from) * t
                            readonly property real sy: m === "unfold" ? t : 1
                            readonly property real dx: m === "slide" ? (1 - t) * (win.q[0] > 0 ? 1 : -1) * win.width * 0.6 : 0
                        }
                        SequentialAnimation {
                            id: opening
                            PropertyAction { target: show; property: "t"; value: 0 }
                            PauseAnimation { duration: 120 + win.index * 140 * pic.pace }
                            NumberAnimation {
                                target: show; property: "t"; from: 0; to: 1
                                duration: (pic.motion === "fast" ? 220 : 480) * pic.pace
                                easing.type: pic.motion === "pop" || pic.motion === "bouncy" ? Easing.OutBack : Easing.OutCubic
                                easing.overshoot: pic.motion === "bouncy" ? 3.2 : 1.8
                            }
                        }
                        Connections {
                            target: pic
                            function onReplay() { if (pic.motion !== "off") opening.restart() }
                        }
                        transform: [
                            Scale { origin.x: win.width / 2; origin.y: win.height / 2; xScale: show.scale; yScale: show.scale * show.sy },
                            Translate { x: show.dx }
                        ]
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: pic.line / 2
                            radius: Math.max(0, win.r - pic.line / 2)
                            color: M3.Md.alpha(M3.Md.surfaceContainer, pic.blur ? 0.84 : 0.97)
                            layer.enabled: pic.shadows
                            layer.effect: MultiEffect {
                                shadowEnabled: true
                                shadowBlur: 0.8
                                shadowOpacity: 0.55
                                shadowVerticalOffset: 3
                            }
                            // Title: an app badge, a name, the window buttons.
                            Row {
                                x: 12 + pic.line
                                y: 10 + pic.line
                                spacing: 8
                                Rectangle {
                                    width: 18; height: 18; radius: win.focused ? 6 : 9
                                    color: win.focused ? M3.Md.primary : M3.Md.accent(win.index + 2)
                                }
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Math.max(0, Math.min(84, win.width - 110)); height: 8; radius: 4
                                    color: win.focused ? M3.Md.primaryContainer : M3.Md.surfaceContainerHighest
                                }
                            }
                            Row {
                                anchors { right: parent.right; rightMargin: 12 + pic.line }
                                y: 14 + pic.line
                                spacing: 6
                                visible: win.width > 120
                                Repeater { model: 3; Rectangle { width: 10; height: 10; radius: 5; color: M3.Md.alpha(M3.Md.surfaceInk, 0.22) } }
                            }
                            // Content: a picture block, a few lines, small tiles.
                            Item {
                                x: 12 + pic.line
                                y: 38 + pic.line
                                width: parent.width - 24 - 2 * pic.line
                                height: parent.height - 50 - 2 * pic.line
                                clip: true
                                Rectangle {
                                    id: shot
                                    visible: win.index !== 0 && parent.height > 40
                                    width: Math.min(parent.width * 0.42, 150); height: Math.min(parent.height, 84)
                                    radius: M3.Md.cornerM
                                    color: win.focused ? M3.Md.primaryContainer : M3.Md.secondaryContainer
                                }
                                Column {
                                    x: shot.visible ? shot.width + 12 : 0
                                    width: parent.width - x
                                    spacing: 7
                                    Repeater {
                                        model: 4
                                        Rectangle { required property int index; width: Math.max(0, parent.width * [0.8, 0.95, 0.6, 0.75][index]); height: 7; radius: 3.5; color: M3.Md.surfaceContainerHighest }
                                    }
                                }
                                Row {
                                    visible: win.index === 0 && parent.height > 110
                                    y: 50
                                    spacing: 8
                                    Repeater {
                                        model: 3
                                        Rectangle { required property int index; width: 46; height: 46; radius: index === 1 ? 23 : M3.Md.cornerM; color: M3.Md.accent(index + 3) }
                                    }
                                }
                            }
                        }
                        GradientFrame {
                            visible: pic.line > 0
                            anchors.fill: parent
                            colors: win.focused ? pic.focusedColours : pic.otherColours
                            angle: page.borderMode !== "custom" ? 45 : (win.focused ? page.d.borderAngle : page.d.borderOthersAngle)
                            line: pic.line
                            radius: win.r
                        }
                    }
                }
            }
        }

        // What the picture shows, in words.
        Flow {
            id: factsRow
            x: 16
            y: pic.y + pic.height + 12
            width: parent.width - 32 - replay.width - 12
            spacing: 8
            Repeater {
                model: [
                    { icon: ({ master: "view_quilt", scrolling: "view_column" })[pic.layout] ?? "splitscreen_right",
                        text: ({ master: Lang.t("Main + stack"), scrolling: Lang.t("Scroll") })[pic.layout] ?? Lang.t("Split") },
                    { icon: "padding", text: Lang.t("Gaps %1 px", page.d.gaps) },
                    { icon: "rounded_corner", text: Lang.t("Corners %1 px", page.d.rounding) },
                    { icon: "border_outer", text: page.d.border > 0 ? Lang.t("Border %1 px", page.d.border) : Lang.t("No border") },
                    { icon: pic.motion === "off" ? "motion_photos_off" : "animation",
                        text: pic.motion === "off" ? Lang.t("No animation") : Lang.t(pic.motion.charAt(0).toUpperCase() + pic.motion.slice(1)) }
                ]
                Rectangle {
                    required property var modelData
                    height: 32
                    width: factRow.implicitWidth + 24
                    radius: 16
                    color: M3.Md.secondaryContainer
                    Row {
                        id: factRow
                        anchors.centerIn: parent
                        spacing: 6
                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: parent.parent.modelData.icon; size: 18; color: M3.Md.secondaryContainerInk }
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: parent.parent.modelData.text; color: M3.Md.secondaryContainerInk }
                    }
                }
            }
        }
        M3.IconButton {
            id: replay
            anchors { right: parent.right; rightMargin: 16; top: factsRow.top; topMargin: -4 }
            variant: "tonal"
            enabled: pic.motion !== "off"
            icon: "replay"
            tip: Lang.t("Play the window animation")
            onClicked: pic.replay()
        }
    }

    GridLayout {
        id: grid
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24
        rowSpacing: 32

        // ---- windows ----
        ColumnLayout {
            visible: Compositor.supported
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 12
            M3.Section { Layout.fillWidth: true; title: Lang.t("Windows##wm") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "tune"; accent: 0; lobes: 8
                    headline: Lang.t("Let Voidline manage ") + page.wmName
                    supporting: page.live ? Lang.t("These settings override your own ") + (page.hypr ? "hyprland.lua" : "config.kdl") + "."
                        : Lang.t("Off: your own ") + (page.hypr ? "hyprland.lua" : "config.kdl") + Lang.t(" decides everything on this page.")
                    toggle: true; checked: page.live
                    onClicked: page.d.managed = !page.d.managed
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 12
                enabled: page.live
                opacity: page.live ? 1 : 0.45
                M3.Segmented {
                    visible: page.hypr
                    Layout.fillWidth: true
                    fill: true
                    value: Config.hyprland.layout
                    options: [{ id: "dwindle", label: Lang.t("Split"), icon: "splitscreen_right" }, { id: "master", label: Lang.t("Main + stack"), icon: "view_quilt" },
                        { id: "scrolling", label: Lang.t("Scroll"), icon: "view_column" }]
                    onPicked: id => Config.hyprland.layout = id
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: sliders.implicitHeight + 24
                    radius: M3.Md.cornerXL
                    color: M3.Md.surfaceContainer
                    Column {
                        id: sliders
                        x: 20; y: 12; width: parent.width - 40
                    CardSlider {
                        headline: page.hypr ? Lang.t("Screen edge") : Lang.t("Gaps")
                        value: page.d.gaps
                        onChanged: v => page.d.gaps = v
                    }
                    CardSlider {
                        visible: page.hypr
                        headline: Lang.t("Between windows")
                        step: 2
                        value: page.d.windowGaps >= 0 ? page.d.windowGaps : page.d.gaps
                        onChanged: v => page.d.windowGaps = v
                    }
                    CardSlider {
                        headline: Lang.t("Corner rounding")
                        to: 30
                        value: page.d.rounding
                        onChanged: v => page.d.rounding = v
                    }
                    CardSlider {
                        headline: page.niri ? Lang.t("Focus ring") : Lang.t("Border")
                        to: 8
                        value: page.d.border
                        onChanged: v => page.d.border = v
                    }
                    }
                }
                M3.ListGroup {
                    Layout.fillWidth: true
                    M3.ListItem {
                        width: parent?.width ?? 0
                        icon: "border_style"; accent: 3; lobes: 5
                        headline: Lang.t("Border colours")
                        supporting: page.borderMode === "theme" ? Lang.t("The accent colour for the focused window.")
                            : page.borderMode === "custom" ? (page.niri ? Lang.t("Niri uses the first and last colours of each gradient.") : Lang.t("Your own colours; two or three make a gradient."))
                            : (page.niri ? Lang.t("Use the colours from config.kdl.") : Lang.t("The colours from your hyprland.lua."))
                    }
                    Below {
                        M3.Segmented {
                            width: parent.width
                            fill: true
                            value: page.borderMode
                            options: [{ id: "theme", label: Lang.t("Theme") }, { id: "custom", label: Lang.t("Own") }, { id: "wm", label: page.wmName }]
                            onPicked: id => { page.d.borderColours = id; page.d.themedBorders = id === "theme" }
                        }
                        BorderColours { visible: page.borderMode === "custom" && page.d.border > 0; maxColours: page.niri ? 2 : 3; width: parent.width }
                    }
                    M3.ListItem {
                        visible: page.hypr
                        width: parent?.width ?? 0
                        icon: "blur_on"; accent: 5; lobes: 0
                        headline: Lang.t("Blur")
                        supporting: Lang.t("Blur what is behind transparent windows.")
                        toggle: true; checked: Config.hyprland.blur
                        onClicked: Config.hyprland.blur = !Config.hyprland.blur
                    }
                    M3.ListItem {
                        visible: page.hypr
                        width: parent?.width ?? 0
                        icon: "ev_shadow"; accent: 0; lobes: 4
                        headline: Lang.t("Shadows")
                        toggle: true; checked: Config.hyprland.shadows
                        onClicked: Config.hyprland.shadows = !Config.hyprland.shadows
                    }
                    M3.ListItem {
                        visible: page.hypr
                        width: parent?.width ?? 0
                        icon: "opacity"; accent: 1; lobes: 5
                        headline: Lang.t("Dim unfocused windows")
                        toggle: true; checked: Config.hyprland.dimInactive
                        onClicked: Config.hyprland.dimInactive = !Config.hyprland.dimInactive
                    }
                    M3.ListItem {
                        width: parent?.width ?? 0
                        icon: "mouse"; accent: 1; lobes: 9
                        headline: Lang.t("Focus follows the pointer")
                        supporting: Lang.t("The window under the mouse gets the keyboard")
                        toggle: true; checked: page.d.focusFollowsMouse
                        onClicked: page.d.focusFollowsMouse = !page.d.focusFollowsMouse
                    }
                    M3.ListItem {
                        visible: page.niri
                        width: parent?.width ?? 0
                        icon: "web_asset_off"; accent: 4; lobes: 8
                        headline: Lang.t("Hide app title bars")
                        supporting: Lang.t("Ask apps not to draw their own title bar and buttons. Applies to newly opened windows.")
                        toggle: true; checked: Config.niri.hideTitleBars
                        onClicked: Config.niri.hideTitleBars = !Config.niri.hideTitleBars
                    }
                    M3.ListItem {
                        visible: page.niri
                        width: parent?.width ?? 0
                        icon: "width_normal"; accent: 5; lobes: 4
                        headline: Lang.t("New window width")
                        supporting: Lang.t("Share of the screen a new column takes.")
                    }
                    Below {
                        visible: page.niri
                        M3.Segmented {
                            width: parent.width
                            fill: true
                            value: Config.niri.columnWidth
                            options: [{ id: 0.33, label: Lang.t("Third") }, { id: 0.5, label: Lang.t("Half") }, { id: 0.67, label: Lang.t("Two thirds") }, { id: 1.0, label: Lang.t("Full") }]
                            onPicked: id => Config.niri.columnWidth = id
                        }
                    }
                    M3.ListItem {
                        visible: page.niri
                        width: parent?.width ?? 0
                        icon: "align_horizontal_center"; accent: 0; lobes: 0
                        headline: Lang.t("Centre the focused column")
                    }
                    Below {
                        visible: page.niri
                        M3.Segmented {
                            width: parent.width
                            fill: true
                            value: Config.niri.centerColumn
                            options: [{ id: "never", label: Lang.t("Never") }, { id: "on-overflow", label: Lang.t("When it overflows") }, { id: "always", label: Lang.t("Always") }]
                            onPicked: id => Config.niri.centerColumn = id
                        }
                    }
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Experimental")
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "minimize"; accent: 2; lobes: 5
                    headline: Lang.t("Window minimizing")
                    supporting: Lang.t("Let Voidline minimize windows. You can still restore windows that are already minimized after turning this off.")
                    toggle: true; checked: Config.experimentalMinimize
                    onClicked: Config.experimentalMinimize = !Config.experimentalMinimize
                }
            }

            // ---- motion ----
            M3.Section { Layout.fillWidth: true; Layout.topMargin: 20; title: Lang.t("Motion") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    width: parent?.width ?? 0
                    enabled: page.live
                    icon: "animation"; accent: 4; lobes: 8
                    headline: Lang.t("Window animations")
                    supporting: page.niri ? Lang.t("Switching this on only works if your config.kdl does not turn animations off.")
                        : Lang.t("How windows open, close and move, and how workspaces change.")
                    toggle: true; checked: page.d.animations
                    onClicked: page.d.animations = !page.d.animations
                }
                Below {
                    visible: page.hypr && page.d.animations
                    enabled: page.live
                    Flow {
                        width: parent.width
                        spacing: 8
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
                            M3.Chip {
                                required property var modelData
                                text: modelData.label
                                icon: modelData.icon
                                selected: Config.hyprland.animStyle === modelData.value
                                onClicked: { Config.hyprland.animStyle = modelData.value; pic.replay() }
                            }
                        }
                    }
                    M3.Segmented {
                        visible: Config.hyprland.animStyle !== "own"
                        width: parent.width
                        fill: true
                        value: Config.hyprland.animSpeed
                        options: [{ id: "slow", label: Lang.t("Slow") }, { id: "normal", label: Lang.t("Normal") }, { id: "fast", label: Lang.t("Fast") }]
                        onPicked: id => Config.hyprland.animSpeed = id
                    }
                }
            }
        }

        // ---- bar, size and text ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 12
            M3.Section { Layout.fillWidth: true; title: Lang.t("Bar") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "schedule"; accent: 3; lobes: 8
                    headline: Lang.t("Clock")
                    supporting: Config.clockZone === "" ? Lang.t("Style default") : ""
                    trailing: Component {
                        M3.Segmented {
                            value: Config.clockZone
                            options: [{ id: "left", label: Lang.t("Left") }, { id: "center", label: Lang.t("Centre") }, { id: "right", label: Lang.t("Right") }, { id: "off", label: Lang.t("Off") }]
                            onPicked: id => Config.clockZone = Config.clockZone === id ? "" : id
                        }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "view_agenda"; accent: 5; lobes: 5
                    headline: Lang.t("Clock layout")
                    supporting: Config.barClockLayout === "" ? Lang.t("Style default") : ""
                    trailing: Component {
                        M3.Segmented {
                            value: Config.barClockLayout
                            options: [{ id: "inline", label: Lang.t("Inline") }, { id: "split", label: Lang.t("Split") }, { id: "stacked", label: Lang.t("Stacked") }]
                            onPicked: id => Config.barClockLayout = Config.barClockLayout === id ? "" : id
                        }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "workspaces"; accent: 2; lobes: 4
                    headline: Lang.t("Workspaces")
                    trailing: Component {
                        Dropdown { width: 150; value: Config.workspaceZone; options: page.zones; onPicked: v => Config.workspaceZone = v }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "swap_horiz"; accent: 0; lobes: 9
                    headline: Lang.t("Clock before workspaces")
                    supporting: Lang.t("Applies when both share a position.")
                    toggle: true; checked: Config.clockFirst
                    onClicked: Config.clockFirst = !Config.clockFirst
                }
                M3.ListItem {
                    visible: page.hypr
                    width: parent?.width ?? 0
                    icon: "filter_9_plus"; accent: 4; lobes: 6
                    headline: Lang.t("Workspaces shown")
                    supporting: Lang.t("Minimum number of workspace dots in the bar.")
                    trailing: Component {
                        Row {
                            spacing: 4
                            M3.IconButton { icon: "remove"; onClicked: Config.workspaceCount = Math.max(1, Config.workspaceCount - 1) }
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; width: 28; horizontalAlignment: Text.AlignHCenter; role: "titleMedium"; text: Config.workspaceCount }
                            M3.IconButton { icon: "add"; onClicked: Config.workspaceCount = Math.min(20, Config.workspaceCount + 1) }
                        }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "tag"; accent: 1; lobes: 0
                    headline: Lang.t("Number unnamed active workspaces")
                    toggle: true; checked: Config.workspaceNumbers
                    onClicked: Config.workspaceNumbers = !Config.workspaceNumbers
                }
                SliderRow {
                    headline: Lang.t("Clock and workspace spacing")
                    to: 32
                    value: Config.barPairGap
                    onChanged: v => Config.barPairGap = v
                }
                SliderRow {
                    headline: Lang.t("Workspace dot spacing")
                    from: 12
                    to: 28
                    value: Config.workspaceStep
                    onChanged: v => Config.workspaceStep = v
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "notifications"; accent: 2; lobes: 9
                    headline: Lang.t("Notification bell")
                    trailing: Component {
                        Dropdown {
                            width: 150
                            value: Config.bellZone
                            options: [{ value: "", label: Lang.t("Off") }, { value: "left", label: Lang.t("Left") },
                                { value: "center", label: Lang.t("Centre") }, { value: "right", label: Lang.t("Right") }]
                            onPicked: v => Config.bellZone = v
                        }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "touch_app"; accent: 3; lobes: 4
                    headline: Lang.t("Open tray menus with left click")
                    supporting: Lang.t("Right click activates the app instead.")
                    toggle: true; checked: Config.trayMenuFirst
                    onClicked: Config.trayMenuFirst = !Config.trayMenuFirst
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "schedule"; accent: 5; lobes: 8
                    headline: Lang.t("Clock format")
                    supporting: Lang.t("24-hour time, seconds and more are on Account & time.")
                    chevron: true
                    onClicked: Shell.openSettings("datetime")
                }
            }

            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Bar look")
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "palette"; accent: 0; lobes: 4
                    headline: Lang.t("Bar colour")
                    supporting: Lang.t("Neutral, tinted, accent or glass, on Styles > Desktop.")
                    value: M3.Md.barOwnColour ? Config.barTint : ({ neutral: Lang.t("Neutral"), tinted: Lang.t("Tinted"), accent: Lang.t("Accent"), glass: Lang.t("Glass") })[M3.Md.barTone]
                    chevron: true
                    onClicked: Shell.openSettings("desktop")
                }
                SliderRow {
                    headline: Lang.t("Bar opacity")
                    to: 100
                    suffix: " %"
                    value: Config.barOpacity < 0 ? Math.round(M3.Md.barPal.a * 100) : Config.barOpacity
                    onChanged: v => Config.barOpacity = v
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "blur_on"; accent: 5; lobes: 8
                    headline: Lang.t("Blur behind the bar")
                    supporting: Lang.t("Requires compositor blur support and a translucent background.")
                    toggle: true; checked: Config.barBlur
                    onClicked: Config.barBlur = !Config.barBlur
                }
                SliderRow {
                    visible: Style.dock
                    headline: Lang.t("Dock opacity")
                    to: 100
                    suffix: " %"
                    value: Config.dockOpacity
                    onChanged: v => Config.dockOpacity = v
                }
                M3.ListItem {
                    visible: Style.dock
                    width: parent?.width ?? 0
                    icon: "dock_to_bottom"; accent: 1; lobes: 5
                    headline: Lang.t("Blur behind the dock")
                    toggle: true; checked: Config.dockBlur
                    onClicked: Config.dockBlur = !Config.dockBlur
                }
                M3.ListItem {
                    visible: Compositor.supported
                    width: parent?.width ?? 0
                    icon: "cancel_presentation"; accent: 1; lobes: 0
                    headline: Lang.t("Window buttons")
                    supporting: Lang.t("Close, minimise and fill the screen for the active window. Right-click the third for snap layouts (also Super + Z).")
                    toggle: true; checked: Config.windowButtons
                    onClicked: Config.windowButtons = !Config.windowButtons
                }
                Below {
                    visible: Config.windowButtons && Compositor.supported
                    M3.Txt { role: "labelLarge"; text: Lang.t("Window button colours") }
                    Flow {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: [M3.Md.error, M3.Md.tertiary, M3.Md.primary]
                            HexField {
                                required property int index
                                required property color modelData
                                value: Config.windowTones[index] || String(modelData)
                                shown: Config.windowTones[index] || modelData
                                onPicked: hex => {
                                    const next = Array.from(Config.windowTones)
                                    while (next.length < 3) next.push("")
                                    next[index] = hex
                                    Config.windowTones = next
                                }
                            }
                        }
                        M3.Button { variant: "text"; icon: "restart_alt"; text: Lang.t("Reset"); onClicked: Config.windowTones = [] }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "restart_alt"; accent: 3; lobes: 6
                    headline: Lang.t("Reset bar layout and dock appearance")
                    chevron: true
                    onClicked: {
                        Config.clockZone = ""; Config.workspaceZone = ""; Config.barClockLayout = ""
                        Config.clockFirst = true; Config.barPairGap = 12; Config.workspaceStep = 14
                        Config.workspaceNumbers = false; Config.barBlur = true
                        Config.dockBlur = false; Config.dockOpacity = 82
                        Config.barTint = ""; Config.barOpacity = -1
                    }
                }
            }

            // ---- size and text ----
            M3.Section { Layout.fillWidth: true; Layout.topMargin: 20; title: Lang.t("Size and text") }
            M3.Segmented {
                Layout.fillWidth: true
                fill: true
                value: [0.65, 0.75, 0.9, 1.0].find(v => Math.abs(Config.uiScale - v) < 0.01) ?? -1
                options: [{ id: 0.65, label: Lang.t("Small") }, { id: 0.75, label: Lang.t("Default") }, { id: 0.9, label: Lang.t("Large") }, { id: 1.0, label: Lang.t("Huge") }]
                onPicked: id => Config.uiScale = id
            }
            M3.Txt {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                wrapMode: Text.WordWrap
                role: "bodySmall"
                color: M3.Md.surfaceVariantInk
                text: Lang.t("The shell restarts briefly to apply this.")
            }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "font_download"; accent: 1; lobes: 0
                    headline: Lang.t("Font")
                    supporting: Lang.t("Used everywhere in the shell: ") + Theme.font
                }
                Below {
                    Flow {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: [""].concat(["Roboto Flex", "Roboto", "Inter", "Noto Sans", "Adwaita Sans", "Cantarell", "Open Sans", "Ubuntu", "DejaVu Sans", "Liberation Sans"]
                                .filter(f => Theme.families.includes(f)))
                            M3.Chip {
                                required property string modelData
                                text: modelData || Lang.t("Automatic")
                                selected: Config.font === modelData
                                onClicked: Config.font = modelData
                            }
                        }
                    }
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "motion_photos_off"; accent: 1; lobes: 5
                    headline: Lang.t("Reduce motion")
                    supporting: Lang.t("Turn the shell's animations off.")
                    toggle: true; checked: Config.reduceMotion
                    onClicked: Config.reduceMotion = !Config.reduceMotion
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "desktop_windows"; accent: 3; lobes: 0
                    headline: Lang.t("Desktop icons")
                    supporting: Lang.t("Files and folders from your Desktop folder, on the wallpaper.")
                    toggle: true; checked: Config.desktopIcons
                    onClicked: Config.desktopIcons = !Config.desktopIcons
                }
                M3.ListItem {
                    width: parent?.width ?? 0
                    icon: "draw"; accent: 2; lobes: 8
                    headline: Lang.t("Edit screenshots before saving")
                    supporting: Lang.t("Opens each screenshot in an editor to add arrows, text or blur. Needs the package “swappy”.")
                    toggle: true; checked: Config.screenshotEdit
                    onClicked: Config.screenshotEdit = !Config.screenshotEdit
                }
            }
        }
    }
}
