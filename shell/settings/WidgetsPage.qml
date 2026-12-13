import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.applets
import qs.core
import qs.services
import qs.widgets

// Widgets: what you have placed, an editor for the one picked, and a live
// gallery of everything there is. Everything here is kept in the hidden
// file ~/.config/voidline/.widgets.json.
ColumnLayout {
    id: page
    spacing: 22

    readonly property string mainName: Shell.mainScreen ? Shell.mainScreen.name : ""
    // Colours offered for widgets, besides the theme's and one of its own.
    readonly property var swatches: ["#ff4d8d", "#ff7a45", "#f5c542", "#4cd97b", "#2ec5d3", "#4d8dff", "#8e6bff", "#9aa0a6"]
    // The screen the desktop preview shows.
    property string screenName: mainName
    readonly property var screen: Quickshell.screens.find(s => s.name === screenName) ?? Shell.mainScreen
    readonly property var here: Widgets.desktop.filter(w => screenOf(w) === (screen ? screen.name : ""))
    function screenOf(w) { return w.screen && w.screen.length > 0 ? w.screen : mainName }

    // What the editor shows: null, or
    //   { mode: "kind", kind }          from the gallery, not placed yet
    //   { mode: "desktop", kind, id }   a card on the desktop
    //   { mode: "bar", kind }           a widget in the bar
    property var sel: null
    // Options picked for a kind before it is added.
    property var draft: ({})
    readonly property var selEntry: sel && sel.mode === "desktop" ? Widgets.desktop.find(w => w.id === sel.id) ?? null : null
    readonly property var selInfo: sel ? Widgets.info(sel.kind) : null
    // A placed widget that was removed: nothing to edit any more.
    readonly property bool selGone: !!sel && ((sel.mode === "desktop" && !selEntry) || (sel.mode === "bar" && !Widgets.bar.includes(sel.kind)))
    onSelGoneChanged: if (selGone) sel = null
    readonly property string where: sel && sel.mode === "bar" ? "bar" : "desktop"
    readonly property var values: !sel ? ({}) : sel.mode === "desktop" ? (selEntry ? Widgets.desktopOptions(selEntry) : ({}))
        : sel.mode === "bar" ? Widgets.barOptions(sel.kind) : Widgets.optionsFor(sel.kind, draft, "desktop")
    readonly property var variantOption: selInfo ? (selInfo.options.find(o => o.variant) ?? null) : null
    readonly property bool glassSupported: sel?.kind === "clock" ? ["classic", "analog"].includes(values.style)
        : sel?.kind === "media" && ["card", "wide", "vinyl"].includes(values.style)
    readonly property bool glassVariant: glassSupported && values.liquidGlass === true
    readonly property var otherOptions: !sel ? [] : Widgets.optionsOf(sel.kind, where).filter(o => !o.variant && !Widgets.cardOptions.includes(o)
        && (o.key !== "liquidGlass" || glassSupported) && (o.key !== "glassTint" || glassVariant))
    // How the card looks (desktop only): background, colours, corners, size.
    readonly property var lookOptions: !sel || where !== "desktop" ? [] : Widgets.cardOptions

    function pick(s) {
        if (s.mode === "kind") draft = ({})
        sel = s
        Qt.callLater(reveal)
    }
    function setValue(key, value) {
        if (!sel) return
        if (sel.mode === "desktop") Widgets.setOption(sel.id, key, value)
        else if (sel.mode === "bar") Widgets.setBarOption(sel.kind, key, value)
        else draft = Object.assign({}, draft, { [key]: value })
    }
    // Scrolls the settings so the editor is in view.
    function reveal() {
        let f = editor.parent
        while (f && f.contentY === undefined) f = f.parent
        if (!f || !f.contentItem) return
        const y = editor.mapToItem(f.contentItem, 0, 0).y
        f.contentY = Math.max(0, Math.min(y - 12, f.contentHeight - f.height))
    }

    // ---- parts ------------------------------------------------------------------------------
    // A widget drawn live, shrunk to fit its box (never enlarged). A picture
    // only: it takes no clicks.
    component Live: Item {
        id: lv
        property string kind: ""
        property var options: ({})
        property bool card: true
        // Blurred behind frosted glass: the wallpaper picture of the
        // preview it sits in.
        property Item backdrop: parent && parent.paper ? parent.paper : null
        readonly property real natW: Math.max(1, view.width + (card ? 36 : 0))
        readonly property real natH: Math.max(1, view.height + (card ? 32 : 0))
        readonly property real k: Math.min(1, width / natW, height / natH)
        Item {
            id: face
            // Shrunk: text and shapes in their scalable form (Theme.scaledUp).
            readonly property bool sharpen: true
            x: (lv.width - width) / 2
            y: (lv.height - height) / 2
            width: lv.natW
            height: lv.natH
            scale: lv.k
            WidgetCard {
                visible: lv.card
                anchors.fill: parent
                opts: lv.options
                kind: lv.kind
                backdrop: lv.backdrop
                area: Qt.rect(lv.x + (lv.width - lv.natW * lv.k) / 2, lv.y + (lv.height - lv.natH * lv.k) / 2, lv.natW * lv.k, lv.natH * lv.k)
                live: lv.visible
            }
            WidgetView {
                id: view
                x: lv.card ? 18 : 0
                y: lv.card ? 16 : 0
                width: item ? item.implicitWidth : 0
                height: item ? item.implicitHeight : 0
                kind: lv.kind
                options: lv.options
                backdrop: lv.backdrop
                sampleArea: Qt.rect(lv.x + (lv.width - width * lv.k) / 2, lv.y + (lv.height - height * lv.k) / 2, width * lv.k, height * lv.k)
                live: lv.visible
            }
        }
        MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: lv.clicked() }
        signal clicked()
    }

    // Your wallpaper, faint, behind a preview.
    component Backdrop: Rectangle {
        // For frosted previews inside.
        readonly property Item paper: pic
        radius: Theme.cornerL
        color: Theme.surfaceContainerHighest
        clip: true
        Image {
            id: pic
            anchors.fill: parent
            visible: Config.wallpaper.length > 0
            source: Config.wallpaper.length > 0 ? "file://" + Config.wallpaperPath : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 480
            asynchronous: true
            opacity: 0.5
        }
    }

    // Share row geometry, keyboard actions and corner treatment with other pages.
    component OptionList: SegGroup {
        id: optionList
        property var list: []
        property var values: ({})
        signal changed(string key, var value)
        visible: list.length > 0
        Repeater {
            model: optionList.list
            SegItem {
                id: option
                required property var modelData
                required property int index
                readonly property var value: optionList.values[modelData.key]
                readonly property var choices: modelData.choices || []
                readonly property bool compact: width < 600 || choices.length > 3
                    || choices.some(c => String(c.label).length > 10)
                property bool picking: false
                title: modelData.label
                icon: ({ alignment: "format_align_left", date: "calendar_today", seconds: "timer",
                    zones: "public", forecast: "partly_cloudy_day", look: "layers", tone: "palette",
                    accent: "colorize", corners: "rounded_corner", size: "aspect_ratio",
                    locked: "lock", outline: "border_outer", zone: "toolbar", mic: "mic", memory: "memory",
                    cpu: "developer_board", heat: "thermostat", uptime: "schedule", artist: "artist",
                    progress: "linear_scale", days: "date_range", text: "title", scroll: "swap_horiz",
                    hide: "visibility_off", wheel: "mouse", click: "touch_app", artBack: "image",
                    colour: "palette", length: "straighten", liquidGlass: "water_drop", glassTint: "opacity" })[modelData.key] || "tune"
                hue: index % 4
                lobes: [5, 8, 0, 4][index % 4]
                clickable: modelData.type === "bool"
                onClicked: optionList.changed(modelData.key, !value)
                Row {
                    Row {
                        visible: option.modelData.type === "scale"
                        spacing: 10
                        ExpSlider {
                            width: Math.max(100, Math.min(280, option.width - 210))
                            height: 36
                            label: option.title + " " + percent.text
                            value: parent.visible ? (Number(option.value ?? 1) - 0.5) / 2 : 0
                            onMoved: v => {
                                const scale = (10 + Math.round(v * 40)) / 20
                                if (scale !== option.value) optionList.changed(option.modelData.key, scale)
                            }
                        }
                        Text {
                            id: percent
                            width: 52
                            anchors.verticalCenter: parent.verticalCenter
                            horizontalAlignment: Text.AlignRight
                            color: Theme.ink
                            text: parent.visible ? Math.round(Number(option.value ?? 1) * 100) + "%" : ""
                        }
                    }
                    Toggle {
                        visible: option.clickable
                        checked: option.value === true
                        label: option.title
                        onToggled: v => optionList.changed(option.modelData.key, v)
                    }
                    Choice {
                        visible: option.modelData.type === "choice" && !option.compact
                        segmentWidth: 102
                        value: option.value
                        options: option.choices
                        onPicked: v => optionList.changed(option.modelData.key, v)
                    }
                    Dropdown {
                        visible: option.modelData.type === "choice" && option.compact
                        width: Math.min(210, option.width * 0.42)
                        value: option.value
                        options: option.choices
                        onPicked: v => optionList.changed(option.modelData.key, v)
                    }
                }
                extra: ColumnLayout {
                    Layout.fillWidth: true
                    visible: option.modelData.type === "colour"
                    spacing: 16
                    // Colours: the theme's, a few to pick, or one of its own.
                    Flow {
                        Layout.fillWidth: true
                        visible: option.modelData.type === "colour"
                        spacing: width < 390 ? 6 : 10
                        Repeater {
                            model: ["theme"].concat(page.swatches)
                            Pressable {
                                id: swatch
                                required property string modelData
                                readonly property bool on: option.value === modelData && !option.picking
                                width: 30
                                height: 30
                                restRadius: on ? Theme.cornerS : 15
                                color: modelData === "theme" ? Theme.primary : modelData
                                label: modelData === "theme" ? Lang.t("Theme") : modelData
                                role: Accessible.RadioButton
                                checkable: true
                                selected: on
                                onClicked: { option.picking = false; optionList.changed(option.modelData.key, modelData) }
                                Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: swatch.on ? 2 : 0; border.color: Theme.ink }
                                MIcon { visible: swatch.modelData === "theme"; anchors.centerIn: parent; icon: "auto_awesome"; size: 16; filled: true; color: Theme.inkOnPrimary }
                            }
                        }
                        // A colour of its own.
                        Pressable {
                            id: ownSwatch
                            readonly property bool own: typeof option.value === "string" && option.value.startsWith("#") && !page.swatches.includes(option.value)
                            width: 30
                            height: 30
                            restRadius: own || option.picking ? Theme.cornerS : 15
                            color: own ? option.value : Theme.surfaceContainerHighest
                            label: Lang.t("Own colour")
                            onClicked: option.picking = !option.picking
                            Rectangle { anchors.fill: parent; anchors.margins: -3; radius: parent.radius + 3; color: "transparent"; border.width: ownSwatch.own || option.picking ? 2 : 0; border.color: Theme.ink }
                            MIcon { anchors.centerIn: parent; icon: option.picking ? "expand_less" : "colorize"; size: 16; color: ownSwatch.own ? Theme.ink : Theme.inkMuted }
                        }
                    }
                    ColourEdit {
                        visible: option.picking
                        Layout.fillWidth: true
                        value: typeof option.value === "string" && option.value.startsWith("#") ? option.value : "#8e6bff"
                        onEdited: v => optionList.changed(option.modelData.key, v)
                    }
                }
            }
        }
    }

    // A small heading with an optional note on the right.
    component Heading: RowLayout {
        property string text: ""
        property string note: ""
        Layout.fillWidth: true
        Layout.leftMargin: 8
        Layout.rightMargin: 8
        Label { Layout.fillWidth: true; text: parent.text; font.pixelSize: Theme.textTitle; font.weight: Font.Black }
        Label { visible: parent.note.length > 0; text: parent.note; font.pixelSize: Theme.textLabel; color: Theme.inkMuted }
    }

    // A button with a symbol and words.
    component Action: Pressable {
        id: act
        property string icon: ""
        property string text: ""
        property bool strong: false
        implicitWidth: actRow.implicitWidth + 32
        implicitHeight: 44
        color: strong ? Theme.primary : Theme.secondaryContainer
        tint: strong ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer
        label: text
        Row {
            id: actRow
            anchors.centerIn: parent
            spacing: 8
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: act.icon; size: 20; color: act.strong ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer }
            Label { anchors.verticalCenter: parent.verticalCenter; text: act.text; font.weight: Font.Bold; color: act.strong ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer }
        }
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

    // ---- yours: the desktop drawn live, and the bar -----------------------------------------
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: yoursColumn.implicitHeight + 40
        radius: Theme.cornerXXL
        color: Theme.surfaceContainerHigh

        ColumnLayout {
            id: yoursColumn
            x: 20
            y: 20
            width: parent.width - 40
            spacing: 16

            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label { text: Lang.t("Your widgets"); font.pixelSize: Theme.textHeadline; font.weight: Font.Black }
                    Label {
                        text: Widgets.desktop.length + Widgets.bar.length === 0 ? Lang.t("Nothing added yet. Pick one below.")
                            : Lang.t("%1 on the desktop, %2 in the bar", Widgets.desktop.length, Widgets.bar.length)
                        font.pixelSize: Theme.textLabel
                        color: Theme.inkMuted
                    }
                }
                Choice {
                    visible: Quickshell.screens.length > 1
                    value: page.screen ? page.screen.name : ""
                    options: Quickshell.screens.map(s => ({ value: s.name, label: s.name }))
                    onPicked: v => page.screenName = v
                }
            }

            // The screen, with the real widgets where they are. Drag one to
            // move it, click it to edit it.
            ClippingRectangle {
                id: map
                readonly property real sw: page.screen ? page.screen.width : 1920
                readonly property real sh: page.screen ? page.screen.height : 1080
                readonly property real k: width / sw
                Layout.fillWidth: true
                implicitHeight: width * sh / sw
                radius: Theme.cornerL
                color: Theme.surfaceContainerHighest
                clip: true

                Item {
                    id: mapPaper
                    anchors.fill: parent
                    enabled: false
                    readonly property var viewport: {
                        let f = page.parent
                        while (f && f.contentY === undefined) f = f.parent
                        return f
                    }
                    readonly property bool inView: visible && (!viewport || viewport.contentY < mapToItem(viewport.contentItem, 0, height).y)
                    Image {
                        anchors.fill: parent
                        visible: scene.status !== Loader.Ready
                        source: page.screen && Config.wallpaper.length > 0 ? "file://" + Config.wallpaperFor(page.screen) : ""
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        sourceSize.width: 1024
                    }
                    WallpaperScene {
                        id: scene
                        outputName: page.screen ? page.screen.name : ""
                        limit: 12
                        paused: !mapPaper.inView || Config.reduceMotion || Config.gameMode || (Config.livePauseOnBattery && Battery.onBattery)
                    }
                }
                DesktopChrome {
                    id: chrome
                    anchors.fill: parent
                    factor: map.k
                    visible: !!page.screen && !Config.barHidden.includes(page.screen.name)
                }

                Repeater {
                    model: KeyedModel { keys: page.here.map(w => w.id) }
                    Item {
                        id: mini
                        required property string key
                        readonly property var entry: page.here.find(w => w.id === key) ?? null
                        readonly property var opts: entry ? Widgets.desktopOptions(entry) : ({})
                        readonly property real k: map.k * (Number(opts.size) || 1)
                        readonly property bool chosen: !!page.sel && page.sel.mode === "desktop" && page.sel.id === key
                        readonly property real wantX: !entry ? 0 : (entry.x < 0 ? map.width - width + entry.x * map.k : entry.x * map.k)
                        readonly property real wantY: !entry ? 0 : (entry.y < 0 ? map.height - height + entry.y * map.k : entry.y * map.k)
                        readonly property real homeX: Math.max(grab.drag.minimumX, Math.min(grab.drag.maximumX, wantX))
                        readonly property real homeY: Math.max(grab.drag.minimumY, Math.min(grab.drag.maximumY, wantY))
                        visible: !!entry
                        x: homeX
                        y: homeY
                        z: chosen || grab.drag.active ? 2 : 1
                        width: face.width * k
                        height: face.height * k
                        Behavior on x { enabled: !grab.drag.active; Spring {} }
                        Behavior on y { enabled: !grab.drag.active; Spring {} }

                        // The card as the desktop draws it, shrunk.
                        Item {
                            id: face
                            readonly property bool sharpen: true
                            width: cardView.width + 36
                            height: cardView.height + 32
                            scale: mini.k
                            transformOrigin: Item.TopLeft
                            WidgetCard {
                                anchors.fill: parent
                                opts: mini.opts
                                kind: mini.entry ? mini.entry.kind : ""
                                backdrop: mapPaper
                                area: Qt.rect(mini.x, mini.y, mini.width, mini.height)
                                live: mini.visible && mapPaper.inView
                            }
                            WidgetView {
                                id: cardView
                                x: 18
                                y: 16
                                width: item ? item.implicitWidth : 0
                                height: item ? item.implicitHeight : 0
                                kind: mini.entry ? mini.entry.kind : ""
                                options: mini.opts
                                backdrop: mapPaper
                                sampleArea: Qt.rect(mini.x + x * mini.k, mini.y + y * mini.k, width * mini.k, height * mini.k)
                                live: mini.visible && mapPaper.inView
                            }
                        }
                        // Centre guides appear only as the dragged card crosses an axis.
                        Rectangle {
                            visible: grab.drag.active && Math.abs(mini.x + mini.width / 2 - map.width / 2) < 5
                            x: map.width / 2 - mini.x; y: -mini.y
                            width: 1; height: map.height
                            color: Theme.primary
                        }
                        Rectangle {
                            visible: grab.drag.active && Math.abs(mini.y + mini.height / 2 - map.height / 2) < 5
                            x: -mini.x; y: map.height / 2 - mini.y
                            width: map.width; height: 1
                            color: Theme.primary
                        }
                        // Picked or under the pointer.
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: -2
                            radius: Theme.cornerL
                            color: "transparent"
                            visible: mini.chosen || (!mini.opts.locked && (grab.containsMouse || grab.drag.active))
                            border.width: mini.chosen || grab.drag.active ? 3 : 2
                            border.color: mini.chosen || grab.drag.active ? Theme.primary : Theme.alpha(Theme.primary, 0.6)
                        }
                        MouseArea {
                            id: grab
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton
                            cursorShape: mini.opts.locked ? Qt.PointingHandCursor : drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            drag.target: mini.opts.locked ? null : mini
                            drag.threshold: 3
                            drag.minimumX: 8 * map.k
                            drag.maximumX: Math.max(drag.minimumX, map.width - mini.width - 8 * map.k)
                            drag.minimumY: 8 * map.k + (chrome.visible && !Style.windows ? chrome.barHeight : 0)
                            drag.maximumY: Math.max(drag.minimumY, map.height - mini.height - 8 * map.k
                                - (!chrome.visible ? 0 : Style.windows ? chrome.barHeight : Style.dock ? chrome.dockHeight + 4 : 0))
                            onReleased: {
                                if (mini.opts.locked || (!drag.active && Math.abs(mini.x - mini.homeX) + Math.abs(mini.y - mini.homeY) < 1)) {
                                    page.pick({ mode: "desktop", kind: mini.entry.kind, id: mini.key })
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
                    color: Theme.ink
                    style: Text.Outline
                    styleColor: Theme.alpha(Theme.surface, 0.5)
                }
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: Theme.textLabel
                color: Theme.inkMuted
                text: Lang.t("Drag a widget to move it, click it to change it.")
            }

            // The bar's widgets, by place.
            RowLayout {
                visible: Widgets.bar.length > 0
                Layout.fillWidth: true
                spacing: 10
                MIcon { icon: "toolbar"; size: 22; color: Theme.primary }
                Label { text: Lang.t("In the bar"); font.weight: Font.Bold }
            }
            Flow {
                visible: Widgets.bar.length > 0
                Layout.fillWidth: true
                spacing: 10
                Repeater {
                    model: Widgets.bar
                    Pressable {
                        id: mine
                        required property string modelData
                        readonly property var info: Widgets.info(modelData)
                        readonly property bool current: !!page.sel && page.sel.mode === "bar" && page.sel.kind === modelData
                        readonly property int hue: Widgets.kinds.indexOf(info) + 1
                        readonly property string place: ({ left: Lang.t("Left"), center: Lang.t("Middle"), right: Lang.t("Right") })[Widgets.barOptions(modelData).zone] ?? ""
                        width: mineRow.implicitWidth + 32
                        height: 64
                        color: current ? Theme.primary : Theme.surfaceContainerHighest
                        tint: current ? Theme.inkOnPrimary : Theme.ink
                        restRadius: current ? Theme.cornerL : Theme.cornerXL
                        label: info.label + ", " + place
                        Behavior on color { Tint {} }
                        onClicked: page.pick({ mode: "bar", kind: modelData })
                        Row {
                            id: mineRow
                            anchors.centerIn: parent
                            spacing: 12
                            Item {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 40
                                height: 40
                                Blob { anchors.fill: parent; lobes: mine.info.lobes; fill: mine.current ? Theme.inkOnPrimary : Theme.hueContainer(mine.hue) }
                                MIcon { anchors.centerIn: parent; icon: mine.info.icon; size: 22; filled: true; color: mine.current ? Theme.primary : Theme.hueInk(mine.hue) }
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Label { text: mine.info.label; font.weight: Font.Black; color: mine.current ? Theme.inkOnPrimary : Theme.ink }
                                Label { text: mine.place; font.pixelSize: Theme.textLabel; color: mine.current ? Theme.inkOnPrimary : Theme.inkMuted }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- the editor ------------------------------------------------------------------------------
    Rectangle {
        id: editor
        visible: !!page.sel && !!page.selInfo
        Layout.fillWidth: true
        implicitHeight: visible ? editorColumn.implicitHeight + 40 : 0
        radius: Theme.cornerXXL
        color: Theme.surfaceContainer

        ColumnLayout {
            id: editorColumn
            x: 20
            y: 20
            width: parent.width - 40
            spacing: 18

            GridLayout {
                Layout.fillWidth: true
                columns: editor.width >= 660 ? 2 : 1
                columnSpacing: 20
                rowSpacing: 16

                // The widget as it will look.
                Backdrop {
                    Layout.fillWidth: true
                    Layout.preferredWidth: editor.width * 0.42
                    Layout.preferredHeight: 188
                    Live {
                        anchors.fill: parent
                        anchors.margins: 14
                        kind: page.sel ? page.sel.kind : ""
                        options: page.values
                        card: page.where === "desktop" ? page.values.look !== "bare" : true
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    Layout.preferredWidth: editor.width * 0.52
                    spacing: 16
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Item {
                            implicitWidth: 48
                            implicitHeight: 48
                            readonly property int hue: Widgets.kinds.indexOf(page.selInfo) + 1
                            Blob { anchors.fill: parent; lobes: page.selInfo ? page.selInfo.lobes : 0; fill: Theme.hueContainer(parent.hue) }
                            MIcon { anchors.centerIn: parent; icon: page.selInfo ? page.selInfo.icon : ""; size: 24; filled: true; color: Theme.hueInk(parent.hue) }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Label { text: page.selInfo ? page.selInfo.label : ""; font.pixelSize: Theme.textHeadline; font.weight: Font.Black }
                            Label {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: !page.sel ? "" : page.sel.mode === "kind" ? (page.selInfo ? page.selInfo.hint : "")
                                    : page.sel.mode === "bar" ? Lang.t("In the bar. A click on it shows all of it, a right click its settings.")
                                    : Lang.t("On the desktop. Drag it there to move it.")
                                font.pixelSize: Theme.textLabel
                                color: Theme.inkMuted
                            }
                        }
                        IconBtn {
                            Layout.alignment: Qt.AlignTop
                            icon: "close"
                            size: 36
                            label: Lang.t("Close")
                            onClicked: page.sel = null
                        }
                    }

                    // What can be done with it.
                    Flow {
                        Layout.fillWidth: true
                        spacing: 8
                        Action {
                            visible: !!page.sel && page.sel.mode === "kind"
                            icon: "add_to_queue"
                            text: Lang.t("Add to the desktop")
                            strong: true
                            onClicked: {
                                const id = Widgets.addDesktop(page.sel.kind, "", page.draft)
                                if (id.length > 0) page.pick({ mode: "desktop", kind: page.sel.kind, id: id })
                            }
                        }
                        Action {
                            visible: !!page.sel && page.sel.mode === "kind" && !!page.selInfo && page.selInfo.bar && !Widgets.bar.includes(page.sel.kind)
                            icon: "toolbar"
                            text: Lang.t("Add to the bar")
                            onClicked: {
                                const kind = page.sel.kind
                                Widgets.addBar(kind, page.draft)
                                page.pick({ mode: "bar", kind: kind })
                            }
                        }
                        Label {
                            visible: !!page.sel && page.sel.mode === "kind" && !!page.selInfo && page.selInfo.bar && Widgets.bar.includes(page.sel.kind)
                            height: 44
                            verticalAlignment: Text.AlignVCenter
                            text: Lang.t("Already in the bar")
                            color: Theme.inkMuted
                        }
                        Dropdown {
                            visible: !!page.selEntry && Quickshell.screens.length > 1
                            enabled: !page.values.locked
                            width: 170
                            value: page.selEntry ? page.screenOf(page.selEntry) : ""
                            options: Quickshell.screens.map(s => ({ value: s.name, label: s.name }))
                            onPicked: v => Widgets.setScreen(page.sel.id, v === page.mainName ? "" : v)
                        }
                        IconBtn {
                            visible: !!page.sel && page.sel.mode === "bar"
                            icon: "arrow_back"
                            size: 44
                            tonal: true
                            enabled: !!page.sel && Widgets.inZone(page.values.zone).indexOf(page.sel.kind) > 0
                            opacity: enabled ? 1 : 0.4
                            label: Lang.t("Move left")
                            onClicked: Widgets.shiftBar(page.sel.kind, -1)
                        }
                        IconBtn {
                            visible: !!page.sel && page.sel.mode === "bar"
                            icon: "arrow_forward"
                            size: 44
                            tonal: true
                            enabled: !!page.sel && (() => { const z = Widgets.inZone(page.values.zone); return z.indexOf(page.sel.kind) < z.length - 1 })()
                            opacity: enabled ? 1 : 0.4
                            label: Lang.t("Move right")
                            onClicked: Widgets.shiftBar(page.sel.kind, 1)
                        }
                        Action {
                            visible: !!page.sel && page.sel.mode !== "kind"
                            icon: "delete"
                            text: Lang.t("Remove")
                            onClicked: {
                                if (page.sel.mode === "desktop") Widgets.removeDesktop(page.sel.id)
                                else Widgets.removeBar(page.sel.kind)
                                page.sel = null
                            }
                        }
                    }
                }
            }

            // The variants, each drawn live.
            ColumnLayout {
                visible: !!page.variantOption
                Layout.fillWidth: true
                spacing: 10
                Label { Layout.leftMargin: 8; text: Lang.t("Variant"); font.weight: Font.Bold; color: Theme.primary }
                GridLayout {
                    Layout.fillWidth: true
                    columns: Math.min(editor.width < 640 ? 2 : (page.variantOption?.choices.length > 4 ? 3 : 4), Math.max(1, page.variantOption ? page.variantOption.choices.length : 1))
                    columnSpacing: 10
                    rowSpacing: 10
                    Repeater {
                        model: page.variantOption ? page.variantOption.choices : []
                        Pressable {
                            id: variant
                            required property var modelData
                            readonly property bool current: page.values.style === modelData.value
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 150
                            color: current ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            tint: Theme.ink
                            restRadius: current ? Theme.cornerXL : Theme.cornerL
                            role: Accessible.RadioButton
                            checkable: true
                            selected: current
                            label: modelData.label
                            Behavior on color { Tint {} }
                            onClicked: page.setValue("style", modelData.value)
                            Backdrop {
                                x: 8
                                y: 8
                                width: parent.width - 16
                                height: parent.height - 44
                                border.width: variant.current ? 2 : 0
                                border.color: Theme.primary
                                Live {
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    kind: page.sel ? page.sel.kind : ""
                                    options: Object.assign({}, page.values, { style: variant.modelData.value })
                                    onClicked: page.setValue("style", variant.modelData.value)
                                }
                            }
                            Label {
                                width: parent.width - 12
                                horizontalAlignment: Text.AlignHCenter
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 10
                                text: variant.modelData.label
                                font.weight: variant.current ? Font.Black : Font.DemiBold
                                color: variant.current ? Theme.inkOnPrimaryContainer : Theme.ink
                            }
                        }
                    }
                }
            }

            OptionList {
                title: Lang.t("Options")
                list: page.otherOptions
                values: page.values
                onChanged: (key, value) => page.setValue(key, value)
            }
            OptionList {
                title: Lang.t("Look")
                list: page.lookOptions
                values: page.values
                onChanged: (key, value) => page.setValue(key, value)
            }
        }
    }

    // ---- the gallery --------------------------------------------------------------------------
    Heading { text: Lang.t("All widgets"); note: Lang.t("Click one to see its variants and add it") }
    GridLayout {
        Layout.fillWidth: true
        columns: 3
        columnSpacing: 12
        rowSpacing: 12
        Repeater {
            model: Widgets.kinds
            Pressable {
                id: tile
                required property var modelData
                readonly property bool current: !!page.sel && page.sel.mode === "kind" && page.sel.kind === modelData.kind
                readonly property int onDesktop: Widgets.desktop.filter(w => w.kind === modelData.kind).length
                readonly property bool inBar: Widgets.bar.includes(modelData.kind)
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 226
                color: current ? Theme.primaryContainer : Theme.surfaceContainerHigh
                tint: Theme.ink
                restRadius: current ? Theme.cornerXXL : Theme.cornerXL
                pressedRadius: Theme.cornerL
                label: modelData.label
                Behavior on color { Tint {} }
                onClicked: page.pick({ mode: "kind", kind: modelData.kind })

                Backdrop {
                    x: 10
                    y: 10
                    width: parent.width - 20
                    height: 150
                    Live {
                        anchors.fill: parent
                        anchors.margins: 10
                        kind: tile.modelData.kind
                        options: Widgets.optionsFor(tile.modelData.kind, {}, "desktop")
                        onClicked: page.pick({ mode: "kind", kind: tile.modelData.kind })
                    }
                }
                ColumnLayout {
                    x: 16
                    y: 168
                    width: parent.width - 32
                    spacing: 2
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Label { Layout.fillWidth: true; elide: Text.ElideRight; text: tile.modelData.label; font.weight: Font.Black; color: tile.current ? Theme.inkOnPrimaryContainer : Theme.ink }
                        // Where it is already.
                        Rectangle {
                            visible: tile.onDesktop > 0
                            implicitWidth: deskRow.implicitWidth + 12
                            implicitHeight: 22
                            radius: 11
                            color: Theme.secondaryContainer
                            Row {
                                id: deskRow
                                anchors.centerIn: parent
                                spacing: 3
                                MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "desktop_windows"; size: 13; color: Theme.inkOnSecondaryContainer }
                                Label { visible: tile.onDesktop > 1; anchors.verticalCenter: parent.verticalCenter; text: tile.onDesktop; font.pixelSize: Theme.textLabelS; font.weight: Font.Bold; color: Theme.inkOnSecondaryContainer }
                            }
                        }
                        Rectangle {
                            visible: tile.inBar
                            implicitWidth: 26
                            implicitHeight: 22
                            radius: 11
                            color: Theme.secondaryContainer
                            MIcon { anchors.centerIn: parent; icon: "toolbar"; size: 13; color: Theme.inkOnSecondaryContainer }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        text: tile.modelData.hint
                        font.pixelSize: Theme.textLabelS
                        color: tile.current ? Theme.inkOnPrimaryContainer : Theme.inkMuted
                    }
                }
            }
        }
    }

    // ---- the bar --------------------------------------------------------------------------------
    Heading { text: Lang.t("Widgets in the bar") }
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

    Label {
        Layout.fillWidth: true
        Layout.leftMargin: 8
        wrapMode: Text.Wrap
        font.pixelSize: Theme.textLabel
        color: Theme.inkMuted
        text: Lang.t("Kept in %1, which can also be edited by hand.", "~/.config/voidline/.widgets.json")
    }
}
