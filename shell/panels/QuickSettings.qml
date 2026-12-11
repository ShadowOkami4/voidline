import Quickshell
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.core
import qs.compositor
import qs.services
import qs.widgets

PanelSurface {
    id: root

    open: Shell.panel === "quick"
    anchor: Style.quickAnchor
    panelWidth: 420
    panelHeight: (view === "" ? column.implicitHeight : menu.implicitHeight) + 40

    property string armed: ""
    // Which row is folded out of the header: "power", "mode", "phone" or "".
    property string fold: ""
    // The load is only read while its row is folded out.
    onFoldChanged: Sys.watching = open && fold === "mode"
    readonly property string person: Quickshell.env("USER") || ""
    readonly property string upText: {
        const m = Math.floor(Sys.uptime / 60)
        if (m <= 0) return ""
        return Lang.t("Up %1", m >= 60 ? Lang.t("%1 h %2 min", Math.floor(m / 60), m % 60) : Lang.t("%1 min", m))
    }
    // Recording time, counted while quick settings is open.
    property real now: Date.now()
    Timer { interval: 1000; running: root.open && Capture.recording; repeat: true; triggeredOnStart: true; onTriggered: root.now = Date.now() }
    readonly property string recText: {
        const s = Math.max(0, Math.floor((now - Capture.since) / 1000))
        return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0")
    }
    // Power modes, coolest first.
    readonly property var modes: PowerProfiles.hasPerformanceProfile
        ? [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance] : [PowerProfile.PowerSaver, PowerProfile.Balanced]
    function modeName(m) { return m === PowerProfile.PowerSaver ? Lang.t("Power saver") : (m === PowerProfile.Performance ? Lang.t("Performance") : Lang.t("Balanced")) }
    function modeIcon(m) { return m === PowerProfile.PowerSaver ? "energy_savings_leaf" : (m === PowerProfile.Performance ? "bolt" : "balance") }

    // The round toggles. `act` switches; `sub` replaces the name when it says more.
    readonly property var toggles: {
        const list = [
            { text: Lang.t("Do not disturb"), sub: Config.doNotDisturb ? Lang.t("Quiet") : "", icon: Config.doNotDisturb ? "notifications_off" : "notifications", on: Config.doNotDisturb, act: () => Config.doNotDisturb = !Config.doNotDisturb },
            { text: Lang.t("Dark theme"), icon: Config.dark ? "dark_mode" : "light_mode", on: Config.dark, act: () => Config.dark = !Config.dark },
        ]
        if (Appearance.nightAvailable)
            list.push({ text: Lang.t("Night light"), icon: "nightlight", on: Config.nightLight, act: () => Config.nightLight = !Config.nightLight })
        list.push({ text: Lang.t("Keep awake"), icon: "coffee", on: Idle.awake, act: () => Idle.awake = !Idle.awake })
        if (Audio.hasMic)
            list.push({ text: Lang.t("Microphone"), sub: Audio.micMuted ? Lang.t("Muted") : "", icon: Audio.micMuted ? "mic_off" : "mic", on: Audio.micMuted, act: () => Audio.toggleMic() })
        list.push({ text: Lang.t("Colour picker"), icon: "colorize", on: false, act: () => { Shell.close(); Capture.pickColour() } })
        if (Access.hasReader)
            list.push({ text: Lang.t("Screen reader"), icon: "record_voice_over", on: Config.screenReader, act: () => Access.toggleReader() })
        list.push({ text: Lang.t("Keyboard"), icon: "keyboard", on: Config.onScreenKeyboard, act: () => Access.toggleKeyboard() })
        if (Vpn.available)
            list.push({ text: "VPN", sub: Vpn.busy ? Lang.t("Connecting…") : "", icon: Vpn.active ? "vpn_lock" : "vpn_key_off", on: !!Vpn.active, act: () => Vpn.toggle() })
        return list
    }
    // "" is the normal view; "wifi" and "bluetooth" are the mini menus.
    property string view: ""

    onOpenChanged: { armed = ""; view = ""; fold = ""; unfolded = []; if (open) Sys.once(); Vpn.watching = open; if (open && Phone.installed) Phone.refresh() }
    Behavior on panelHeight { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }

    // A small chip in the header that folds out a row.
    component Chip: Pressable {
        id: chip
        property string fold
        property string icon
        property string text
        property string extra: ""
        property bool warn: false
        readonly property bool on: root.fold === fold
        implicitWidth: chipRow.implicitWidth + 18
        implicitHeight: 26
        restRadius: 13
        pressedRadius: 9
        color: on ? Theme.secondaryContainer : Theme.surfaceContainerHighest
        tint: Theme.inkOnSecondaryContainer
        selected: on
        Behavior on color { Tint {} }
        onClicked: root.fold = on ? "" : fold
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 4
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: chip.icon; size: 15; filled: chip.on; color: chip.warn ? Theme.error : (chip.on ? Theme.inkOnSecondaryContainer : Theme.inkMuted) }
            Label { visible: chip.text.length > 0; anchors.verticalCenter: parent.verticalCenter; text: chip.text; font.pixelSize: Theme.textLabel; font.weight: Font.DemiBold; color: chip.on ? Theme.inkOnSecondaryContainer : Theme.inkMuted }
            MIcon { visible: chip.extra.length > 0; anchors.verticalCenter: parent.verticalCenter; icon: chip.extra; size: 14; filled: true; color: chip.on ? Theme.inkOnSecondaryContainer : Theme.inkMuted }
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: chip.on ? "expand_less" : "expand_more"; size: 14; color: chip.on ? Theme.inkOnSecondaryContainer : Theme.inkMuted }
        }
    }

    // A pill in a folded-out row: icon over text.
    component Pill: Pressable {
        id: pill
        property string icon
        property string text
        property bool on: false
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: 62
        restRadius: on ? Theme.cornerM : Theme.cornerL
        color: on ? Theme.primary : Theme.surfaceContainerHighest
        tint: on ? Theme.inkOnPrimary : Theme.ink
        checkable: role === Accessible.RadioButton
        selected: on
        label: text
        Behavior on color { Tint {} }
        Column {
            anchors.centerIn: parent
            spacing: 3
            MIcon { anchors.horizontalCenter: parent.horizontalCenter; icon: pill.icon; size: 20; filled: pill.on; color: pill.on ? Theme.inkOnPrimary : Theme.ink }
            Label { anchors.horizontalCenter: parent.horizontalCenter; text: pill.text; font.pixelSize: Theme.textLabelS; font.weight: Font.DemiBold; color: pill.on ? Theme.inkOnPrimary : Theme.ink }
        }
    }

    // ---- motion -----------------------------------------------------------------------
    // Main view <-> mini menu: one slides out to the left, the other in from the right.
    property string lastView: "wifi"
    onViewChanged: if (view !== "") lastView = view
    property real page: view === "" ? 0 : 1
    Behavior on page { NumberAnimation { duration: Motion.effectsSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.effectsSlowCurve } }
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }

    // Notifications grouped by app, in the order of each app's newest one.
    // Three or more of one app fold into the newest plus a "more" line.
    property var unfolded: []
    readonly property var noteRows: {
        const groups = []
        for (const n of Notifs.list) {
            const app = n.appName || ""
            let g = groups.find(x => x.app === app)
            if (!g) { g = { app: app, items: [] }; groups.push(g) }
            g.items.push(n)
        }
        const rows = []
        for (const g of groups) {
            const many = g.items.length >= 3
            const open = many && unfolded.includes(g.app)
            if (open) rows.push({ kind: "head", app: g.app, count: g.items.length, n: g.items[0], all: g.items })
            for (const n of (many && !open ? g.items.slice(0, 1) : g.items)) rows.push({ kind: "card", app: g.app, n: n })
            if (many && !open) rows.push({ kind: "more", app: g.app, count: g.items.length - 1, n: g.items[0] })
        }
        return rows
    }
    // Row data by key, for the keyed list below.
    readonly property var noteByKey: {
        const out = {}
        for (const r of noteRows) out[r.kind + ":" + r.n.id] = r
        return out
    }
    readonly property var earlierByKey: {
        const out = {}
        for (const e of Notifs.earlier) out[e.key] = e
        return out
    }

    // Power actions need a second click within three seconds.
    function power(action) {
        if (armed !== action) { armed = action; disarm.restart(); return }
        armed = ""
        Shell.close()
        if (action === "logout") Compositor.quit()
        else Quickshell.execDetached(["systemctl", action])
    }

    QuickMenu {
        id: menu
        x: 20 + (1 - root.page) * 48
        y: 20
        width: parent.width - 40
        visible: root.page > 0.01
        opacity: root.page
        kind: root.lastView === "bluetooth" ? "bluetooth" : "wifi"
        onBack: root.view = ""
    }

    ColumnLayout {
        id: column
        x: 20 - root.page * 48
        y: 20
        width: parent.width - 40
        spacing: 14
        visible: root.page < 0.99
        opacity: 1 - root.page

        // ---- header: who, how long, battery; settings, lock and power ----------------
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: head.implicitHeight + 24
            radius: Theme.cornerXL
            color: Theme.surfaceContainerHigh
            opacity: root.shown(0)
            transform: Translate { y: (1 - root.shown(0)) * 22 }

            ColumnLayout {
                id: head
                x: 12
                y: 12
                width: parent.width - 24
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 12
                    Item {
                        implicitWidth: 46
                        implicitHeight: 46
                        Blob { anchors.fill: parent; lobes: 9; fill: Theme.primaryContainer; rotation: root.shown(0) * 30 }
                        Label {
                            anchors.centerIn: parent
                            text: root.person.charAt(0).toUpperCase()
                            font.pixelSize: 20
                            font.weight: Font.Black
                            color: Theme.inkOnPrimaryContainer
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0
                        Label {
                            Layout.fillWidth: true
                            text: root.person
                            font.pixelSize: Theme.textTitle
                            font.weight: Font.Bold
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 4
                            Label {
                                visible: root.upText.length > 0
                                text: root.upText
                                font.pixelSize: Theme.textLabel
                                color: Theme.inkMuted
                            }
                            Item { implicitWidth: 2 }
                            // Battery and power mode; folds out the modes.
                            Chip {
                                fold: "mode"
                                icon: Battery.available ? Battery.icon : root.modeIcon(PowerProfiles.profile)
                                text: Battery.available ? Battery.percent + " %" : root.modeName(PowerProfiles.profile)
                                extra: Battery.available && PowerProfiles.profile !== PowerProfile.Balanced ? root.modeIcon(PowerProfiles.profile) : ""
                                warn: Battery.available && Battery.percent <= 15 && !Battery.charging
                                label: Lang.t("Power mode") + ": " + root.modeName(PowerProfiles.profile)
                            }
                            // The phone, only while it is in reach.
                            Chip {
                                visible: Phone.installed && !!Phone.main && Phone.main.reachable
                                fold: "phone"
                                icon: "smartphone"
                                text: Phone.main && Phone.main.charge >= 0 ? Phone.main.charge + " %" : ""
                                extra: Phone.main && Phone.main.charging ? "bolt" : ""
                                label: Phone.main ? Phone.main.name : ""
                            }
                            Item { Layout.fillWidth: true }
                        }
                    }
                    IconBtn { icon: "settings"; size: 40; tonal: true; label: Lang.t("Settings"); onClicked: Shell.openSettings() }
                    IconBtn { icon: "lock"; size: 40; tonal: true; label: Lang.t("Lock"); onClicked: Shell.lock() }
                    IconBtn {
                        icon: root.fold === "power" ? "close" : "power_settings_new"
                        size: 40
                        selected: root.fold === "power"
                        tonal: true
                        label: Lang.t("Power options")
                        onClicked: { root.fold = root.fold === "power" ? "" : "power"; root.armed = "" }
                    }
                }

                // Power options, folded out from the power button. A second
                // click within three seconds does it.
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.fold === "power"
                    spacing: 6
                    Repeater {
                        model: [
                            { id: "suspend", icon: "bedtime", text: Lang.t("Sleep") },
                            { id: "logout", icon: "logout", text: Lang.t("Log out") },
                            { id: "reboot", icon: "restart_alt", text: Lang.t("Restart") },
                            { id: "poweroff", icon: "power_settings_new", text: Lang.t("Shut down") }
                        ]
                        Pressable {
                            id: pw
                            required property var modelData
                            readonly property bool hot: root.armed === modelData.id
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 62
                            restRadius: hot ? Theme.cornerM : Theme.cornerL
                            color: hot ? Theme.errorContainer : Theme.surfaceContainerHighest
                            tint: hot ? Theme.inkOnErrorContainer : Theme.ink
                            label: hot ? Lang.t("Click again: %1", modelData.text) : modelData.text
                            Behavior on color { Tint {} }
                            onClicked: root.power(modelData.id)
                            Column {
                                anchors.centerIn: parent
                                spacing: 3
                                MIcon {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    icon: pw.hot ? "check" : pw.modelData.icon
                                    size: 20
                                    filled: pw.hot
                                    color: pw.hot ? Theme.inkOnErrorContainer : Theme.ink
                                }
                                Label {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: pw.hot ? Lang.t("Sure?") : pw.modelData.text
                                    font.pixelSize: Theme.textLabelS
                                    font.weight: Font.DemiBold
                                    color: pw.hot ? Theme.inkOnErrorContainer : Theme.ink
                                }
                            }
                        }
                    }
                }

                // Power modes, folded out from the battery chip.
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.fold === "mode"
                    spacing: 6
                    Repeater {
                        model: root.modes
                        Pill {
                            required property var modelData
                            on: PowerProfiles.profile === modelData
                            icon: root.modeIcon(modelData)
                            text: root.modeName(modelData)
                            role: Accessible.RadioButton
                            onClicked: PowerProfiles.profile = modelData
                        }
                    }
                }

                // Processor, memory and temperature, under the modes.
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.fold === "mode"
                    spacing: 6
                    Repeater {
                        model: [
                            { icon: "memory", label: "CPU", value: Math.round(Sys.cpu * 100) + " %", level: Sys.cpu, tone: Theme.primary },
                            { icon: "memory_alt", label: Lang.t("Memory"), value: Sys.memoryGb.toFixed(1) + " GB", level: Sys.memory, tone: Theme.tertiary },
                            { icon: "device_thermostat", label: Lang.t("Heat"), value: Sys.temperature > 0 ? Sys.temperature + " °C" : "–", level: Math.max(0, Math.min(1, (Sys.temperature - 30) / 65)), tone: Theme.secondary }
                        ]
                        Rectangle {
                            id: gauge
                            required property var modelData
                            required property int index
                            readonly property real step: 4.6 + index * 0.35
                            readonly property color tone: modelData.level > 0.85 ? Theme.error : modelData.tone
                            // Follows the reading softly; the ring also sweeps in on opening.
                            property real level: Math.max(0, Math.min(1, modelData.level))
                            Behavior on level { NumberAnimation { duration: Motion.spatialSlow; easing.type: Easing.OutCubic } }
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 64
                            radius: Theme.cornerL
                            color: Theme.surfaceContainerHighest
                            opacity: root.shown(step)
                            transform: Translate { y: (1 - root.shown(gauge.step)) * 22 }

                            Item {
                                id: ring
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: 40
                                height: 40
                                Shape {
                                    anchors.fill: parent
                                    preferredRendererType: Shape.CurveRenderer
                                    ShapePath {
                                        fillColor: "transparent"
                                        strokeColor: Theme.alpha(Theme.ink, 0.12)
                                        strokeWidth: 4
                                        PathAngleArc { centerX: 20; centerY: 20; radiusX: 17; radiusY: 17; startAngle: 0; sweepAngle: 360 }
                                    }
                                    ShapePath {
                                        fillColor: "transparent"
                                        strokeColor: gauge.tone
                                        strokeWidth: 4
                                        capStyle: ShapePath.RoundCap
                                        PathAngleArc {
                                            centerX: 20; centerY: 20; radiusX: 17; radiusY: 17
                                            startAngle: -90
                                            sweepAngle: Math.max(1, 360 * gauge.level * root.shown(gauge.step))
                                        }
                                    }
                                }
                                MIcon { anchors.centerIn: parent; icon: gauge.modelData.icon; size: 18; color: gauge.tone }
                            }
                            Column {
                                anchors.left: ring.right
                                anchors.leftMargin: 10
                                anchors.right: parent.right
                                anchors.rightMargin: 8
                                anchors.verticalCenter: parent.verticalCenter
                                Label { width: parent.width; elide: Text.ElideRight; text: gauge.modelData.value; font.weight: Font.Black; font.pixelSize: Theme.textBody }
                                Label { width: parent.width; elide: Text.ElideRight; text: gauge.modelData.label; font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                            }
                        }
                    }
                }

                // The phone, folded out from its chip.
                RowLayout {
                    Layout.fillWidth: true
                    visible: root.fold === "phone" && !!Phone.main && Phone.main.reachable
                    spacing: 6
                    Pill { icon: "content_paste_go"; text: Lang.t("Send clipboard"); onClicked: Phone.sendClipboard(Phone.main.id) }
                    Pill { icon: "ring_volume"; text: Lang.t("Ring it"); onClicked: Phone.ring(Phone.main.id) }
                    Pill { icon: "settings"; text: Lang.t("Phone"); onClicked: { Shell.close(); Shell.openSettings("phone") } }
                }
            }
        }

        // ---- connections: the two big tiles -----------------------------------------
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                transform: Translate { y: (1 - root.shown(1.0)) * 22 }
                icon: Network.icon
                title: Network.type === "ethernet" ? "Ethernet" : Lang.t("Wi-Fi")
                subtitle: Network.label
                active: Network.connected
                enabledInput: Network.available
                opacity: (Network.available ? 1 : 0.5) * root.shown(1)
                hasMore: Network.available
                onMore: root.view = "wifi"
                onClicked: Network.setWifi(!Network.wifiEnabled)
            }
            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                transform: Translate { y: (1 - root.shown(1.25)) * 22 }
                icon: Bt.on ? (Bt.connected.length > 0 ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled"
                title: "Bluetooth"
                subtitle: !Bt.available ? Lang.t("Unavailable") : (Bt.switching ? Lang.t("Switching on…")
                    : (!Bt.on ? Lang.t("Off") : (Bt.connected.length > 0 ? Bt.connected[0].name : Lang.t("On"))))
                active: Bt.on
                enabledInput: Bt.available
                opacity: (Bt.available ? 1 : 0.5) * root.shown(1.25)
                hasMore: Bt.available
                onMore: root.view = "bluetooth"
                onClicked: Bt.setOn(!Bt.on)
            }
        }

        // ---- round toggles: the shape turns from a circle into a cookie when on ------
        // Four equal columns, sized from the panel so every row lines up.
        GridLayout {
            id: toggleGrid
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 4
            rowSpacing: 10
            readonly property real cell: Math.floor((column.width - 3 * columnSpacing) / 4)
            readonly property int knobSize: Math.min(66, Math.floor(cell) - 18)
            Repeater {
                model: root.toggles
                Item {
                    id: tg
                    required property var modelData
                    required property int index
                    readonly property real step: 1.6 + index * 0.22
                    Layout.preferredWidth: toggleGrid.cell
                    implicitHeight: toggleGrid.knobSize + 28
                    opacity: root.shown(step)
                    transform: Translate { y: (1 - root.shown(tg.step)) * 22 }

                    Pressable {
                        id: knob
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: toggleGrid.knobSize
                        height: toggleGrid.knobSize
                        color: "transparent"
                        restRadius: toggleGrid.knobSize / 2
                        pressedRadius: toggleGrid.knobSize / 2
                        checkable: true
                        selected: tg.modelData.on
                        label: tg.modelData.text + ", " + (tg.modelData.sub || (tg.modelData.on ? Lang.t("On") : Lang.t("Off")))
                        onClicked: tg.modelData.act()
                        Blob {
                            anchors.fill: parent
                            z: -1
                            lobes: tg.modelData.on ? 8 : 0
                            fill: tg.modelData.on ? Theme.primary : Theme.surfaceContainerHighest
                            rotation: tg.modelData.on ? 22 : 0
                            scale: knob.pressed ? 0.9 : 1
                            Behavior on rotation { Spring {} }
                            Behavior on scale { Spring {} }
                        }
                        MIcon {
                            anchors.centerIn: parent
                            icon: tg.modelData.icon
                            size: 26
                            filled: tg.modelData.on
                            color: tg.modelData.on ? Theme.inkOnPrimary : Theme.ink
                        }
                    }
                    Label {
                        anchors.top: knob.bottom
                        anchors.topMargin: 6
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: tg.modelData.sub || tg.modelData.text
                        elide: Text.ElideRight
                        font.pixelSize: Theme.textLabelS
                        font.weight: Font.DemiBold
                        color: tg.modelData.on ? Theme.ink : Theme.inkMuted
                    }
                }
            }
        }

        // ---- capture: one split button, picture on the left, video on the right ------
        RowLayout {
            Layout.fillWidth: true
            spacing: 3
            opacity: root.shown(2.8)
            transform: Translate { y: (1 - root.shown(2.8)) * 22 }

            Pressable {
                id: shot
                Layout.fillWidth: true
                Layout.preferredWidth: 3
                implicitHeight: 56
                enabledInput: !Capture.recording
                opacity: Capture.recording ? 0.5 : 1
                color: Theme.secondaryContainer
                tint: Theme.inkOnSecondaryContainer
                restRadius: Theme.cornerXS
                pressedRadius: Theme.cornerXS
                topLeftRadius: 28
                bottomLeftRadius: 28
                label: Lang.t("Screenshot of an area")
                onClicked: Capture.shoot("region")
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 10
                    MIcon { icon: "screenshot_region"; size: 22; color: Theme.inkOnSecondaryContainer }
                    Label { text: Lang.t("Screenshot"); font.weight: Font.Bold; color: Theme.inkOnSecondaryContainer }
                }
            }
            Pressable {
                id: rec
                Layout.fillWidth: true
                Layout.preferredWidth: Capture.recording ? 3 : 2
                Behavior on Layout.preferredWidth { Spring {} }
                implicitHeight: 56
                color: Capture.recording ? Theme.errorContainer : Theme.tertiaryContainer
                tint: Capture.recording ? Theme.inkOnErrorContainer : Theme.inkOnTertiaryContainer
                restRadius: Theme.cornerXS
                pressedRadius: Theme.cornerXS
                topRightRadius: 28
                bottomRightRadius: 28
                label: Capture.recording ? Lang.t("Stop recording") + ", " + root.recText : Lang.t("Record the screen")
                Behavior on color { Tint {} }
                onClicked: Capture.toggleRecording()
                RowLayout {
                    anchors.centerIn: parent
                    spacing: 10
                    Rectangle {
                        // A red dot that becomes a stop square while recording.
                        implicitWidth: 16
                        implicitHeight: 16
                        radius: Capture.recording ? 3 : 8
                        color: Capture.recording ? Theme.inkOnErrorContainer : Theme.error
                        Behavior on radius { Spring {} }
                        SequentialAnimation on opacity {
                            running: Capture.recording
                            loops: Animation.Infinite
                            alwaysRunToEnd: true
                            NumberAnimation { to: 0.35; duration: 700 }
                            NumberAnimation { to: 1; duration: 700 }
                        }
                    }
                    Label {
                        text: Capture.recording ? root.recText : Lang.t("Record")
                        font.weight: Font.Bold
                        font.features: ({ "tnum": 1 })
                        color: Capture.recording ? Theme.inkOnErrorContainer : Theme.inkOnTertiaryContainer
                    }
                }
            }
        }

        ExpSlider {
            Layout.fillWidth: true
            icon: Audio.icon
            opacity: root.shown(3.4)
            transform: Translate { y: (1 - root.shown(3.4)) * 22 }
            value: Audio.volume
            onMoved: v => Audio.setVolume(v)
        }
        ExpSlider {
            Layout.fillWidth: true
            visible: Brightness.available
            icon: "brightness_medium"
            opacity: root.shown(4)
            transform: Translate { y: (1 - root.shown(4)) * 22 }
            value: Brightness.value
            accent: Theme.tertiary
            onMoved: v => Brightness.set(v)
        }
        // Monitors on a cable, one slider each.
        Repeater {
            model: Brightness.externals
            ExpSlider {
                required property var modelData
                Layout.fillWidth: true
                icon: "desktop_windows"
                opacity: root.shown(4.3)
                transform: Translate { y: (1 - root.shown(4.3)) * 22 }
                value: Brightness.levelOf(modelData.bus)
                accent: Theme.tertiary
                onMoved: v => Brightness.setExternal(modelData.bus, v)
            }
        }


        MediaCard {
            Layout.fillWidth: true
            opacity: root.shown(5.6)
            transform: Translate { y: (1 - root.shown(5.6)) * 22 }
            visible: Media.available
        }

        // Notifications
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            opacity: root.shown(6.2)
            transform: Translate { y: (1 - root.shown(6.2)) * 22 }
            Label {
                Layout.fillWidth: true
                text: Lang.t("Notifications")
                font.pixelSize: Theme.textTitle
                font.weight: Font.Bold
            }
            IconBtn {
                visible: Notifs.list.length > 0 || Notifs.earlier.length > 0
                icon: "clear_all"
                size: 32
                onClicked: Notifs.clear()
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.topMargin: 6
            Layout.bottomMargin: 10
            visible: Notifs.list.length === 0 && Notifs.earlier.length === 0
            horizontalAlignment: Text.AlignHCenter
            text: Lang.t("All quiet")
            opacity: root.shown(6.8)
            color: Theme.inkMuted
        }

        ListView {
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 280)
            visible: count > 0
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            model: KeyedModel { keys: root.noteRows.map(r => r.kind + ":" + r.n.id) }
            add: Transition {
                ParallelAnimation {
                    Spring { property: "x"; from: 60; to: 0; duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve }
                    Fade { property: "opacity"; from: 0; to: 1 }
                }
            }
            remove: Transition {
                ParallelAnimation {
                    Spring { property: "x"; to: 140; duration: Motion.spatialFast }
                    Fade { property: "opacity"; to: 0 }
                }
            }
            displaced: Transition { Spring { properties: "y"; duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }
            delegate: Item {
                id: noteRow
                required property string key
                required property int index
                // Kept while the row slides out after its notification left.
                property var modelData: ({ kind: "", n: null, app: "", count: 0, all: [] })
                readonly property var current: root.noteByKey[key] ?? null
                onCurrentChanged: if (current) modelData = current
                Component.onCompleted: if (current) modelData = current
                readonly property real arrived: root.shown(6.8 + Math.min(index, 3) * 0.3)
                width: ListView.view.width
                height: modelData.kind === "card" ? card.implicitHeight : 34
                opacity: arrived
                transform: Translate { y: (1 - noteRow.arrived) * 22 }

                NotificationCard {
                    id: card
                    visible: noteRow.modelData.kind === "card" && !!noteRow.modelData.n
                    width: parent.width
                    notification: noteRow.modelData.n
                    onDismissed: if (noteRow.modelData.n) noteRow.modelData.n.dismiss()
                }
                // "4 more from Discord": opens the group.
                Pressable {
                    visible: noteRow.modelData.kind === "more"
                    anchors.fill: parent
                    color: Theme.surfaceContainer
                    restRadius: Theme.cornerL
                    onClicked: root.unfolded = root.unfolded.concat([noteRow.modelData.app])
                    Label {
                        anchors.left: parent.left
                        anchors.leftMargin: 16
                        anchors.right: chevron.left
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: noteRow.modelData.kind === "more" ? Lang.t("%1 more from %2", noteRow.modelData.count, noteRow.modelData.app || Lang.t("this app")) : ""
                        font.pixelSize: Theme.textLabel
                        font.weight: Font.DemiBold
                        color: Theme.inkMuted
                    }
                    MIcon { id: chevron; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; icon: "expand_more"; size: 20; color: Theme.inkMuted }
                }
                // An opened group: its name, fold it again, or clear all of it.
                Item {
                    visible: noteRow.modelData.kind === "head"
                    anchors.fill: parent
                    Label {
                        anchors.left: parent.left
                        anchors.leftMargin: 6
                        anchors.right: fold.left
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: noteRow.modelData.kind === "head" ? (noteRow.modelData.app || Lang.t("Notifications")) + "  ·  " + noteRow.modelData.count : ""
                        font.pixelSize: Theme.textLabel
                        font.weight: Font.Bold
                        color: Theme.primary
                    }
                    IconBtn {
                        id: fold
                        anchors.right: sweep.left
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "expand_less"
                        size: 30
                        onClicked: root.unfolded = root.unfolded.filter(a => a !== noteRow.modelData.app)
                    }
                    IconBtn {
                        id: sweep
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "clear_all"
                        size: 30
                        onClicked: { for (const n of noteRow.modelData.all.slice()) n.dismiss() }
                    }
                }
            }
        }

        Label {
            visible: Notifs.earlier.length > 0
            Layout.topMargin: 2
            leftPadding: 4
            text: Lang.t("Earlier")
            font.pixelSize: Theme.textLabel
            font.weight: Font.Bold
            color: Theme.inkMuted
        }
        ListView {
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 190)
            visible: count > 0
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            model: KeyedModel { keys: Notifs.earlier.map(e => e.key) }
            add: Transition { Fade { property: "opacity"; from: 0; to: 1 } }
            remove: Transition {
                ParallelAnimation {
                    Spring { property: "x"; to: 140; duration: Motion.spatialFast }
                    Fade { property: "opacity"; to: 0 }
                }
            }
            displaced: Transition { Spring { properties: "y"; duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }
            delegate: Rectangle {
                id: old
                required property string key
                property var modelData: ({ key: "", app: "", title: "", text: "", time: 0, icon: "" })
                readonly property var current: root.earlierByKey[key] ?? null
                onCurrentChanged: if (current) modelData = current
                Component.onCompleted: if (current) modelData = current
                // The same symbol the card had: Voidline's own, the app's, or its first letter.
                readonly property string iconName: {
                    if (modelData.icon) return modelData.icon
                    const app = Apps.forAppId(modelData.app)
                    return app && app.icon ? app.icon : ""
                }
                opacity: root.shown(7)
                width: ListView.view.width
                height: 52
                radius: Theme.cornerL
                color: Theme.surfaceContainer
                Rectangle {
                    id: badge
                    x: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    radius: Theme.cornerM
                    color: Theme.primaryContainer
                    MIcon {
                        anchors.centerIn: parent
                        visible: old.iconName.startsWith("voidline-") || old.iconName.length === 0
                        icon: old.iconName.startsWith("voidline-") ? old.iconName.slice(9) : "notifications"
                        filled: true
                        size: 18
                        color: Theme.inkOnPrimaryContainer
                    }
                    AppIcon {
                        anchors.centerIn: parent
                        visible: !old.iconName.startsWith("voidline-") && old.iconName.length > 0
                        size: 20
                        icon: old.iconName
                        name: old.modelData.app || old.modelData.title
                    }
                }
                Column {
                    anchors.left: badge.right
                    anchors.leftMargin: 12
                    anchors.right: gone.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: parent.verticalCenter
                    Label {
                        width: parent.width
                        elide: Text.ElideRight
                        text: old.modelData.title || old.modelData.app
                        font.weight: Font.DemiBold
                        font.pixelSize: Theme.textLabel + 1
                    }
                    Label {
                        width: parent.width
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        text: Lang.date(new Date(old.modelData.time), "ddd HH:mm") + (old.modelData.text ? "  ·  " + old.modelData.text.replace(/\s+/g, " ") : "")
                        font.pixelSize: Theme.textLabelS
                        color: Theme.inkMuted
                    }
                }
                IconBtn {
                    id: gone
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "close"
                    size: 28
                    onClicked: Notifs.forget(old.modelData.key)
                }
            }
        }
    }
}
