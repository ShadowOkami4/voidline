import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.widgets

ColumnLayout {
    id: page
    spacing: 24

    readonly property var zones: [
        {value: "", label: Lang.t("Style default")}, {value: "left", label: Lang.t("Left")},
        {value: "center", label: Lang.t("Centre")}, {value: "right", label: Lang.t("Right")},
        {value: "off", label: Lang.t("Off")}
    ]

    // ---- Preview: the bar at the chosen size, font and options ----------------------
    // Sizes are worked out from the choice, so the preview changes before the
    // shell restarts with it.
    readonly property real k: Config.uiScale / 0.75
    readonly property string face: Config.font || Theme.font
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: mockBar.y + mockBar.height + 14 + noteBox.height + 28
        radius: Theme.cornerXXL
        color: M3.Md.surfaceContainerLow
        clip: true

        Rectangle {
            id: mockBar
            x: 24
            y: 28
            width: parent.width - 48
            height: 44 * page.k
            radius: height / 2
            color: M3.Md.surface
            Behavior on height { Spring {} }

            Row {
                x: 14 * page.k
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6 * page.k
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 30 * page.k; height: 30 * page.k; radius: width / 2
                    color: M3.Md.primaryContainer
                    MIcon { anchors.centerIn: parent; icon: "apps"; size: 18 * page.k; color: M3.Md.primaryContainerInk }
                }
                Repeater {
                    model: Config.workspaceCount
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: (index === 0 ? 30 : 11) * page.k
                        height: 11 * page.k
                        radius: height / 2
                        color: index === 0 ? M3.Md.primary : (index < 3 ? M3.Md.surfaceVariantInk : M3.Md.outlineVariant)
                        Behavior on width { Spring {} }
                    }
                }
            }
            Label {
                anchors.centerIn: parent
                text: Qt.formatTime(new Date(), Config.clock24h ? "HH:mm" : "h:mm AP")
                font.family: page.face
                font.pixelSize: 15 * page.k
                font.weight: Font.Bold
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14 * page.k
                anchors.verticalCenter: parent.verticalCenter
                spacing: 10 * page.k
                Row {
                    visible: Config.windowButtons && Compositor.supported
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 4 * page.k
                    Repeater {
                        model: ["remove", "crop_square", "close"]
                        Rectangle {
                            required property string modelData
                            width: 26 * page.k; height: 26 * page.k; radius: width / 2
                            color: M3.Md.surfaceContainerHigh
                            MIcon { anchors.centerIn: parent; icon: parent.modelData; size: 15 * page.k; color: M3.Md.surfaceInk }
                        }
                    }
                }
                Rectangle {
                    visible: Config.windowButtons && Compositor.supported
                    anchors.verticalCenter: parent.verticalCenter
                    width: 1; height: 22 * page.k
                    color: M3.Md.outlineVariant
                }
                Repeater {
                    model: ["wifi", "volume_up", "battery_full"]
                    MIcon { required property string modelData; anchors.verticalCenter: parent.verticalCenter; icon: modelData; size: 19 * page.k; color: M3.Md.surfaceInk }
                }
            }
        }

        // A notification under the bar, to show text at this size and font.
        Rectangle {
            id: noteBox
            anchors.right: parent.right
            anchors.rightMargin: 24
            y: mockBar.y + mockBar.height + 14
            width: Math.min(parent.width - 48, 340 * page.k)
            height: note.implicitHeight + 24 * page.k
            radius: Theme.cornerL
            color: M3.Md.surfaceContainer
            Behavior on height { Spring {} }
            Row {
                id: note
                x: 14 * page.k
                y: 12 * page.k
                spacing: 12 * page.k
                Blob {
                    width: 34 * page.k; height: 34 * page.k
                    lobes: 8
                    fill: M3.Md.primaryContainer
                    MIcon { anchors.centerIn: parent; icon: "notifications"; size: 18 * page.k; color: M3.Md.primaryContainerInk }
                }
                Column {
                    Label { text: Lang.t("Voidline"); font.family: page.face; font.pixelSize: 14 * page.k; font.weight: Font.Bold }
                    Label { text: Lang.t("This is how text looks."); font.family: page.face; font.pixelSize: 13 * page.k; color: M3.Md.surfaceVariantInk }
                }
            }
        }
    }

    SegGroup {
        title: Lang.t("Size")
        SegItem {
            icon: "format_size"
            hue: 0
            lobes: 8
            title: Lang.t("Interface size")
            description: Lang.t("The shell restarts briefly to apply this.")

            // Button group: the letters show the size you get.
            extra: RowLayout {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [
                        { value: 0.65, label: Lang.t("Small"), px: 13 },
                        { value: 0.75, label: Lang.t("Default"), px: 16 },
                        { value: 0.9, label: Lang.t("Large"), px: 20 },
                        { value: 1.0, label: Lang.t("Huge"), px: 24 }
                    ]
                    Pressable {
                        id: size
                        required property var modelData
                        readonly property bool current: Math.abs(Config.uiScale - modelData.value) < 0.01
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 72
                        color: current ? M3.Md.primary : M3.Md.surfaceContainerHigh
                        tint: current ? M3.Md.primaryInk : M3.Md.surfaceInk
                        restRadius: current ? Theme.cornerFull : Theme.cornerL
                        pressedRadius: Theme.cornerM
                        Behavior on color { Tint {} }
                        onClicked: Config.uiScale = modelData.value

                        Column {
                            anchors.centerIn: parent
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: "Aa"
                                font.pixelSize: size.modelData.px
                                font.weight: Font.Bold
                                color: size.current ? M3.Md.primaryInk : M3.Md.surfaceInk
                            }
                            Label {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: size.modelData.label
                                font.pixelSize: Theme.textLabelS
                                color: size.current ? M3.Md.primaryInk : M3.Md.surfaceVariantInk
                            }
                        }
                    }
                }
            }
        }
    }

    SegGroup {
        title: Lang.t("Text")
        SegItem {
            icon: "font_download"
            hue: 1
            lobes: 0
            title: Lang.t("Font")
            description: Lang.t("Used everywhere in the shell: ") + Theme.font
            extra: Flow {
                Layout.fillWidth: true
                spacing: 6
                Repeater {
                    model: [""].concat(["Roboto Flex", "Roboto", "Inter", "Noto Sans", "Adwaita Sans", "Cantarell", "Open Sans", "Ubuntu", "DejaVu Sans", "Liberation Sans"]
                        .filter(f => Theme.families.includes(f)))
                    Pressable {
                        id: face
                        required property string modelData
                        readonly property bool current: Config.font === modelData
                        width: faceLabel.implicitWidth + 34
                        height: 42
                        color: current ? M3.Md.primary : M3.Md.surfaceContainerHigh
                        tint: current ? M3.Md.primaryInk : M3.Md.surfaceInk
                        restRadius: current ? Theme.cornerFull : Theme.cornerM
                        Behavior on color { Tint {} }
                        onClicked: Config.font = modelData
                        Label {
                            id: faceLabel
                            anchors.centerIn: parent
                            text: face.modelData || Lang.t("Automatic")
                            font.family: face.modelData || Theme.font
                            font.weight: Font.DemiBold
                            color: face.current ? M3.Md.primaryInk : M3.Md.surfaceInk
                        }
                    }
                }
            }
        }
    }

    SegGroup {
        visible: Compositor.supported
        title: Lang.t("Bar")
        SegItem {
            icon: "notifications"
            title: Lang.t("Notification bell")
            Dropdown {
                width: 160
                value: Config.bellZone
                options: [{value: "", label: Lang.t("Off")}, {value: "left", label: Lang.t("Left")},
                    {value: "center", label: Lang.t("Centre")}, {value: "right", label: Lang.t("Right")}]
                onPicked: v => Config.bellZone = v
            }
        }
        SegItem {
            icon: "touch_app"
            title: Lang.t("Open tray menus with left click")
            description: Lang.t("Right click activates the app instead.")
            Toggle { checked: Config.trayMenuFirst; onToggled: v => Config.trayMenuFirst = v }
        }
        SegItem {
            icon: "palette"
            title: Lang.t("Bar colour")
            Row {
                spacing: 10
                Rectangle {
                    width: 130; height: 40; radius: 20
                    color: M3.Md.surfaceContainerHigh
                    TextInput {
                        anchors.centerIn: parent
                        color: M3.Md.surfaceInk
                        text: Config.barTint || String(Style.barBase)
                        selectByMouse: true
                        maximumLength: 7
                        onEditingFinished: {
                            if (/^#[0-9a-f]{6}$/i.test(text)) Config.barTint = text
                            else text = Qt.binding(() => Config.barTint || String(Style.barBase))
                        }
                    }
                }
                Rectangle { width: 40; height: 40; radius: 20; color: Style.barBase }
                IconBtn { icon: "restart_alt"; label: Lang.t("Reset"); onClicked: { Config.barTint = ""; Config.barOpacity = -1 } }
            }
        }
        SliderItem {
            icon: "opacity"
            title: Lang.t("Bar opacity")
            suffix: "%"
            value: Config.barOpacity < 0 ? (Style.macos ? 78 : 100) : Config.barOpacity
            onChanged: v => Config.barOpacity = v
        }
        SliderItem {
            visible: Style.dock
            icon: "dock_to_bottom"
            title: Lang.t("Dock opacity")
            suffix: "%"
            value: Config.dockOpacity
            onChanged: v => Config.dockOpacity = v
        }
        SegItem {
            icon: "schedule"
            title: Lang.t("Clock position")
            Dropdown {
                width: 180
                value: Config.clockZone
                options: page.zones
                onPicked: v => Config.clockZone = v
            }
        }
        SegItem {
            icon: "workspaces"
            title: Lang.t("Workspace position")
            Dropdown {
                width: 180
                value: Config.workspaceZone
                options: page.zones
                onPicked: v => Config.workspaceZone = v
            }
        }
        SegItem {
            icon: "calendar_today"
            title: Lang.t("Clock layout")
            Dropdown {
                width: 180
                value: Config.barClockLayout
                options: [{value: "", label: Lang.t("Style default")}, {value: "split", label: Lang.t("Split")},
                    {value: "stacked", label: Lang.t("Stacked")}, {value: "inline", label: Lang.t("Inline")}]
                onPicked: v => Config.barClockLayout = v
            }
        }
        SegItem {
            icon: "swap_horiz"
            title: Lang.t("Clock before workspaces")
            description: Lang.t("Applies when both share a position.")
            Toggle { checked: Config.clockFirst; onToggled: v => Config.clockFirst = v }
        }
        SegItem {
            icon: "tag"
            title: Lang.t("Number unnamed active workspaces")
            Toggle { checked: Config.workspaceNumbers; onToggled: v => Config.workspaceNumbers = v }
        }
        SliderItem {
            icon: "space_bar"
            title: Lang.t("Clock and workspace spacing")
            from: 0
            to: 32
            suffix: " px"
            value: Config.barPairGap
            onChanged: v => Config.barPairGap = v
        }
        SliderItem {
            icon: "space_bar"
            title: Lang.t("Workspace dot spacing")
            from: 12
            to: 28
            suffix: " px"
            value: Config.workspaceStep
            onChanged: v => Config.workspaceStep = v
        }
        SegItem {
            icon: "blur_on"
            title: Lang.t("Blur behind the bar")
            description: Lang.t("Requires compositor blur support and a translucent background.")
            Toggle { checked: Config.barBlur; onToggled: v => Config.barBlur = v }
        }
        SegItem {
            visible: Style.dock
            icon: "blur_on"
            title: Lang.t("Blur behind the dock")
            description: Lang.t("Requires compositor blur support and a translucent background.")
            Toggle { checked: Config.dockBlur; onToggled: v => Config.dockBlur = v }
        }
        SegItem {
            icon: "restart_alt"
            title: Lang.t("Reset bar layout and dock appearance")
            IconBtn {
                icon: "restart_alt"
                label: Lang.t("Reset")
                onClicked: {
                    Config.clockZone = ""; Config.workspaceZone = ""; Config.barClockLayout = ""
                    Config.clockFirst = true; Config.barPairGap = 12; Config.workspaceStep = 14
                    Config.workspaceNumbers = false; Config.barBlur = true
                    Config.dockBlur = false; Config.dockOpacity = 82
                }
            }
        }
        SegItem {
            icon: "cancel_presentation"
            hue: 1
            lobes: 0
            title: Lang.t("Window buttons")
            description: Lang.t("Close, minimise and fill the screen for the active window. Right-click the third for snap layouts (also Super + Z).")
            Toggle { checked: Config.windowButtons; onToggled: v => Config.windowButtons = v }
        }
        SegItem {
            visible: Config.windowButtons && Compositor.supported
            icon: "palette"
            title: Lang.t("Window button colours")
            Row {
                spacing: 8
                Repeater {
                    model: [M3.Md.error, M3.Md.tertiary, M3.Md.primary]
                    Rectangle {
                        required property int index
                        required property color modelData
                        width: 102; height: 40; radius: 20
                        color: M3.Md.surfaceContainerHigh
                        TextInput {
                            anchors.centerIn: parent
                            color: M3.Md.surfaceInk
                            text: Config.windowTones[parent.index] || String(parent.modelData)
                            maximumLength: 7
                            selectByMouse: true
                            onEditingFinished: {
                                const next = Array.from(Config.windowTones)
                                while (next.length < 3) next.push("")
                                next[parent.index] = /^#[0-9a-f]{6}$/i.test(text) ? text : ""
                                Config.windowTones = next
                            }
                        }
                    }
                }
                IconBtn { icon: "restart_alt"; label: Lang.t("Reset"); onClicked: Config.windowTones = [] }
            }
        }
        SegItem {
            visible: Compositor.name === "hyprland"
            icon: "workspaces"
            hue: 2
            lobes: 4
            title: Lang.t("Workspaces shown")
            description: Lang.t("Minimum number of workspace dots in the bar.")
            Row {
                spacing: 4
                IconBtn { icon: "remove"; size: 40; tonal: true; onClicked: Config.workspaceCount = Math.max(1, Config.workspaceCount - 1) }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    horizontalAlignment: Text.AlignHCenter
                    text: Config.workspaceCount
                    font.pixelSize: Theme.textTitle + 2
                    font.weight: Font.Bold
                }
                IconBtn { icon: "add"; size: 40; tonal: true; onClicked: Config.workspaceCount = Math.min(20, Config.workspaceCount + 1) }
            }
        }
    }

    SegGroup {
        title: Lang.t("Desktop")
        SegItem {
            icon: "desktop_windows"
            hue: 3
            lobes: 0
            title: Lang.t("Desktop icons")
            description: Lang.t("Files and folders from your Desktop folder, on the wallpaper.")
            Toggle { checked: Config.desktopIcons; onToggled: v => Config.desktopIcons = v }
        }
        SegItem {
            icon: "schedule"
            hue: 5
            lobes: 8
            title: Lang.t("Clock in the bar")
            description: Lang.t("24-hour time, seconds and more are on the Date & time page.")
            clickable: true
            onClicked: Shell.openSettings("datetime")
            MIcon { icon: "chevron_right"; size: 22; color: M3.Md.surfaceVariantInk }
        }
    }

    SegGroup {
        title: Lang.t("Screenshots")
        SegItem {
            icon: "draw"
            hue: 2
            lobes: 8
            title: Lang.t("Edit before saving")
            description: Lang.t("Opens each screenshot in an editor to add arrows, text or blur. Needs the package “swappy”.")
            Toggle { checked: Config.screenshotEdit; onToggled: v => Config.screenshotEdit = v }
        }
    }

    SegGroup {
        title: Lang.t("Behaviour")
        SegItem {
            icon: "animation"
            hue: 4
            lobes: 5
            title: Lang.t("Reduce motion")
            description: Lang.t("Turn animations off.")
            Toggle { checked: Config.reduceMotion; onToggled: v => Config.reduceMotion = v }
        }
    }
}
