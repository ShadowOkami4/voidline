import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.applets
import qs.core
import qs.services
import qs.widgets

// Widgets: cards on the desktop and small ones in the bar, one view each.
// Everything here is kept in the hidden file ~/.config/voidline/.widgets.json.
ColumnLayout {
    id: page
    spacing: 24

    // "desktop" or "bar".
    property string view: "desktop"

    // The screen the map shows.
    property string screenName: (Shell.mainScreen ? Shell.mainScreen.name : "")
    readonly property var screen: Quickshell.screens.find(s => s.name === screenName) ?? Shell.mainScreen
    readonly property string mainName: Shell.mainScreen ? Shell.mainScreen.name : ""
    function screenOf(w) { return w.screen && w.screen.length > 0 ? w.screen : mainName }
    readonly property var here: Widgets.desktop.filter(w => screenOf(w) === (screen ? screen.name : ""))

    // Rows whose options are folded open, by widget id ("bar:kind" for the bar).
    property var unfolded: []
    function fold(key) { unfolded = unfolded.includes(key) ? unfolded.filter(k => k !== key) : unfolded.concat([key]) }
    function where(w) {
        return (Quickshell.screens.length > 1 ? screenOf(w) + " · " : "")
            + (w.x < 0 || w.y < 0 ? Lang.t("%1 × %2 from the edges", Math.round(w.x), Math.round(w.y))
                : Lang.t("%1 × %2 from the top left", Math.round(w.x), Math.round(w.y)))
    }

    // ---- parts ------------------------------------------------------------------------------
    // The options of one widget: a switch or a menu each, under its row.
    component OptionList: ColumnLayout {
        id: optionList
        property var list: []
        property var values: ({})
        signal changed(string key, var value)
        Layout.fillWidth: true
        spacing: 2
        Repeater {
            model: optionList.list
            Rectangle {
                id: option
                required property var modelData
                required property int index
                Layout.fillWidth: true
                implicitHeight: 52
                radius: Theme.cornerM
                color: Theme.alpha(Theme.ink, 0.04)
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 10
                    spacing: 12
                    Label { Layout.fillWidth: true; text: option.modelData.label }
                    Toggle {
                        visible: option.modelData.type === "bool"
                        checked: optionList.values[option.modelData.key] === true
                        label: option.modelData.label
                        onToggled: v => optionList.changed(option.modelData.key, v)
                    }
                    Choice {
                        visible: option.modelData.type === "choice"
                        // Wider segments for longer words ("Opens the card").
                        segmentWidth: (option.modelData.choices || []).length > 3 ? 84
                            : (option.modelData.choices || []).some(c => String(c.label).length > 9) ? 136 : 96
                        value: optionList.values[option.modelData.key]
                        options: option.modelData.choices || []
                        onPicked: v => optionList.changed(option.modelData.key, v)
                    }
                }
            }
        }
    }

    // A widget kind to add: its shape, name and what it shows. `count` is
    // how many are already there.
    component KindTile: Pressable {
        id: tile
        property var kind: ({})
        property int count: 0
        property string action: ""
        readonly property int hue: Widgets.kinds.findIndex(k => k.kind === tile.kind.kind) + 1
        width: parent && parent.cell ? parent.cell : 260
        implicitHeight: tileColumn.implicitHeight + 32
        color: Theme.surfaceContainerHigh
        restRadius: Theme.cornerXL
        pressedRadius: Theme.cornerL
        label: tile.action + ": " + (tile.kind.label || "")
        ColumnLayout {
            id: tileColumn
            x: 16
            y: 16
            width: parent.width - 32
            spacing: 10
            RowLayout {
                Layout.fillWidth: true
                Item {
                    implicitWidth: 46
                    implicitHeight: 46
                    Blob { anchors.fill: parent; lobes: tile.kind.lobes || 0; fill: Theme.hueContainer(tile.hue) }
                    MIcon { anchors.centerIn: parent; icon: tile.kind.icon || ""; size: 24; filled: true; color: Theme.hueInk(tile.hue) }
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    implicitWidth: addRow.implicitWidth + 20
                    implicitHeight: 30
                    radius: 15
                    color: tile.hovered ? Theme.primary : Theme.secondaryContainer
                    Behavior on color { Tint {} }
                    Row {
                        id: addRow
                        anchors.centerIn: parent
                        spacing: 4
                        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "add"; size: 16; color: tile.hovered ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer }
                        Label {
                            visible: tile.count > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: tile.count
                            font.pixelSize: Theme.textLabel
                            font.weight: Font.Bold
                            color: tile.hovered ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer
                        }
                    }
                }
            }
            Label { Layout.fillWidth: true; elide: Text.ElideRight; text: tile.kind.label || ""; font.weight: Font.Bold }
            Label {
                Layout.fillWidth: true
                Layout.topMargin: -8
                wrapMode: Text.Wrap
                maximumLineCount: 2
                elide: Text.ElideRight
                text: tile.kind.hint || ""
                font.pixelSize: Theme.textLabel
                color: Theme.inkMuted
            }
        }
    }

    // A grid of KindTiles, three in a row; a lone tile keeps its third.
    component Gallery: Grid {
        readonly property real cell: Math.floor((width - 20) / 3)
        Layout.fillWidth: true
        columns: 3
        spacing: 10
    }

    // Small heading over a part of the page, with an optional note on the right.
    component Heading: RowLayout {
        property string text: ""
        property string note: ""
        Layout.fillWidth: true
        Layout.topMargin: 6
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        Label { Layout.fillWidth: true; text: parent.text; font.pixelSize: Theme.textBody; font.weight: Font.Bold; color: Theme.primary }
        Label { visible: parent.note.length > 0; text: parent.note; font.pixelSize: Theme.textLabel; color: Theme.inkMuted }
    }

    // ---- top: what there is, and which view -----------------------------------------------
    HeroCard {
        icon: page.view === "bar" ? "toolbar" : "widgets"
        lobes: 8
        active: Widgets.desktop.length + Widgets.bar.length > 0
        title: Lang.t("Widgets")
        subtitle: Widgets.desktop.length + Widgets.bar.length === 0 ? Lang.t("Nothing added yet. Pick some below.")
            : Lang.t("%1 on the desktop, %2 in the bar", Widgets.desktop.length, Widgets.bar.length)

        extra: Choice {
            Layout.fillWidth: true
            implicitHeight: 48
            value: page.view
            options: [
                { value: "desktop", label: Lang.t("On the desktop") + (Widgets.desktop.length > 0 ? "  ·  " + Widgets.desktop.length : "") },
                { value: "bar", label: Lang.t("In the bar") + (Widgets.bar.length > 0 ? "  ·  " + Widgets.bar.length : "") }
            ]
            onPicked: v => page.view = v
        }
    }

    // =========================================================================================
    // Desktop
    // =========================================================================================
    ColumnLayout {
        visible: page.view === "desktop"
        Layout.fillWidth: true
        spacing: 16

        // Desktop widgets are drawn with Voidline's own wallpaper.
        Rectangle {
            visible: Config.wallpaper.length === 0
            Layout.fillWidth: true
            implicitHeight: note.implicitHeight + 32
            radius: Theme.cornerL
            color: Theme.tertiaryContainer
            Label {
                id: note
                x: 20
                y: 16
                width: parent.width - 40
                wrapMode: Text.Wrap
                color: Theme.inkOnTertiaryContainer
                text: Lang.t("Desktop widgets need a wallpaper set in Voidline (Wallpaper & colours).")
            }
        }

        // A small picture of the screen: drag the cards to move them, click
        // one for its options.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: mapColumn.implicitHeight + 40
            radius: Theme.cornerXXL
            color: Theme.surfaceContainerHigh

            ColumnLayout {
                id: mapColumn
                x: 20
                y: 20
                width: parent.width - 40
                spacing: 14

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    MIcon { icon: "desktop_windows"; size: 20; color: Theme.primary }
                    Label { Layout.fillWidth: true; text: page.screen ? page.screen.name : ""; font.weight: Font.Bold }
                    Choice {
                        visible: Quickshell.screens.length > 1
                        value: page.screen ? page.screen.name : ""
                        options: Quickshell.screens.map(s => ({ value: s.name, label: s.name }))
                        onPicked: v => page.screenName = v
                    }
                }

                Rectangle {
                    id: map
                    readonly property real sw: page.screen ? page.screen.width : 1920
                    readonly property real sh: page.screen ? page.screen.height : 1080
                    readonly property real k: width / sw
                    Layout.fillWidth: true
                    Layout.maximumWidth: 620
                    Layout.alignment: Qt.AlignHCenter
                    implicitHeight: width * sh / sw
                    radius: Theme.cornerL
                    color: Theme.surfaceContainerHighest
                    border.width: 6
                    border.color: Theme.surfaceContainerHighest
                    clip: true

                    Image {
                        anchors.fill: parent
                        visible: Config.wallpaper.length > 0
                        source: page.screen && Config.wallpaper.length > 0 ? "file://" + Config.wallpaperFor(page.screen) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 640
                        opacity: 0.6
                    }
                    // The bar and the dock, where they are in this style.
                    Rectangle {
                        width: parent.width
                        height: Math.max(3, Style.barHeight * map.k)
                        y: Style.barEdge === "top" ? 0 : parent.height - height
                        color: Theme.alpha(Style.barColor, 0.95)
                    }
                    Rectangle {
                        visible: Style.dock
                        width: parent.width * 0.3
                        height: Math.max(3, Style.dockHeight * map.k)
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - height - 2
                        radius: height / 3
                        color: Theme.alpha(Theme.surfaceContainer, 0.9)
                    }

                    Repeater {
                        model: KeyedModel { keys: page.here.map(w => w.id) }
                        Rectangle {
                            id: mini
                            required property string key
                            readonly property var entry: page.here.find(w => w.id === key) ?? null
                            readonly property var info: entry ? Widgets.info(entry.kind) : null
                            readonly property real size: entry ? Number(Widgets.desktopOptions(entry).size) || 1 : 1
                            readonly property bool chosen: page.unfolded.includes(key)
                            readonly property real wantX: !entry ? 0 : (entry.x < 0 ? map.width - width + entry.x * map.k : entry.x * map.k)
                            readonly property real wantY: !entry ? 0 : (entry.y < 0 ? map.height - height + entry.y * map.k : entry.y * map.k)
                            readonly property real homeX: Math.max(0, Math.min(map.width - width, wantX))
                            readonly property real homeY: Math.max(0, Math.min(map.height - height, wantY))
                            visible: !!entry
                            x: homeX
                            y: homeY
                            z: chosen ? 2 : 1
                            width: (info ? info.w : 300) * map.k * size
                            height: (info ? info.h : 100) * map.k * size
                            radius: Math.max(4, Theme.cornerXL * map.k)
                            color: chosen || grab.drag.active ? Theme.primary : (grab.containsMouse ? Theme.primaryContainer : Theme.alpha(Theme.surfaceContainer, 0.92))
                            border.width: 1
                            border.color: Theme.alpha(Theme.primary, 0.7)
                            Behavior on x { enabled: !grab.drag.active; Spring {} }
                            Behavior on y { enabled: !grab.drag.active; Spring {} }
                            Behavior on color { Tint {} }
                            MIcon {
                                anchors.centerIn: parent
                                icon: mini.info ? mini.info.icon : ""
                                size: Math.max(12, Math.min(22, parent.height * 0.5))
                                color: mini.chosen || grab.drag.active ? Theme.inkOnPrimary : Theme.primary
                            }
                            MouseArea {
                                id: grab
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                drag.target: mini
                                drag.threshold: 3
                                drag.minimumX: 0
                                drag.maximumX: map.width - mini.width
                                drag.minimumY: 0
                                drag.maximumY: map.height - mini.height
                                onReleased: {
                                    if (!drag.active && Math.abs(mini.x - mini.homeX) + Math.abs(mini.y - mini.homeY) < 1) {
                                        page.fold(mini.key)
                                        return
                                    }
                                    Widgets.moveDesktop(mini.key, mini.x / map.k, mini.y / map.k)
                                    mini.x = Qt.binding(() => mini.homeX)
                                    mini.y = Qt.binding(() => mini.homeY)
                                }
                            }
                        }
                    }

                    Label {
                        visible: page.here.length === 0
                        anchors.centerIn: parent
                        text: Lang.t("No widgets on this screen yet")
                        color: Theme.inkMuted
                    }
                }

                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.textLabel
                    color: Theme.inkMuted
                    text: Lang.t("Drag a card to move it, click it for its options. On the desktop, right click a card to remove it.")
                }
            }
        }

        // The widgets on the desktop, with their options.
        Heading { visible: Widgets.desktop.length > 0; text: Lang.t("Your widgets"); note: Lang.t("%1 in all", Widgets.desktop.length) }
        SegGroup {
            visible: Widgets.desktop.length > 0
            Repeater {
                model: Widgets.desktop
                SegItem {
                    id: row
                    required property var modelData
                    readonly property var info: Widgets.info(modelData.kind)
                    readonly property bool open: page.unfolded.includes(modelData.id)
                    icon: info.icon
                    hue: Widgets.kinds.indexOf(info) + 1
                    lobes: info.lobes
                    title: info.label
                    description: page.where(modelData)
                    clickable: true
                    onClicked: page.fold(modelData.id)
                    extra: OptionList {
                        visible: row.open
                        list: Widgets.optionsOf(row.modelData.kind, "desktop")
                        values: Widgets.desktopOptions(row.modelData)
                        onChanged: (key, value) => Widgets.setOption(row.modelData.id, key, value)
                    }
                    Row {
                        spacing: 8
                        Dropdown {
                            visible: Quickshell.screens.length > 1
                            anchors.verticalCenter: parent.verticalCenter
                            width: 170
                            value: page.screenOf(row.modelData)
                            options: Quickshell.screens.map(s => ({ value: s.name, label: s.name }))
                            onPicked: v => Widgets.setScreen(row.modelData.id, v === page.mainName ? "" : v)
                        }
                        IconBtn {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: row.open ? "expand_less" : "tune"
                            size: 40
                            tonal: true
                            selected: row.open
                            label: Lang.t("Options")
                            onClicked: page.fold(row.modelData.id)
                        }
                        IconBtn {
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "delete"
                            size: 40
                            tonal: true
                            label: Lang.t("Remove widget")
                            onClicked: Widgets.removeDesktop(row.modelData.id)
                        }
                    }
                }
            }
        }

        // Everything there is, to add to the screen on show.
        Heading { text: Lang.t("Add a widget"); note: page.screen && Quickshell.screens.length > 1 ? Lang.t("to %1", page.screen.name) : "" }
        Gallery {
            Repeater {
                model: Widgets.kinds
                KindTile {
                    required property var modelData
                    kind: modelData
                    action: Lang.t("Add")
                    count: Widgets.desktop.filter(w => w.kind === modelData.kind).length
                    onClicked: Widgets.addDesktop(modelData.kind, page.screen && page.screen.name !== page.mainName ? page.screen.name : "")
                }
            }
        }
    }

    // =========================================================================================
    // Bar
    // =========================================================================================
    ColumnLayout {
        id: barView
        visible: page.view === "bar"
        Layout.fillWidth: true
        spacing: 16

        // The bar as it looks now, with the real widgets in their places.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: previewColumn.implicitHeight + 40
            radius: Theme.cornerXXL
            color: Theme.surfaceContainerHigh

            ColumnLayout {
                id: previewColumn
                x: 20
                y: 20
                width: parent.width - 40
                spacing: 10

                // Drawn wider than there is room for, then shrunk to fit, so
                // the places keep about the room they have in the real bar
                // (not all of it: the text would get too small to read).
                Item {
                    id: stripBox
                    readonly property real full: Math.max(width, Math.min(Shell.mainScreen ? Shell.mainScreen.width : 1920, width / 0.7))
                    readonly property real k: Math.min(1, width / full)
                    Layout.fillWidth: true
                    implicitHeight: (Style.barHeight + 8) * k
                    clip: true

                    Rectangle {
                        id: strip
                        // Shrunk to fit: text and shapes in their scalable form.
                        readonly property bool sharpen: stripBox.k < 1
                        width: stripBox.full
                        height: Style.barHeight + 8
                        scale: stripBox.k
                        transformOrigin: Item.TopLeft
                        radius: Theme.cornerL / stripBox.k
                        color: Style.barColor
                        border.width: 1 / stripBox.k
                        border.color: Theme.alpha(Theme.outlineVariant, 0.5)
                        readonly property int chip: Style.macos ? 26 : 30

                        BarWidgets {
                            screen: Shell.mainScreen
                            zone: "left"
                            contained: Style.voidline
                            chipHeight: strip.chip
                            anchors.left: parent.left
                            anchors.leftMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        BarWidgets {
                            screen: Shell.mainScreen
                            zone: "center"
                            contained: Style.voidline
                            chipHeight: strip.chip
                            anchors.centerIn: parent
                        }
                        BarWidgets {
                            screen: Shell.mainScreen
                            zone: "right"
                            contained: Style.voidline
                            chipHeight: strip.chip
                            anchors.right: parent.right
                            anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Label {
                            visible: Widgets.bar.length === 0
                            anchors.centerIn: parent
                            text: Lang.t("No widgets in the bar yet")
                            font.pixelSize: Theme.textBody / stripBox.k
                            color: Theme.inkMuted
                        }
                    }
                    // A picture only: clicks stay here.
                    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 12
                    Layout.rightMargin: 12
                    Label { Layout.fillWidth: true; text: Lang.t("Left"); font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                    Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignHCenter; text: Lang.t("Middle"); font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                    Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; text: Lang.t("Right"); font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                }
                Label {
                    Layout.fillWidth: true
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.textLabel
                    color: Theme.inkMuted
                    text: Lang.t("In the bar the widgets sit with the clock (left), the workspaces (middle) or the tray (right), in every style.")
                }
            }
        }

        // How all of them look.
        Heading { text: Lang.t("Look") }
        SegGroup {
            SegItem {
                icon: "palette"
                hue: 2
                lobes: 4
                title: Lang.t("Background")
                description: Widgets.barLook === "auto" ? Lang.t("A pill in Voidline, flat in Windows and macOS.") : ""
                Choice {
                    segmentWidth: 104
                    value: Widgets.barLook
                    options: Widgets.barLooks
                    onPicked: v => Widgets.setBarLook(v)
                }
            }
            SegItem {
                icon: "space_bar"
                hue: 3
                lobes: 5
                title: Lang.t("Spacing")
                Choice {
                    segmentWidth: 96
                    value: Widgets.barGap
                    options: Widgets.barGaps
                    onPicked: v => Widgets.setBarGap(v)
                }
            }
        }

        // The widgets, by their place in the bar.
        Repeater {
            model: [
                { zone: "left", label: Lang.t("Left"), icon: "align_horizontal_left" },
                { zone: "center", label: Lang.t("Middle"), icon: "align_horizontal_center" },
                { zone: "right", label: Lang.t("Right"), icon: "align_horizontal_right" }
            ]
            ColumnLayout {
                id: zoneBox
                required property var modelData
                readonly property var kinds: Widgets.inZone(modelData.zone)
                visible: kinds.length > 0
                Layout.fillWidth: true
                spacing: 10

                Heading { text: zoneBox.modelData.label; note: zoneBox.kinds.length === 1 ? Lang.t("1 widget") : Lang.t("%1 widgets", zoneBox.kinds.length) }
                SegGroup {
                    Repeater {
                        model: zoneBox.kinds
                        SegItem {
                            id: chip
                            required property string modelData
                            required property int index
                            readonly property var info: Widgets.info(modelData)
                            readonly property bool open: page.unfolded.includes("bar:" + modelData)
                            icon: info.icon
                            hue: Widgets.kinds.indexOf(info) + 1
                            lobes: info.lobes
                            title: info.label
                            description: modelData === "power" ? Lang.t("Click for the modes, scroll to switch.") : Lang.t("Click to see all of it.")
                            clickable: true
                            onClicked: page.fold("bar:" + modelData)
                            extra: OptionList {
                                visible: chip.open
                                list: Widgets.optionsOf(chip.modelData, "bar")
                                values: Widgets.barOptions(chip.modelData)
                                onChanged: (key, value) => Widgets.setBarOption(chip.modelData, key, value)
                            }
                            Row {
                                spacing: 6
                                IconBtn {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "arrow_back"
                                    size: 40
                                    tonal: true
                                    enabled: chip.index > 0
                                    opacity: enabled ? 1 : 0.4
                                    label: Lang.t("Move left")
                                    onClicked: Widgets.shiftBar(chip.modelData, -1)
                                }
                                IconBtn {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "arrow_forward"
                                    size: 40
                                    tonal: true
                                    enabled: chip.index < zoneBox.kinds.length - 1
                                    opacity: enabled ? 1 : 0.4
                                    label: Lang.t("Move right")
                                    onClicked: Widgets.shiftBar(chip.modelData, 1)
                                }
                                IconBtn {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: chip.open ? "expand_less" : "tune"
                                    size: 40
                                    tonal: true
                                    selected: chip.open
                                    label: Lang.t("Options")
                                    onClicked: page.fold("bar:" + chip.modelData)
                                }
                                IconBtn {
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "delete"
                                    size: 40
                                    tonal: true
                                    label: Lang.t("Remove widget")
                                    onClicked: Widgets.removeBar(chip.modelData)
                                }
                            }
                        }
                    }
                }
            }
        }

        // The kinds that fit in the bar and are not there yet.
        readonly property var addable: Widgets.kinds.filter(k => k.bar && !Widgets.bar.includes(k.kind))
        Heading { visible: barView.addable.length > 0; text: Lang.t("Add to the bar"); note: Lang.t("Clock, battery, network and sound are in the bar already.") }
        Gallery {
            visible: barView.addable.length > 0
            Repeater {
                model: barView.addable
                KindTile {
                    required property var modelData
                    kind: modelData
                    action: Lang.t("Add")
                    onClicked: Widgets.addBar(modelData.kind)
                }
            }
        }
    }

    Label {
        Layout.fillWidth: true
        Layout.leftMargin: 8
        wrapMode: Text.Wrap
        font.pixelSize: Theme.textLabel
        color: Theme.inkMuted
        text: Lang.t("Kept in %1, which can also be edited by hand.", "~/.config/voidline/.widgets.json")
    }
}
