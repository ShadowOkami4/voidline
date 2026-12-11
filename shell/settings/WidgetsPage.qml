import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Widgets: cards on the desktop and small ones in the bar. Everything here
// is kept in the hidden file ~/.config/voidline/.widgets.json.
ColumnLayout {
    id: page
    spacing: 24

    // The screen the map shows.
    property string screenName: (Shell.mainScreen ? Shell.mainScreen.name : "")
    readonly property var screen: Quickshell.screens.find(s => s.name === screenName) ?? Shell.mainScreen
    readonly property string mainName: Shell.mainScreen ? Shell.mainScreen.name : ""
    function screenOf(w) { return w.screen && w.screen.length > 0 ? w.screen : mainName }
    readonly property var here: Widgets.desktop.filter(w => screenOf(w) === (screen ? screen.name : ""))

    // The options of one widget: a switch or a menu each, under its row.
    component OptionList: ColumnLayout {
        id: optionList
        property var list: []
        property var values: ({})
        signal changed(string key, var value)
        Layout.fillWidth: true
        spacing: 4
        Repeater {
            model: optionList.list
            RowLayout {
                id: option
                required property var modelData
                Layout.fillWidth: true
                Layout.minimumHeight: 44
                spacing: 12
                Label { Layout.fillWidth: true; Layout.leftMargin: 58; text: option.modelData.label }
                Toggle {
                    visible: option.modelData.type === "bool"
                    checked: optionList.values[option.modelData.key] === true
                    label: option.modelData.label
                    onToggled: v => optionList.changed(option.modelData.key, v)
                }
                Dropdown {
                    visible: option.modelData.type === "choice"
                    width: 190
                    Layout.preferredWidth: 190
                    value: optionList.values[option.modelData.key]
                    options: option.modelData.choices || []
                    onPicked: v => optionList.changed(option.modelData.key, v)
                }
            }
        }
    }
    // Rows whose options are folded open, by widget id ("bar:kind" for the bar).
    property var unfolded: []
    function fold(key) { unfolded = unfolded.includes(key) ? unfolded.filter(k => k !== key) : unfolded.concat([key]) }

    HeroCard {
        icon: "widgets"
        lobes: 8
        active: Widgets.desktop.length + Widgets.bar.length > 0
        title: Lang.t("Widgets")
        subtitle: Widgets.desktop.length + Widgets.bar.length === 0 ? Lang.t("Nothing added yet. Pick some below.")
            : Lang.t("%1 on the desktop, %2 in the bar", Widgets.desktop.length, Widgets.bar.length)
    }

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

    // ---- desktop ----------------------------------------------------------------------------
    SegGroup {
        title: Lang.t("On the desktop")

        // A small picture of the screen: drag the cards to move them.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: mapColumn.implicitHeight + 36
            radius: Theme.cornerXL
            color: Theme.surfaceContainerHigh
            bottomLeftRadius: Widgets.desktop.length > 0 ? Theme.cornerXS : Theme.cornerXL
            bottomRightRadius: bottomLeftRadius

            ColumnLayout {
                id: mapColumn
                x: 18
                y: 18
                width: parent.width - 36
                spacing: 14

                Choice {
                    visible: Quickshell.screens.length > 1
                    Layout.fillWidth: true
                    value: page.screen ? page.screen.name : ""
                    options: Quickshell.screens.map(s => ({ value: s.name, label: s.name }))
                    onPicked: v => page.screenName = v
                }

                Rectangle {
                    id: map
                    readonly property real sw: page.screen ? page.screen.width : 1920
                    readonly property real sh: page.screen ? page.screen.height : 1080
                    readonly property real k: width / sw
                    // Not wider than needed to place things; it stays a picture.
                    Layout.fillWidth: true
                    Layout.maximumWidth: 560
                    Layout.alignment: Qt.AlignHCenter
                    implicitHeight: width * sh / sw
                    radius: Theme.cornerL
                    color: Theme.surfaceContainerHighest
                    clip: true

                    Image {
                        anchors.fill: parent
                        visible: Config.wallpaper.length > 0
                        source: page.screen && Config.wallpaper.length > 0 ? "file://" + Config.wallpaperFor(page.screen) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 480
                        opacity: 0.55
                    }
                    // The bar, where it is in this style.
                    Rectangle {
                        width: parent.width
                        height: Math.max(3, Style.barHeight * map.k)
                        y: Style.barEdge === "top" ? 0 : parent.height - height
                        color: Theme.alpha(Style.barColor, 0.9)
                    }

                    Repeater {
                        model: KeyedModel { keys: page.here.map(w => w.id) }
                        Rectangle {
                            id: mini
                            required property string key
                            readonly property var entry: page.here.find(w => w.id === key) ?? null
                            readonly property var info: entry ? Widgets.info(entry.kind) : null
                            readonly property real wantX: !entry ? 0 : (entry.x < 0 ? map.width - width + entry.x * map.k : entry.x * map.k)
                            readonly property real wantY: !entry ? 0 : (entry.y < 0 ? map.height - height + entry.y * map.k : entry.y * map.k)
                            readonly property real homeX: Math.max(0, Math.min(map.width - width, wantX))
                            readonly property real homeY: Math.max(0, Math.min(map.height - height, wantY))
                            visible: !!entry
                            x: homeX
                            y: homeY
                            width: (info ? info.w : 300) * map.k
                            height: (info ? info.h : 100) * map.k
                            radius: Math.max(4, Theme.cornerXL * map.k)
                            color: grab.drag.active || grab.containsMouse ? Theme.primaryContainer : Theme.alpha(Theme.surfaceContainer, 0.92)
                            border.width: 1
                            border.color: Theme.alpha(Theme.primary, 0.7)
                            Behavior on x { enabled: !grab.drag.active; Spring {} }
                            Behavior on y { enabled: !grab.drag.active; Spring {} }
                            MIcon {
                                anchors.centerIn: parent
                                icon: mini.info ? mini.info.icon : ""
                                size: Math.max(12, Math.min(22, parent.height * 0.5))
                                color: Theme.primary
                            }
                            MouseArea {
                                id: grab
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                drag.target: mini
                                drag.minimumX: 0
                                drag.maximumX: map.width - mini.width
                                drag.minimumY: 0
                                drag.maximumY: map.height - mini.height
                                onReleased: {
                                    if (!drag.active && Math.abs(mini.x - mini.homeX) + Math.abs(mini.y - mini.homeY) < 1) return
                                    Widgets.moveDesktop(mini.key, mini.x / map.k, mini.y / map.k)
                                    mini.x = Qt.binding(() => mini.homeX)
                                    mini.y = Qt.binding(() => mini.homeY)
                                }
                            }
                        }
                    }
                }

                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.textLabel
                    color: Theme.inkMuted
                    text: Lang.t("Drag a card here or on the desktop itself to move it. Right click it on the desktop to remove it.")
                }

                // Add one of each kind to the screen on show.
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: Widgets.kinds
                        Pressable {
                            id: add
                            required property var modelData
                            width: addRow.implicitWidth + 32
                            height: 42
                            color: Theme.secondaryContainer
                            tint: Theme.inkOnSecondaryContainer
                            label: Lang.t("Add %1", modelData.label)
                            onClicked: Widgets.addDesktop(modelData.kind, page.screen && page.screen.name !== page.mainName ? page.screen.name : "")
                            Row {
                                id: addRow
                                anchors.centerIn: parent
                                spacing: 6
                                MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "add"; size: 18; color: Theme.inkOnSecondaryContainer }
                                Label { anchors.verticalCenter: parent.verticalCenter; text: add.modelData.label; font.weight: Font.DemiBold; color: Theme.inkOnSecondaryContainer }
                            }
                        }
                    }
                }
            }
        }

        Repeater {
            model: Widgets.desktop
            SegItem {
                id: row
                required property var modelData
                readonly property var info: Widgets.info(modelData.kind)
                icon: info.icon
                hue: Widgets.kinds.indexOf(info) + 1
                lobes: info.lobes
                title: info.label
                description: (Quickshell.screens.length > 1 ? page.screenOf(modelData) + " · " : "")
                    + (modelData.x < 0 || modelData.y < 0 ? Lang.t("%1 × %2 from the edges", Math.round(modelData.x), Math.round(modelData.y))
                        : Lang.t("%1 × %2 from the top left", Math.round(modelData.x), Math.round(modelData.y)))
                readonly property bool open: page.unfolded.includes(modelData.id)
                extra: OptionList {
                    visible: row.open
                    list: Widgets.optionsOf(row.modelData.kind, "desktop")
                    values: Widgets.desktopOptions(row.modelData)
                    onChanged: (key, value) => Widgets.setOption(row.modelData.id, key, value)
                }
                Row {
                    spacing: 8
                    IconBtn {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "tune"
                        size: 40
                        tonal: true
                        selected: row.open
                        label: Lang.t("Options")
                        onClicked: page.fold(row.modelData.id)
                    }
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

    // ---- bar --------------------------------------------------------------------------------
    SegGroup {
        title: Lang.t("In the bar")

        Repeater {
            model: Widgets.bar
            SegItem {
                id: chip
                required property string modelData
                required property int index
                readonly property var info: Widgets.info(modelData)
                icon: info.icon
                hue: Widgets.kinds.indexOf(info) + 1
                lobes: info.lobes
                title: info.label
                description: modelData === "power" ? Lang.t("Click for the modes, scroll to switch.") : Lang.t("Click to see all of it.")
                readonly property var optionList: Widgets.optionsOf(modelData, "bar")
                readonly property bool open: page.unfolded.includes("bar:" + modelData)
                extra: OptionList {
                    visible: chip.open
                    list: chip.optionList
                    values: Widgets.barOptions(chip.modelData)
                    onChanged: (key, value) => Widgets.setBarOption(chip.modelData, key, value)
                }
                Row {
                    spacing: 6
                    IconBtn {
                        visible: chip.optionList.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "tune"
                        size: 40
                        tonal: true
                        selected: chip.open
                        label: Lang.t("Options")
                        onClicked: page.fold("bar:" + chip.modelData)
                    }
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
                        enabled: chip.index < Widgets.bar.length - 1
                        opacity: enabled ? 1 : 0.4
                        label: Lang.t("Move right")
                        onClicked: Widgets.shiftBar(chip.modelData, 1)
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

        // The kinds not in the bar yet.
        Repeater {
            model: Widgets.kinds.filter(k => k.bar && !Widgets.bar.includes(k.kind))
            SegItem {
                id: offer
                required property var modelData
                icon: modelData.icon
                hue: Widgets.kinds.indexOf(modelData) + 1
                lobes: modelData.lobes
                title: modelData.label
                description: modelData.hint
                dimmed: true
                clickable: true
                onClicked: Widgets.addBar(modelData.kind)
                MIcon { icon: "add"; size: 22; color: Theme.inkMuted }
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
