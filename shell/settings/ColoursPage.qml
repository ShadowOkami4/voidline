import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    spacing: 24

    readonly property bool fromWallpaper: Config.wallpaperColors && Config.wallpaper.length > 0

    // ---- Preview: the desktop as it looks with these choices ----------------------
    ClippingRectangle {
        Layout.fillWidth: true
        implicitHeight: 260
        radius: Theme.cornerXXL
        color: Theme.surfaceContainer

        Image {
            anchors.fill: parent
            visible: Config.wallpaper.length > 0
            source: Config.wallpaper.length > 0 ? "file://" + Config.wallpaperPath : ""
            sourceSize.width: 1400
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        // The bar
        Rectangle {
            x: 14
            y: 12
            width: parent.width - 28
            height: 34
            radius: 17
            color: Theme.alpha(Theme.surface, 0.88)
            Row {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        anchors.verticalCenter: parent.verticalCenter
                        width: index === 0 ? 26 : 10
                        height: 10
                        radius: 5
                        color: index === 0 ? Theme.primary : Theme.outlineVariant
                    }
                }
            }
            Label {
                anchors.centerIn: parent
                text: Qt.formatTime(new Date(), Config.clock24h ? "HH:mm" : "h:mm AP")
                font.weight: Font.Bold
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                MIcon { icon: "wifi"; size: 18; color: Theme.ink }
                MIcon { icon: "volume_up"; size: 18; color: Theme.ink }
                MIcon { icon: "battery_full"; size: 18; color: Theme.ink }
            }
        }
        // A window
        Rectangle {
            x: 40
            y: 66
            width: Math.min(380, parent.width * 0.45)
            height: parent.height - 92
            radius: Theme.cornerXL
            color: Theme.surfaceContainer
            border.width: 2
            border.color: Theme.primary
            Column {
                x: 20
                y: 20
                width: parent.width - 40
                spacing: 12
                Label { text: Lang.t("Sample window"); font.pixelSize: Theme.textTitle; font.weight: Font.Black }
                Rectangle { width: parent.width; height: 10; radius: 5; color: Theme.surfaceContainerHighest }
                Rectangle { width: parent.width * 0.7; height: 10; radius: 5; color: Theme.surfaceContainerHighest }
                Row {
                    spacing: 8
                    Rectangle {
                        width: 92; height: 36; radius: 18; color: Theme.primary
                        Label { anchors.centerIn: parent; text: Lang.t("Button"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                    }
                    Rectangle {
                        width: 92; height: 36; radius: 18; color: Theme.secondaryContainer
                        Label { anchors.centerIn: parent; text: Lang.t("Other"); font.weight: Font.Bold; color: Theme.inkOnSecondaryContainer }
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 46; height: 26; radius: 13; color: Theme.primary
                        Rectangle { x: parent.width - 23; y: 3; width: 20; height: 20; radius: 10; color: Theme.inkOnPrimary }
                    }
                }
            }
        }
        // The palette made from the wallpaper or the accent colour
        Rectangle {
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 18
            width: swatches.implicitWidth + 24
            height: 60
            radius: 30
            color: Theme.alpha(Theme.surface, 0.88)
            Row {
                id: swatches
                anchors.centerIn: parent
                spacing: 6
                Repeater {
                    model: [Theme.primary, Theme.secondary, Theme.tertiary, Theme.primaryContainer, Theme.secondaryContainer, Theme.tertiaryContainer]
                    Blob {
                        required property color modelData
                        required property int index
                        width: 38
                        height: 38
                        lobes: [8, 4, 0, 5, 8, 4][index]
                        fill: modelData
                    }
                }
            }
        }
    }

    // ---- Light / dark / by the clock ---------------------------------------------
    RowLayout {
        Layout.fillWidth: true
        spacing: 8

        Repeater {
            model: [
                { mode: "light", icon: "light_mode", label: Lang.t("Light") },
                { mode: "dark", icon: "dark_mode", label: Lang.t("Dark") },
                { mode: "auto", icon: "brightness_auto", label: Lang.t("By the clock") }
            ]
            Pressable {
                id: mode
                required property var modelData
                readonly property bool current: modelData.mode === "auto" ? Config.autoTheme
                    : (!Config.autoTheme && Config.dark === (modelData.mode === "dark"))
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 68
                color: current ? Theme.primary : Theme.surfaceContainerHigh
                tint: current ? Theme.inkOnPrimary : Theme.ink
                restRadius: current ? Theme.cornerFull : Theme.cornerXL
                pressedRadius: Theme.cornerL
                Behavior on color { Tint {} }
                onClicked: {
                    Config.autoTheme = modelData.mode === "auto"
                    if (modelData.mode !== "auto") Config.dark = modelData.mode === "dark"
                }

                Row {
                    anchors.centerIn: parent
                    spacing: 10
                    MIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: mode.modelData.icon
                        size: 26
                        filled: mode.current
                        color: mode.current ? Theme.inkOnPrimary : Theme.ink
                    }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: mode.modelData.label
                        font.pixelSize: Theme.textTitle + 2
                        font.weight: Font.Bold
                        color: mode.current ? Theme.inkOnPrimary : Theme.ink
                    }
                }
            }
        }
    }
    Label {
        visible: Config.autoTheme
        Layout.topMargin: -12
        Layout.leftMargin: 8
        text: Lang.t("Light from 7:00, dark from 19:00. Apps follow too when that is on under External apps.")
        font.pixelSize: Theme.textLabel
        color: Theme.inkMuted
    }

    // Pick a picture anywhere and keep a copy with the other wallpapers.
    Process {
        id: addPicture
        command: ["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", ...Apps.appEnv, "sh", "-c",
            "f=$(zenity --file-selection --title=\"$2\" --file-filter=\"$3 | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP\") || exit 1\n"
            + "mkdir -p \"$1\" && cp -f \"$f\" \"$1/\" && echo \"$1/$(basename \"$f\")\"",
            "sh", Wallpapers.dataDir, Lang.t("Add a wallpaper"), Lang.t("Pictures")]
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.trim()
                if (path.length === 0) return
                Wallpapers.refresh()
                if (aim.screenName.length > 0) Config.setScreenWallpaper(aim.screenName, path)
                else { Config.wallpaper = path; Config.screenWallpapers = [] }
            }
        }
    }

    // ---- Wallpaper carousel ------------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10

        Label {
            Layout.leftMargin: 8
            text: Lang.t("Wallpaper")
            font.weight: Font.Bold
            color: Theme.primary
        }

        // With more than one screen: choose which one the next pick is for.
        Choice {
            id: aim
            visible: Quickshell.screens.length > 1
            Layout.fillWidth: true
            property string screenName: ""
            value: screenName
            options: [{ value: "", label: Lang.t("All screens") }].concat(Quickshell.screens.map(s => ({ value: s.name, label: s.name })))
            onPicked: v => screenName = v
        }
        Label {
            visible: aim.visible && aim.screenName.length > 0
            Layout.leftMargin: 8
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            color: Theme.inkMuted
            font.pixelSize: Theme.textLabel + 1
            text: Config.screenWallpaper(aim.screenName).length > 0 ? Lang.t("This screen has its own picture. Pick “none” (the first tile) to follow the others again.")
                : Lang.t("This screen follows the others. Pick a picture to give it its own.")
        }

        ListView {
            id: carousel
            Layout.fillWidth: true
            implicitHeight: 150
            orientation: ListView.Horizontal
            QQC.ScrollBar.horizontal: SettingsScrollBar {}
            activeFocusOnTab: count > 0
            onActiveFocusChanged: if (activeFocus) A11y.reveal(this)
            Keys.onReturnPressed: currentItem?.choose()
            Keys.onEnterPressed: currentItem?.choose()
            Keys.onSpacePressed: currentItem?.choose()
            SettingsWheel { view: carousel; horizontal: true; itemWidth: 180 + carousel.spacing }
            spacing: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: [""].concat(Wallpapers.files).concat(["+"])
            // Start with the wallpaper in use in view.
            onCountChanged: {
                const i = model.indexOf(Config.wallpaper.length > 0 ? Config.wallpaperPath : "")
                if (i > 0) positionViewAtIndex(i, ListView.Contain)
            }

            delegate: Item {
                id: paper
                required property int index
                required property string modelData
                readonly property bool current: (Config.wallpaper.length > 0 ? Config.wallpaperPath : "") === modelData
                // The selected item is wider, as in an M3 carousel.
                readonly property bool adder: modelData === "+"
                width: current ? 250 : (modelData.length === 0 || adder ? 110 : 180)
                height: carousel.height - 16
                Behavior on width { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }

                ClippingRectangle {
                    id: frame
                    anchors.fill: parent
                    radius: Theme.cornerXL
                    color: Theme.surfaceContainerHigh

                    Image {
                        anchors.fill: parent
                        visible: paper.modelData.length > 0 && !paper.adder
                        source: visible ? "file://" + paper.modelData : ""
                        sourceSize.width: 500
                        sourceSize.height: 300
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    Column {
                        anchors.centerIn: parent
                        visible: paper.modelData.length === 0 || paper.adder
                        spacing: 4
                        MIcon { anchors.horizontalCenter: parent.horizontalCenter; icon: paper.adder ? "add_photo_alternate" : "hide_image"; size: 26; color: paper.adder ? Theme.primary : Theme.inkMuted }
                        Label { anchors.horizontalCenter: parent.horizontalCenter; text: paper.adder ? Lang.t("Add") : Lang.t("None"); font.pixelSize: Theme.textLabel; color: paper.adder ? Theme.primary : Theme.inkMuted }
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: frame.radius
                        color: "transparent"
                        border.width: paper.activeFocus ? 6 : (paper.current ? 4 : 0)
                        border.color: paper.activeFocus ? Theme.ink : Theme.primary
                    }
                }

                Item {
                    x: parent.width - width - 10
                    y: 10
                    width: 30
                    height: 30
                    scale: paper.current ? 1 : 0
                    Behavior on scale { Spring {} }
                    Blob { anchors.fill: parent; lobes: 8; fill: Theme.primary }
                    MIcon { anchors.centerIn: parent; icon: "check"; size: 18; color: Theme.inkOnPrimary }
                }

                function choose() {
                    if (adder) { if (!addPicture.running) addPicture.running = true; return }
                    if (aim.screenName.length > 0) Config.setScreenWallpaper(aim.screenName, modelData)
                    else { Config.wallpaper = modelData; Config.screenWallpapers = [] }
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { carousel.currentIndex = paper.index; paper.choose() }
                }
            }
        }

        Label {
            Layout.leftMargin: 8
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.pixelSize: Theme.textLabel
            color: Theme.inkMuted
            text: Lang.t("Add your own images to ") + Wallpapers.dataDir.replace(Wallpapers.home, "~") + Lang.t(" or ~/Pictures/Wallpapers.")
        }
    }

    // ---- Live wallpapers -------------------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        visible: Wallpapers.live.length > 0
        spacing: 10

        Label {
            Layout.leftMargin: 8
            text: Lang.t("Live wallpapers")
            font.weight: Font.Bold
            color: Theme.primary
        }

        ListView {
            id: liveCarousel
            Layout.fillWidth: true
            implicitHeight: 150
            orientation: ListView.Horizontal
            QQC.ScrollBar.horizontal: SettingsScrollBar {}
            activeFocusOnTab: count > 0
            onActiveFocusChanged: if (activeFocus) A11y.reveal(this)
            Keys.onReturnPressed: currentItem?.choose()
            Keys.onEnterPressed: currentItem?.choose()
            Keys.onSpacePressed: currentItem?.choose()
            SettingsWheel { view: liveCarousel; horizontal: true; itemWidth: 180 + liveCarousel.spacing }
            spacing: 8
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: Wallpapers.live

            delegate: Item {
                id: card
                required property int index
                function choose() { Config.wallpaper = "live:" + modelData.id }
                required property var modelData
                readonly property bool current: Config.liveId === modelData.id
                width: current ? 250 : 180
                height: liveCarousel.height - 16
                Behavior on width { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }

                ClippingRectangle {
                    anchors.fill: parent
                    radius: Theme.cornerXL
                    color: Theme.surfaceContainerHigh

                    Image {
                        anchors.fill: parent
                        source: "file://" + card.modelData.preview
                        sourceSize.width: 500
                        sourceSize.height: 300
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // Name plate
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: 40
                        color: Theme.alpha(Theme.surface, 0.72)
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            x: 14
                            spacing: 6
                            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "play_circle"; filled: true; size: 18; color: Theme.primary }
                            Label { anchors.verticalCenter: parent.verticalCenter; text: card.modelData.name; font.weight: Font.Bold }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.cornerXL
                        color: "transparent"
                        border.width: card.activeFocus ? 6 : (card.current ? 4 : 0)
                        border.color: card.activeFocus ? Theme.ink : Theme.primary
                    }
                }

                Item {
                    x: parent.width - width - 10
                    y: 10
                    width: 30
                    height: 30
                    scale: card.current ? 1 : 0
                    Behavior on scale { Spring {} }
                    Blob { anchors.fill: parent; lobes: 8; fill: Theme.primary }
                    MIcon { anchors.centerIn: parent; icon: "check"; size: 18; color: Theme.inkOnPrimary }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { liveCarousel.currentIndex = card.index; card.choose() }
                }
            }
        }

        Label {
            Layout.leftMargin: 8
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            font.pixelSize: Theme.textLabel
            color: Theme.inkMuted
            text: Lang.t("Live wallpapers are small programs. Only add ones you trust, in ") + Config.liveDir.replace(Wallpapers.home, "~") + "."
        }
    }

    // ---- Options of the live wallpaper in use -------------------------------------------
    SegGroup {
        id: liveOptions
        readonly property var info: Wallpapers.liveInfo(Config.liveId)
        readonly property var values: Wallpapers.liveValues(Config.liveId)
        visible: !!info
        title: info ? info.name : ""

        Repeater {
            model: liveOptions.info ? liveOptions.info.options : []

            SegItem {
                id: opt
                required property var modelData
                required property int index
                readonly property var value: liveOptions.values[modelData.key]
                readonly property string kind: modelData.type || (typeof modelData.default === "boolean" ? "toggle" : "slider")
                readonly property real lo: modelData.min ?? 0
                readonly property real hi: modelData.max ?? 1
                readonly property real stepSize: modelData.step ?? 0.01
                function save(v) { Config.setLiveOption(Config.liveId, modelData.key, String(v)) }

                icon: kind === "toggle" ? "toggle_on" : (kind === "choice" ? "format_list_bulleted" : "tune")
                hue: index + 1
                lobes: [8, 4, 0, 5][index % 4]
                title: modelData.label || modelData.key

                Row {
                    spacing: 8
                    Label {
                        visible: opt.kind === "slider"
                        anchors.verticalCenter: parent.verticalCenter
                        text: Number(opt.value ?? 0).toFixed(opt.stepSize >= 1 ? 0 : (opt.stepSize >= 0.1 ? 1 : 2))
                        font.pixelSize: Theme.textTitle + 2
                        font.weight: Font.Black
                        color: Theme.primary
                    }
                    Toggle {
                        visible: opt.kind === "toggle"
                        checked: opt.value === true
                        onToggled: v => opt.save(v)
                    }
                }

                extra: [
                    ExpSlider {
                        Layout.fillWidth: true
                        implicitHeight: 36
                        visible: opt.kind === "slider"
                        value: (Number(opt.value ?? opt.lo) - opt.lo) / Math.max(0.0001, opt.hi - opt.lo)
                        onMoved: v => {
                            const snapped = Math.round((opt.lo + v * (opt.hi - opt.lo)) / opt.stepSize) * opt.stepSize
                            if (Math.abs(snapped - Number(opt.value)) > 0.00001) opt.save(Number(snapped.toFixed(4)))
                        }
                    },
                    Choice {
                        Layout.fillWidth: true
                        visible: opt.kind === "choice"
                        value: opt.value
                        options: opt.modelData.choices || []
                        onPicked: v => opt.save(v)
                    }
                ]
            }
        }

        SegItem {
            icon: "battery_saver"
            hue: 0
            lobes: 5
            title: Lang.t("Pause on battery")
            description: Lang.t("Freeze live wallpapers while the laptop is unplugged.")
            Toggle { checked: Config.livePauseOnBattery; onToggled: v => Config.livePauseOnBattery = v }
        }
        SegItem {
            icon: "tab_inactive"
            hue: 2
            lobes: 8
            title: Lang.t("Pause behind windows")
            description: Lang.t("Animate only while the desktop is visible.")
            Toggle { checked: Config.livePauseWhenCovered; onToggled: v => Config.livePauseWhenCovered = v }
        }
        SegItem {
            icon: "slow_motion_video"
            hue: 4
            lobes: 4
            title: Lang.t("Smoothness")
            description: Lang.t("Higher is smoother and uses more power.")
            extra: Choice {
                Layout.fillWidth: true
                value: Config.liveFps
                options: [
                    { value: 15, label: "15 fps" },
                    { value: 30, label: "30 fps" },
                    { value: 60, label: "60 fps" }
                ]
                onPicked: v => Config.liveFps = v
            }
        }
    }

    // ---- Colours -----------------------------------------------------------------
    SegGroup {
        title: Lang.t("Colours")

        SegItem {
            icon: "wallpaper"
            hue: 0
            lobes: 8
            title: Lang.t("Use wallpaper colours")
            description: Config.wallpaper.length > 0 ? Lang.t("The palette follows the wallpaper.") : Lang.t("Pick a wallpaper to use this.")
            Toggle { checked: Config.wallpaperColors; onToggled: v => Config.wallpaperColors = v }
        }

        SegItem {
            icon: "palette"
            hue: 2
            lobes: 4
            title: Lang.t("Accent colour")
            description: page.fromWallpaper ? Lang.t("Used when wallpaper colours are off.") : Lang.t("Every surface is tinted from this colour.")
            opacity: page.fromWallpaper ? 0.55 : 1

            extra: Flow {
                Layout.fillWidth: true
                spacing: 10
                Repeater {
                    model: ["#8E6BFF", "#4C8DFF", "#22B8A6", "#5FAE4B", "#E0A21B", "#F2743A", "#E5484D", "#E255A1",
                            "#A69BD8", "#577C99", "#4AA9C5", "#839564", "#CA8E75", "#B66580", "#A23ACD", "#FF758C",
                            "#FFBA49", "#87CC9A", "#007F86", "#6BB5FF", "#4F46B0", "#888888"]
                    Item {
                        id: swatch
                        required property string modelData
                        readonly property bool current: Config.accent.toLowerCase() === modelData.toLowerCase()
                        width: 52
                        height: 52

                        Blob {
                            anchors.fill: parent
                            lobes: swatch.current ? 8 : 0
                            fill: swatch.modelData
                        }
                        MIcon {
                            anchors.centerIn: parent
                            icon: "check"
                            size: 24
                            readonly property color background: swatch.modelData
                            color: Theme.symbolInk(background)
                            scale: swatch.current ? 1 : 0
                            Behavior on scale { Spring {} }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Config.accent = swatch.modelData
                        }
                    }
                }
            }
        }
        SegItem {
            icon: "colorize"
            title: Lang.t("Custom accent")
            enabled: !page.fromWallpaper
            opacity: enabled ? 1 : 0.55
            Row {
                spacing: 10
                Rectangle {
                    width: 130; height: 40; radius: 20
                    color: Theme.surfaceContainerHighest
                    TextInput {
                        id: customAccent
                        anchors.centerIn: parent
                        color: validHex ? Theme.ink : Theme.error
                        readonly property bool validHex: /^#[0-9a-f]{6}$/i.test(text)
                        text: Config.accent
                        selectByMouse: true
                        maximumLength: 7
                        onEditingFinished: if (validHex) Config.accent = text
                    }
                }
                Rectangle { width: 40; height: 40; radius: 20; color: customAccent.validHex ? customAccent.text : Config.accent }
                IconBtn { icon: "restart_alt"; label: Lang.t("Reset"); onClicked: { Config.accent = "#8E6BFF"; customAccent.text = Qt.binding(() => Config.accent) } }
            }
        }
    }
}
