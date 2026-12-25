import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    spacing: 24

    readonly property var partNames: ({
        start: Lang.t("Start"), tasks: Lang.t("Apps"), workspaces: Lang.t("Workspaces"), clock: Lang.t("Clock"),
        tray: Lang.t("Tray"), status: Lang.t("Quick settings"), windows: Lang.t("Window buttons")
    })
    readonly property var partIcons: ({
        start: "grid_view", tasks: "apps", workspaces: "view_carousel", clock: "schedule",
        tray: "keyboard_arrow_up", status: "wifi", windows: "select_window"
    })
    // Pills: move a part within its pill or to another one.
    function pillList(side) { return Array.from(Style.pills[side]) }
    function setPill(side, list) {
        if (side === "left") Config.winPillsLeft = list
        else if (side === "center") Config.winPillsCenter = list
        else Config.winPillsRight = list
    }
    function placePart(part, side, index) {
        for (const s of ["left", "center", "right"]) {
            const l = pillList(s)
            const i = l.indexOf(part)
            if (i >= 0 && s !== side) { l.splice(i, 1); setPill(s, l) }
        }
        const l = pillList(side).filter(p => p !== part)
        l.splice(Math.max(0, Math.min(index, l.length)), 0, part)
        setPill(side, l)
    }
    function removePart(part, side) { setPill(side, pillList(side).filter(p => p !== part)) }

    // Back to how a style looks when it is new. Only the style's own settings.
    function restoreDefaults() {
        if (Config.style === "windows") {
            Config.winAutoHide = false
            Config.winSize = ""
            Config.winSmall = false
            Config.startIcon = "symbol"
            if (Config.winVariant === "pills") {
                Config.winPillsLeft = Style.pillDefaults.left
                Config.winPillsCenter = Style.pillDefaults.center
                Config.winPillsRight = Style.pillDefaults.right
                Config.winPillGap = 6
            } else {
                Config.winAlign = "center"
                Config.winWorkspaces = true
            }
        } else if (Config.style === "macos") {
            Config.macDockAutoHide = false
            Config.startIcon = "symbol"
        } else {
            Config.voidSize = "normal"
        }
    }

    readonly property var styleList: [
        { id: "voidline", name: "Voidline", text: Lang.t("Connected bar, screen frame and panels that grow out of it.") },
        { id: "windows", name: "Windows", text: Lang.t("Taskbar at the bottom with a start menu and running apps.") },
        { id: "macos", name: "macOS", text: Lang.t("Menu bar on top and a floating dock.") }
    ]
    readonly property var current: styleList.find(x => x.id === Config.style) ?? styleList[0]
    readonly property var variants: ({
        voidline: [{ id: "small", label: Lang.t("Small"), icon: "text_decrease" }, { id: "normal", label: Lang.t("Normal"), icon: "text_fields" }, { id: "big", label: Lang.t("Large"), icon: "text_increase" }],
        windows: [{ id: "taskbar", label: Lang.t("Taskbar"), icon: "call_to_action" }, { id: "pills", label: Lang.t("Pill groups"), icon: "view_week" }],
        macos: [{ id: "dock", label: Lang.t("Dock shown"), icon: "dock_to_bottom" }, { id: "hidden", label: Lang.t("Hide the dock"), icon: "expand_more" }]
    })
    function variantOf(style) {
        return style === "voidline" ? (Config.voidSize || "normal") : style === "windows" ? (Config.winVariant === "pills" ? "pills" : "taskbar") : (Config.macDockAutoHide ? "hidden" : "dock")
    }
    function setVariant(style, v) {
        if (style === "voidline") Config.voidSize = v
        else if (style === "windows") Config.winVariant = v
        else Config.macDockAutoHide = v === "hidden"
    }

    // The three styles as a carousel: the chosen one large, the others
    // narrow and cropped (Material's multi-browse carousel). The preview on
    // top, the name below it, so nothing covers the bars.
    Row {
        id: carousel
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(440, Math.max(260, width * 0.38))
        spacing: 8
        readonly property real big: Math.min(width * 0.62, (height - 72) * 1.6 + 16)
        readonly property real small: (width - big - spacing * 2) / 2
        Repeater {
            model: page.styleList
            M3.Interactive {
                id: card
                required property var modelData
                readonly property bool chosen: Config.style === modelData.id
                width: chosen ? carousel.big : carousel.small
                height: carousel.height
                restRadius: M3.Md.cornerXL
                pressedRadius: M3.Md.cornerXL
                color: chosen ? M3.Md.surfaceContainerHigh : M3.Md.surfaceContainer
                ink: M3.Md.surfaceInk
                Behavior on width { NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                onClicked: Config.style = modelData.id
                ClippingRectangle {
                    x: 8; y: 8
                    width: parent.width - 16
                    height: parent.height - 16 - 56
                    radius: M3.Md.cornerXL - 8
                    color: M3.Md.surface
                    // Drawn at full size, cropped at the sides when the card is narrow.
                    Item {
                        anchors.centerIn: parent
                        width: (carousel.height - 72) * 1.6
                        height: carousel.height - 72
                            StyleMini { anchors.fill: parent; kind: card.modelData.id }
                    }
                }
                Row {
                    anchors { left: parent.left; leftMargin: 20; bottom: parent.bottom; bottomMargin: 8 }
                    height: 56
                    spacing: 12
                    M3.Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        role: card.chosen ? "titleLarge" : "titleMedium"
                        emphasized: card.chosen
                        text: card.modelData.name
                        color: card.chosen ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk
                    }
                    Rectangle {
                        visible: card.chosen
                        anchors.verticalCenter: parent.verticalCenter
                        width: chosenRow.implicitWidth + 20; height: 28; radius: 14
                        color: M3.Md.primary
                        Row { id: chosenRow; anchors.centerIn: parent; spacing: 4
                            M3.Icon { name: "check"; size: 16; color: M3.Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                            M3.Txt { role: "labelLarge"; text: Lang.t("Active"); color: M3.Md.primaryInk; anchors.verticalCenter: parent.verticalCenter } }
                    }
                }
            }
        }
    }

    // Variant and colour intensity, and in wide windows the colour scheme
    // they make, side by side.
    GridLayout {
        id: split
        Layout.fillWidth: true
        columns: page.width >= 980 ? 2 : 1
        columnSpacing: 24
        rowSpacing: 32
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 32
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 16
                Column {
                    Layout.fillWidth: true
                    M3.Txt { role: "headlineSmall"; text: page.current.name }
                    M3.Txt { width: parent.width; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap; text: page.current.text }
                }
                M3.Segmented {
                    Layout.fillWidth: true
                    fill: true
                    options: page.variants[Config.style] ?? []
                    value: page.variantOf(Config.style)
                    onPicked: id => page.setVariant(Config.style, id)
                }
                M3.Txt {
                    Layout.fillWidth: true
                    role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                    text: Config.style === "voidline"
                        ? Lang.t("Size of the bar: clock on the left, app menu and workspaces in the middle, symbols on the right. The frame stays just as narrow.")
                        : Config.style === "windows" && Config.winVariant === "pills"
                        ? Lang.t("Pill groups: workspaces on the left, start and apps in the middle, symbols and clock on the right.")
                        : Lang.t("The preview uses your wallpaper as it is and the palette at the chosen intensity.")
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    M3.Button { icon: "desktop_windows"; text: Lang.t("View the desktop"); onClicked: Shell.openSettings("desktop") }
                    M3.Button { variant: "tonal"; icon: "lock"; text: Lang.t("Lock screen"); onClicked: Shell.openSettings("lockscreen") }
                    M3.Button { variant: "tonal"; icon: "waving_hand"; text: Lang.t("Shell screens"); onClicked: Shell.openSettings("screens") }
                    M3.Button { variant: "tonal"; icon: "palette"; text: Lang.t("Bar colour: %1").arg(M3.Md.barOwnColour ? Lang.t("Own colour") : ({ neutral: Lang.t("Neutral"), tinted: Lang.t("Tinted"), accent: Lang.t("Accent"), glass: Lang.t("Glass") })[M3.Md.barTone]); onClicked: Shell.openSettings("desktop") }
                }
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 8
                Item {
                    Layout.fillWidth: true; implicitHeight: 32
                    M3.Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: Lang.t("Colour intensity"); color: M3.Md.primary }
                    M3.Txt { anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: Theme.intensityName(Config.colorIntensity); color: M3.Md.surfaceVariantInk }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: sl.height + names.height + 40
                    radius: M3.Md.cornerL
                    color: M3.Md.surfaceContainer
                    M3.Slider {
                        id: sl
                        x: 20; y: 24
                        width: parent.width - 40
                        value: Config.colorIntensity
                        stops: 5
                        labelOf: v => Theme.intensityName(v) + " · " + Math.round(v * 100) + " %"
                        onMoved: v => Config.colorIntensity = Math.round(v * 20) / 20
                    }
                    Row {
                        id: names
                        anchors { left: sl.left; right: sl.right; top: sl.bottom; topMargin: 4 }
                        Repeater {
                            model: [Lang.t("Subtle"), Lang.t("Soft"), Lang.t("Standard"), Lang.t("Rich"), Lang.t("Vivid")]
                            M3.Txt {
                                required property int index
                                required property string modelData
                                width: names.width / 5
                                horizontalAlignment: index === 0 ? Text.AlignLeft : index === 4 ? Text.AlignRight : Text.AlignHCenter
                                role: "labelMedium"; text: modelData
                                readonly property bool near: Math.abs(index / 4 - Config.colorIntensity) < 0.13
                                emphasized: near
                                color: near ? M3.Md.primary : M3.Md.surfaceVariantInk
                            }
                        }
                    }
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                title: Lang.t("Appearance")
                M3.ListItem { icon: "dark_mode"; accent: 4; lobes: 8; headline: Lang.t("Dark mode"); supporting: Lang.t("Light or dark, for the whole shell")
                    toggle: true; checked: Config.dark; onClicked: Config.dark = !Config.dark }
                M3.ListItem { icon: "palette"; accent: 2; lobes: 5; headline: Lang.t("Accent colour and wallpaper"); supporting: Lang.t("On the page Wallpaper & colours"); chevron: true
                    onClicked: Shell.openSettings("colours") }
            }
        }

        // ---- supporting pane: the scheme at this intensity ----
        Rectangle {
            visible: split.columns === 2
            Layout.preferredWidth: Math.min(420, (split.width - split.columnSpacing) * 0.4)
            Layout.alignment: Qt.AlignTop
            implicitHeight: scheme.height + 48
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerLow
            Column {
                id: scheme
                x: 24; y: 24
                width: parent.width - 48
                spacing: 16
                Column {
                    width: parent.width
                    M3.Txt { role: "titleMedium"; text: Lang.t("Colour scheme") }
                    M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                        text: Lang.t("From your accent colour, at %1 intensity").arg(Theme.intensityName(Config.colorIntensity).toLowerCase()) }
                }
                Grid {
                    width: parent.width
                    columns: 3
                    spacing: 8
                    Repeater {
                        model: [
                            { n: "Primary", c: M3.Md.primary, i: M3.Md.primaryInk },
                            { n: "Secondary", c: M3.Md.secondary, i: M3.Md.secondaryInk },
                            { n: "Tertiary", c: M3.Md.tertiary, i: M3.Md.tertiaryInk },
                            { n: "Container", c: M3.Md.primaryContainer, i: M3.Md.primaryContainerInk },
                            { n: "Container", c: M3.Md.secondaryContainer, i: M3.Md.secondaryContainerInk },
                            { n: "Container", c: M3.Md.tertiaryContainer, i: M3.Md.tertiaryContainerInk }
                        ]
                        Rectangle {
                            required property var modelData
                            width: (scheme.width - 16) / 3; height: 72
                            radius: M3.Md.cornerM
                            color: modelData.c
                            M3.Txt { x: 10; y: 8; role: "labelMedium"; text: modelData.n; color: modelData.i }
                            M3.Txt { x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 6; role: "labelSmall"; text: String(modelData.c).toUpperCase(); color: modelData.i; opacity: 0.8 }
                        }
                    }
                }
                M3.Txt { role: "labelLarge"; text: Lang.t("Surfaces"); color: M3.Md.surfaceVariantInk }
                Row {
                    width: parent.width
                    Repeater {
                        model: [M3.Md.surfaceContainerLowest, M3.Md.surface, M3.Md.surfaceContainerLow, M3.Md.surfaceContainer, M3.Md.surfaceContainerHigh, M3.Md.surfaceContainerHighest]
                        Rectangle {
                            required property color modelData
                            required property int index
                            width: scheme.width / 6; height: 48
                            color: modelData
                            topLeftRadius: index === 0 ? M3.Md.cornerM : 0; bottomLeftRadius: index === 0 ? M3.Md.cornerM : 0
                            topRightRadius: index === 5 ? M3.Md.cornerM : 0; bottomRightRadius: index === 5 ? M3.Md.cornerM : 0
                            border.width: 1; border.color: M3.Md.outlineVariant
                        }
                    }
                }
            }
        }
    }





    // Windows and macOS: what the start button shows.
    M3.ListGroup {
        visible: Config.style === "windows" || Config.style === "macos"
        Layout.fillWidth: true
        title: Lang.t("Start button")
        M3.ListItem {
            icon: "token"; accent: 5; lobes: 9
            headline: Lang.t("Symbol on the start button")
            supporting: Style.macos ? Lang.t("For the menu in the top left and the apps button in the dock.") : Lang.t("The style's own symbol, the Voidline logo, or the logo in one colour.")
            interactive: false
            trailing: Component { M3.Segmented { options: [{ id: "symbol", label: Lang.t("Symbol") }, { id: "logo", label: Lang.t("Logo") }, { id: "mono", label: Lang.t("One colour") }]; value: Config.startIcon; onPicked: id => Config.startIcon = id } }
        }
    }



    // Only for the Windows style: how its taskbar behaves.
    M3.ListGroup {
        visible: Config.style === "windows"
        Layout.fillWidth: true
        title: Lang.t("Taskbar")
        M3.ListItem {
            icon: "vertical_align_bottom"; accent: 1; lobes: 4
            headline: Lang.t("Hide the taskbar automatically")
            supporting: Lang.t("Windows get the whole screen; the taskbar comes up when the pointer reaches the bottom edge.")
            toggle: true; checked: Config.winAutoHide
            onClicked: Config.winAutoHide = !Config.winAutoHide
        }
        M3.ListItem {
            visible: !Style.winPills
            icon: "format_align_center"; accent: 2; lobes: 8
            headline: Lang.t("Taskbar buttons")
            supporting: Lang.t("Start and your apps in the middle, or on the left.")
            interactive: false
            trailing: Component { M3.Segmented { options: [{ id: "center", label: Lang.t("Middle") }, { id: "left", label: Lang.t("Left") }]; value: Config.winAlign; onPicked: id => Config.winAlign = id } }
        }
        M3.ListItem {
            icon: "height"; accent: 3; lobes: 5
            headline: Lang.t("Taskbar size")
            supporting: Lang.t("How tall the taskbar is, and its buttons with it.")
            interactive: false
            trailing: Component { M3.Segmented { options: [{ id: "small", label: Lang.t("Small") }, { id: "normal", label: Lang.t("Normal") }, { id: "big", label: Lang.t("Large") }]; value: Style.winSize; onPicked: id => { Config.winSize = id; Config.winSmall = false } } }
        }
        M3.ListItem {
            visible: !Style.winPills
            icon: "view_carousel"; accent: 4; lobes: 9
            headline: Lang.t("Workspaces on the taskbar")
            supporting: Lang.t("The dots for your workspaces next to the buttons.")
            toggle: true; checked: Style.workspaceZone !== "off"
            onClicked: { const v = Style.workspaceZone === "off"; Config.workspaceZone = ""; Config.winWorkspaces = v }
        }
    }


    // Windows pills: the three pills side by side, as on the taskbar. Drag
    // the parts between them, or into the tray below to take them off.
    // Without a mouse: pick a part, then use the buttons that appear.
    property string picked: ""
    readonly property string pickedSide: ["left", "center", "right"].find(s => Style.pills[s].includes(picked)) ?? ""
    readonly property var unplaced: Style.pillParts.filter(p => !["left", "center", "right"].some(s => Style.pills[s].includes(p)))
    readonly property var sideNames: ({ left: Lang.t("Left"), center: Lang.t("Middle"), right: Lang.t("Right") })

    component PartChip: Pressable {
        id: chip
        required property string part
        property bool placed: false
        readonly property bool chosen: page.picked === part
        implicitWidth: chipRow.implicitWidth + 20
        implicitHeight: 40
        restRadius: Theme.cornerFull
        color: chosen ? M3.Md.primary : (placed ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh)
        label: page.partNames[part]
        onClicked: page.picked = chosen ? "" : part
        Drag.active: dragger.active
        Drag.keys: ["voidline-part"]
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        DragHandler {
            id: dragger
            target: chip
            onActiveChanged: {
                if (active) page.picked = ""
                else chip.Drag.drop()
            }
        }
        // While dragged it floats above everything and leaves a gap behind.
        states: State {
            when: dragger.active
            ParentChange { target: chip; parent: pillEditor }
            PropertyChanges { target: chip; z: 10; scale: 1.05 }
        }
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 6
            MIcon {
                anchors.verticalCenter: parent.verticalCenter
                icon: chip.placed ? page.partIcons[chip.part] : "add"
                size: 18
                color: chip.chosen ? M3.Md.primaryInk : (chip.placed ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk)
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: page.partNames[chip.part]
                font.pixelSize: Theme.textLabel + 1
                font.weight: Font.DemiBold
                color: chip.chosen ? M3.Md.primaryInk : (chip.placed ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk)
            }
        }
    }
    component ToolBtn: Pressable {
        id: tb
        property string text: ""
        property string glyph: ""
        implicitWidth: tbRow.implicitWidth + 28
        implicitHeight: 40
        label: text
        color: M3.Md.surfaceContainerHigh
        Row {
            id: tbRow
            anchors.centerIn: parent
            spacing: 6
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: tb.glyph; size: 18 }
            Label { anchors.verticalCenter: parent.verticalCenter; text: tb.text; font.weight: Font.DemiBold }
        }
    }

    M3.ListGroup {
        visible: Config.style === "windows" && Style.winPills
        Layout.fillWidth: true
        title: Lang.t("Pills")
        Rectangle {
            property bool first: true
            property bool last: false
            width: parent ? parent.width : 0
            implicitHeight: pillCol.implicitHeight + 32
            topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS; topRightRadius: topLeftRadius
            bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS; bottomRightRadius: bottomLeftRadius
            color: M3.Md.surfaceContainer
            ColumnLayout {
                id: pillCol
                x: 16; y: 16; width: parent.width - 32
                spacing: 12
                M3.Txt { role: "bodyLarge"; text: Lang.t("What each pill holds") }
                M3.Txt { Layout.fillWidth: true; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                    text: Lang.t("Drag parts between the pills, or into the tray below to take them off. Or click a part and use the buttons.") }
                Item {
                id: pillEditor
                Layout.fillWidth: true
                implicitHeight: lanes.height + trayBox.height + (toolbar.visible ? toolbar.height + 10 : 0) + 12

                // The three pills: in one row like on the taskbar when they
                // fit, otherwise one under the other.
                Rectangle {
                    id: lanes
                    readonly property var sides: ["left", "center", "right"]
                    // From what the pills hold, not their current width.
                    readonly property real needed: laneItems.count === 3
                        ? [0, 1, 2].reduce((sum, i) => sum + Math.max(100, laneItems.itemAt(i).contentWidth + 8), 0) + 36 : 0
                    readonly property bool inRow: needed > 0 && needed <= width
                    // The middle pill sits in the middle, or in the middle of
                    // the gap when a wide pill on one side leaves no room.
                    function middleX(w) {
                        const l = laneItems.itemAt(0), r = laneItems.itemAt(2)
                        if (!l || !r) return (width - w) / 2
                        const from = l.x + l.width + 8, to = r.x - 8
                        const centred = (width - w) / 2
                        return centred >= from && centred + w <= to ? centred : from + (to - from - w) / 2
                    }
                    width: parent.width
                    height: inRow ? 68 : 3 * 56 + 16
                    radius: Theme.cornerL
                    color: M3.Md.surfaceContainerLow
                    Repeater {
                        id: laneItems
                        model: lanes.sides
                        Rectangle {
                            id: lane
                            required property string modelData
                            required property int index
                            readonly property var parts: Style.pills[modelData]
                            readonly property bool hot: drop.containsDrag
                            readonly property real contentWidth: laneRow.implicitWidth
                            x: !lanes.inRow ? 10 : modelData === "left" ? 10 : (modelData === "right" ? lanes.width - width - 10 : lanes.middleX(width))
                            y: lanes.inRow ? 10 : 8 + index * 56
                            width: lanes.inRow ? Math.max(100, laneRow.implicitWidth + 8) : lanes.width - 20
                            height: 48
                            radius: height / 2
                            color: hot ? M3.Md.primaryContainer : M3.Md.surfaceContainerHigh
                            border.width: hot ? 2 : 0
                            border.color: M3.Md.primary
                            Behavior on color { ColorAnimation { duration: 120 } }
                            Label {
                                id: laneName
                                visible: !lanes.inRow
                                x: 18
                                anchors.verticalCenter: parent.verticalCenter
                                width: 64
                                text: page.sideNames[lane.modelData]
                                font.pixelSize: Theme.textLabel
                                font.weight: Font.Bold
                                color: M3.Md.primary
                            }
                            Row {
                                id: laneRow
                                x: lanes.inRow ? (parent.width - width) / 2 : laneName.x + laneName.width
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 4
                                Repeater {
                                    model: lane.parts
                                    PartChip { required property string modelData; part: modelData; placed: true }
                                }
                            }
                            Label {
                                visible: lane.parts.length === 0
                                x: lanes.inRow ? (parent.width - width) / 2 : laneRow.x + 6
                                anchors.verticalCenter: parent.verticalCenter
                                text: Lang.t("Empty")
                                font.pixelSize: Theme.textLabel
                                color: M3.Md.surfaceVariantInk
                            }
                            DropArea {
                                id: drop
                                anchors.fill: parent
                                anchors.margins: -6
                                keys: ["voidline-part"]
                                onDropped: d => {
                                    // Before the first part whose middle lies right of the drop.
                                    const x = d.x - 6 - laneRow.x
                                    const others = laneRow.children.filter(c => c.part !== undefined && c.part !== d.source.part)
                                    page.placePart(d.source.part, lane.modelData, others.filter(c => c.x + c.width / 2 < x).length)
                                }
                            }
                        }
                    }
                }

                // Parts not on the taskbar; dropping a part here takes it off.
                Rectangle {
                    id: trayBox
                    y: lanes.height + 8
                    width: parent.width
                    height: Math.max(56, trayFlow.implicitHeight + 16)
                    radius: Theme.cornerL
                    color: trayDrop.containsDrag ? M3.Md.errorContainer : M3.Md.surfaceContainerLow
                    border.width: trayDrop.containsDrag ? 2 : 0
                    border.color: M3.Md.error
                    Flow {
                        id: trayFlow
                        x: 14
                        y: 8
                        width: parent.width - 28
                        spacing: 6
                        Label {
                            height: 40
                            verticalAlignment: Text.AlignVCenter
                            rightPadding: 6
                            text: page.unplaced.length > 0 ? Lang.t("Not on the taskbar:") : Lang.t("Everything is on the taskbar. Drop a part here to take it off.")
                            font.pixelSize: Theme.textLabel
                            color: M3.Md.surfaceVariantInk
                        }
                        Repeater {
                            model: page.unplaced
                            PartChip { required property string modelData; part: modelData }
                        }
                    }
                    DropArea {
                        id: trayDrop
                        anchors.fill: parent
                        keys: ["voidline-part"]
                        onDropped: d => {
                            const side = ["left", "center", "right"].find(s => Style.pills[s].includes(d.source.part))
                            if (side) page.removePart(d.source.part, side)
                        }
                    }
                }

                // Buttons for the picked part: the way without dragging.
                Row {
                    id: toolbar
                    y: trayBox.y + trayBox.height + 10
                    spacing: 6
                    visible: page.picked !== ""
                    height: 40
                    readonly property var list: page.pickedSide ? Style.pills[page.pickedSide] : []
                    readonly property int at: list.indexOf(page.picked)
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        rightPadding: 6
                        text: page.partNames[page.picked] ?? ""
                        font.weight: Font.Bold
                        color: M3.Md.primary
                    }
                    ToolBtn {
                        visible: page.pickedSide !== "" && (toolbar.at > 0 || page.pickedSide !== "left")
                        glyph: "arrow_back"
                        text: Lang.t("Move left")
                        onClicked: toolbar.at > 0 ? page.placePart(page.picked, page.pickedSide, toolbar.at - 1)
                            : page.placePart(page.picked, page.pickedSide === "right" ? "center" : "left", 99)
                    }
                    ToolBtn {
                        visible: page.pickedSide !== "" && (toolbar.at < toolbar.list.length - 1 || page.pickedSide !== "right")
                        glyph: "arrow_forward"
                        text: Lang.t("Move right")
                        onClicked: toolbar.at < toolbar.list.length - 1 ? page.placePart(page.picked, page.pickedSide, toolbar.at + 1)
                            : page.placePart(page.picked, page.pickedSide === "left" ? "center" : "right", 0)
                    }
                    ToolBtn {
                        visible: page.pickedSide !== ""
                        glyph: "remove"
                        text: Lang.t("Take off")
                        onClicked: { page.removePart(page.picked, page.pickedSide); page.picked = "" }
                    }
                    Repeater {
                        model: page.pickedSide === "" && page.picked !== "" ? ["left", "center", "right"] : []
                        ToolBtn {
                            required property string modelData
                            glyph: "add"
                            text: page.sideNames[modelData]
                            onClicked: page.placePart(page.picked, modelData, 99)
                        }
                    }
                }
            }
            }
        }
        M3.ListItem {
            icon: "space_bar"; accent: 3; lobes: 4
            headline: Lang.t("Spacing")
            supporting: Lang.t("Room between the things in one pill.")
            interactive: false
            trailing: Component { M3.Segmented { options: [{ id: 2, label: Lang.t("Tight") }, { id: 6, label: Lang.t("Normal") }, { id: 12, label: Lang.t("Roomy") }]; value: Style.pillGap <= 2 ? 2 : (Style.pillGap >= 12 ? 12 : 6); onPicked: id => Config.winPillGap = id } }
        }
    }




    M3.ListGroup {
        Layout.fillWidth: true
        M3.ListItem {
            icon: "restart_alt"; accent: 0; lobes: 0
            headline: Lang.t("Restore defaults")
            supporting: Config.style === "windows" ? (Style.winPills ? Lang.t("Restores the pills, their spacing, size and start button.") : Lang.t("Restores the taskbar's alignment, size, workspaces and start button."))
                : Config.style === "macos" ? Lang.t("Restores the dock and the start button.") : Lang.t("Restores the bar size.")
            onClicked: page.restoreDefaults()
        }
    }

    M3.ListGroup {
        Layout.fillWidth: true
        title: Lang.t("Good to know")
        M3.ListItem { icon: "keyboard"; accent: 1; lobes: 4; headline: Lang.t("Switch from the keyboard"); supporting: Lang.t("Super + Alt + S moves to the next style."); interactive: false }
        M3.ListItem { icon: "minimize"; accent: 2; lobes: 8; headline: Lang.t("Minimise windows"); supporting: Lang.t("Super + N hides the focused window; it stays in the taskbar or dock. Super + Shift + N brings the last one back."); interactive: false }
    }
}
