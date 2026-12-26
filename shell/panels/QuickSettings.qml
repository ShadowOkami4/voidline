import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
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
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: root.open }
    // Ink on the panel: the bar's when it is attached to it.
    readonly property color ink: attached ? M3.Md.barPal.ink : M3.Md.surfaceInk
    readonly property color inkVar: attached ? M3.Md.barPal.inkVar : M3.Md.surfaceVariantInk
    // Which row is folded out of the header: "power", "mode", "phone" or "".
    property string fold: ""
    property string person: Quickshell.env("USER") || ""
    property string picture: ""
    // Full name and picture, read each time the panel opens (they rarely change).
    Process {
        id: who
        command: ["sh", "-c", `
n=$(getent passwd "$USER" | cut -d: -f5 | cut -d, -f1)
echo "name=\${n:-$USER}"
for p in "$HOME/.face" "/var/lib/AccountsService/icons/$USER"; do [ -s "$p" ] && { echo "picture=$p"; break; }; done
true`]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    if (line.startsWith("name=")) root.person = line.slice(5)
                    else if (line.startsWith("picture=")) root.picture = line.slice(8)
                }
            }
        }
    }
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
        list.push({ text: Lang.t("Game mode"), icon: "sports_esports", on: GamingMode.policy === "always", act: () => GamingMode.choose(GamingMode.policy === "always" ? "off" : "always") })
        list.push({ text: Lang.t("Colour picker"), icon: "colorize", on: false, act: () => { Shell.close(); Capture.pickColour() } })
        // The screen reader is in Settings > Accessibility: two rows of tiles at most.
        list.push({ text: Lang.t("Keyboard"), icon: "keyboard", on: Config.onScreenKeyboard, act: () => Access.toggleKeyboard() })
        if (Vpn.available)
            list.push({ text: "VPN", sub: Vpn.busy ? Lang.t("Connecting…") : "", icon: Vpn.active ? "vpn_lock" : "vpn_key_off", on: !!Vpn.active, act: () => Vpn.toggle() })
        return list
    }
    // "" is the normal view; "wifi" and "bluetooth" are the mini menus.
    property string view: ""
    Connections {
        target: Network
        function onHasWifiChanged() { if (!Network.hasWifi && root.view === "wifi") root.view = "" }
    }

    onOpenChanged: { armed = ""; view = ""; fold = ""; unfolded = []; displayOpen = false; audioOpen = false; if (open) { Sys.once(); who.running = true }; Vpn.watching = open }
    Behavior on panelHeight { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }

    // ---- sound: the output in use, the others, the microphone, each app ------------
    // Folds out under the volume slider, like the screen's below; one at a time.
    property bool audioOpen: false
    onAudioOpenChanged: { if (audioOpen) displayOpen = false; Qt.callLater(retrackApps) }
    // App streams are bound only while the menu is open, and changed after a
    // PipeWire event, never inside it (see Audio.retrack).
    property var trackedApps: []
    function retrackApps() {
        const want = audioOpen ? Audio.playing : []
        if (want.length !== trackedApps.length || want.some((n, i) => n !== trackedApps[i])) trackedApps = want
    }
    Connections { target: Audio; function onPlayingChanged() { Qt.callLater(root.retrackApps) } }
    PwObjectTracker { objects: root.trackedApps }

    // ---- the screen this panel is on, and its brightness ------------------------
    property bool displayOpen: false
    onDisplayOpenChanged: if (displayOpen) audioOpen = false
    readonly property string here: Compositor.focusedOutput || (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    readonly property var hereOutput: Compositor.outputs.find(o => o.name === here) ?? null
    readonly property bool builtIn: /^(eDP|LVDS|DSI)/i.test(here)
    // A monitor on a cable whose connector is this screen.
    readonly property var hereExt: Brightness.externals.find(e => e.connector === here)
        ?? (!Brightness.available && Brightness.externals.length === 1 && Quickshell.screens.length === 1 ? Brightness.externals[0] : null)
    readonly property bool hereInternal: Brightness.available && !hereExt && (builtIn || Quickshell.screens.length === 1)
    readonly property bool hereCan: hereInternal || !!hereExt
    readonly property real hereLevel: hereInternal ? Brightness.value : (hereExt ? Brightness.levelOf(hereExt.bus) : 0)
    readonly property string hereLabel: hereExt && hereExt.name ? hereExt.name : (hereInternal ? Lang.t("Built-in screen") : here)
    function setHere(v) { if (hereInternal) Brightness.set(v); else if (hereExt) Brightness.setExternal(hereExt.bus, v) }
    // "2560 × 1440 · 165 Hz · 100 %"
    readonly property string hereDetails: {
        const o = hereOutput
        const bits = [here]
        const m = o && o.mode ? o.mode.match(/^(\d+)x(\d+)@([\d.]+)/) : null
        if (m) bits.push(m[1] + " × " + m[2], Math.round(Number(m[3])) + " Hz")
        if (o && o.scale) bits.push(Lang.t("Scale %1").arg(Math.round(o.scale * 100) + " %"))
        return bits.join("  ·  ")
    }
    readonly property var otherScreens: {
        const out = []
        if (Brightness.available && !hereInternal) out.push({ bus: -1, label: Lang.t("Built-in screen"), level: Brightness.value })
        for (const e of Brightness.externals)
            if (!hereExt || e.bus !== hereExt.bus) out.push({ bus: e.bus, label: e.name || e.connector, level: Brightness.levelOf(e.bus) })
        return out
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

        // ---- head: the time, the day; settings, lock and power ---------------------
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 10
            opacity: root.shown(0)
            transform: Translate { y: (1 - root.shown(0)) * 22 }
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 64
                spacing: 4
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    spacing: 0
                    M3.Txt { role: "headlineLarge"; emphasized: true; text: Qt.formatTime(clock.date, Config.clock24h === false ? "h:mm AP" : "HH:mm"); color: root.ink }
                    M3.Txt { role: "labelLarge"; text: Lang.date(clock.date, Lang.t("dddd, d MMMM")); color: root.inkVar }
                }
                Item { Layout.fillWidth: true }
                M3.IconButton { icon: "settings"; variant: "tonal"; tip: Lang.t("Settings"); onClicked: Shell.openSettings() }
                M3.IconButton { icon: "lock"; variant: "tonal"; tip: Lang.t("Lock"); onClicked: Shell.lock() }
                M3.IconButton {
                    icon: root.fold === "power" ? "close" : "power_settings_new"
                    variant: "filled"
                    restRadius: M3.Md.cornerM
                    tip: Lang.t("Power options")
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
                    M3.Interactive {
                        id: pw
                        required property var modelData
                        readonly property bool hot: root.armed === modelData.id
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 64
                        restRadius: hot ? M3.Md.cornerM : M3.Md.cornerL
                        pressedRadius: M3.Md.cornerS
                        color: hot ? M3.Md.errorContainer : root.chip
                        ink: hot ? M3.Md.errorContainerInk : root.ink
                        Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                        onClicked: root.power(modelData.id)
                        Accessible.name: hot ? Lang.t("Click again: %1", modelData.text) : modelData.text
                        Column {
                            anchors.centerIn: parent
                            spacing: 3
                            M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: pw.hot ? "check" : pw.modelData.icon; size: 20; filled: pw.hot; color: pw.ink }
                            M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; emphasized: true; text: pw.hot ? Lang.t("Sure?") : pw.modelData.text; color: pw.ink }
                        }
                    }
                }
            }
        }

        // ---- connections: two cards like on the home page ---------------------------
        // The switch turns it on and off; the card opens its list.
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { k: "wifi", lobes: 8, step: 1.0 },
                    { k: "bluetooth", lobes: 5, step: 1.25 }
                ]
                M3.Interactive {
                    id: ct
                    required property var modelData
                    readonly property bool wifi: modelData.k === "wifi"
                    readonly property bool isOn: wifi ? (Network.hasWifi && Network.type !== "ethernet" ? Network.wifiEnabled : Network.connected) : Bt.on
                    readonly property bool usable: wifi ? Network.available : Bt.available
                    readonly property string glyph: wifi ? Network.icon : (Bt.on ? (Bt.connected.length > 0 ? "bluetooth_connected" : "bluetooth") : "bluetooth_disabled")
                    readonly property string title: wifi ? (!Network.hasWifi ? Lang.t("Network") : Network.type === "ethernet" ? "Ethernet" : Lang.t("Wi-Fi")) : "Bluetooth"
                    readonly property string state: wifi ? Network.label
                        : Bt.message ? Bt.message : !Bt.available ? Lang.t("Unavailable") : (Bt.switching ? Lang.t("Switching on…")
                        : (!Bt.on ? Lang.t("Off") : (Bt.connected.length > 0 ? (Bt.audioMissing(Bt.connected[0]) ? Lang.t("%1 · no audio", Bt.connected[0].name) : Bt.connected[0].name) : Lang.t("On"))))
                    readonly property bool hasList: wifi ? Network.available && Network.hasWifi : Bt.available
                    function flip() {
                        if (wifi) { if (Network.hasWifi && Network.type !== "ethernet") Network.setWifi(!Network.wifiEnabled); else Shell.openSettings("network") }
                        else Bt.setOn(!Bt.on)
                    }
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 112
                    restRadius: M3.Md.cornerXL; pressedRadius: M3.Md.cornerL
                    color: isOn ? M3.Md.primaryContainer : M3.Md.surfaceContainerHigh
                    ink: isOn ? M3.Md.primaryContainerInk : M3.Md.surfaceInk
                    opacity: (usable ? 1 : 0.5) * root.shown(modelData.step)
                    transform: Translate { y: (1 - root.shown(ct.modelData.step)) * 22 }
                    Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                    Accessible.name: title + ", " + state
                    onClicked: hasList ? root.view = modelData.k : flip()
                    Blob {
                        x: 14; y: 14; size: 44; lobes: ct.modelData.lobes
                        fill: ct.isOn ? M3.Md.primary : M3.Md.surfaceContainerHighest
                        M3.Icon { anchors.centerIn: parent; name: ct.glyph; size: 22; filled: true; color: ct.isOn ? M3.Md.primaryInk : M3.Md.surfaceVariantInk }
                    }
                    M3.Switch {
                        anchors { right: parent.right; top: parent.top; margins: 14 }
                        enabled: ct.usable
                        checked: ct.isOn
                        onToggled: ct.flip()
                    }
                    Column {
                        x: 16; anchors { bottom: parent.bottom; bottomMargin: 14 } width: parent.width - 32
                        M3.Txt { width: parent.width; role: "titleSmall"; emphasized: true; text: ct.title; elide: Text.ElideRight; color: ct.ink }
                        M3.Txt { width: parent.width; role: "bodySmall"; text: ct.state; elide: Text.ElideRight; color: ct.ink; opacity: 0.8 }
                    }
                }
            }
        }

        // ---- toggles: round when off, squared off and filled when on ----------------
        // Four equal columns, sized from the panel so every row lines up.
        GridLayout {
            id: toggleGrid
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 8
            rowSpacing: 10
            readonly property real cell: Math.floor((column.width - 3 * columnSpacing) / 4)
            Repeater {
                model: root.toggles
                Column {
                    id: tg
                    required property var modelData
                    required property int index
                    readonly property real step: 1.6 + index * 0.22
                    Layout.preferredWidth: toggleGrid.cell
                    spacing: 6
                    opacity: root.shown(step)
                    transform: Translate { y: (1 - root.shown(tg.step)) * 22 }
                    M3.Interactive {
                        width: toggleGrid.cell; height: 56
                        restRadius: tg.modelData.on ? M3.Md.cornerL : 28; pressedRadius: M3.Md.cornerM
                        color: tg.modelData.on ? M3.Md.primary : root.chip
                        ink: tg.modelData.on ? M3.Md.primaryInk : root.ink
                        Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                        Accessible.role: Accessible.CheckBox
                        Accessible.checked: tg.modelData.on
                        Accessible.name: tg.modelData.text + ", " + (tg.modelData.sub || (tg.modelData.on ? Lang.t("On") : Lang.t("Off")))
                        onClicked: tg.modelData.act()
                        M3.Icon { anchors.centerIn: parent; size: 24; filled: tg.modelData.on; name: tg.modelData.icon
                            color: tg.modelData.on ? M3.Md.primaryInk : root.ink }
                    }
                    M3.Txt {
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        role: "labelMedium"
                        emphasized: tg.modelData.on
                        text: tg.modelData.sub || tg.modelData.text
                        elide: Text.ElideRight
                        color: tg.modelData.on ? root.ink : root.inkVar
                    }
                }
            }
        }

        // ---- sliders: sound, and the brightness of the screen this panel is on ----
        // Each row: a label with the value, then a tonal round button (mute,
        // or the screen's quick settings) and the expressive slider. The
        // display button folds out the other screens, night light and the
        // way to the display page.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: sliders.implicitHeight + 24
            radius: M3.Md.cornerXL
            color: root.attached ? M3.Md.alpha(root.chip, 0.6) : M3.Md.surfaceContainer
            opacity: root.shown(2.8)
            transform: Translate { y: (1 - root.shown(2.8)) * 22 }
            clip: true
            Behavior on implicitHeight { NumberAnimation { duration: Motion.effects; easing.type: Easing.OutCubic } }
            ColumnLayout {
                id: sliders
                x: 14; y: 12; width: parent.width - 28
                spacing: 6

                QuickSlider {
                    ink: root.ink; inkVar: root.inkVar
                    Layout.fillWidth: true
                    dim: !Audio.available
                    label: Audio.available ? (Audio.sink?.description || Lang.t("Volume")) : Lang.t("No audio output")
                    amount: !Audio.available ? "" : Audio.muted ? Lang.t("Muted") : Math.round(Audio.volume * 100) + " %"
                    icon: Audio.icon
                    alert: Audio.muted
                    tip: Audio.muted ? Lang.t("Unmute") : Lang.t("Mute")
                    value: Audio.volume
                    onPress: Audio.toggleMute()
                    onMoved: v => Audio.setVolume(v)
                    // The sound's quick settings, on the right of the slider.
                    trail: M3.IconButton {
                        icon: root.audioOpen ? "expand_less" : "tune"
                        selected: root.audioOpen
                        variant: root.audioOpen ? "standard" : "outlined"
                        tip: Lang.t("Sound")
                        onClicked: root.audioOpen = !root.audioOpen
                    }
                }

                // ---- quick sound settings, folded out by the button above ----
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    Layout.bottomMargin: 6
                    visible: root.audioOpen
                    spacing: 6
                    Rectangle { Layout.fillWidth: true; Layout.bottomMargin: 4; implicitHeight: 1; color: M3.Md.outlineVariant; opacity: 0.6 }
                    // The outputs: the one in use first, a tap uses another.
                    Repeater {
                        model: Audio.outputs.slice().sort((a, b) => (b === Audio.sink) - (a === Audio.sink))
                        M3.Interactive {
                            id: outRow
                            required property var modelData
                            readonly property bool on: modelData === Audio.sink
                            Layout.fillWidth: true
                            implicitHeight: 52
                            restRadius: M3.Md.cornerL; pressedRadius: M3.Md.cornerM
                            color: on ? M3.Md.secondaryContainer : "transparent"
                            ink: on ? M3.Md.secondaryContainerInk : root.ink
                            Accessible.name: Audio.deviceName(modelData)
                            onClicked: Audio.useOutput(modelData)
                            RowLayout {
                                anchors { fill: parent; leftMargin: 6; rightMargin: 12 }
                                spacing: 12
                                Rectangle {
                                    implicitWidth: 40; implicitHeight: 40; radius: outRow.on ? M3.Md.cornerM : 20
                                    color: outRow.on ? M3.Md.alpha(M3.Md.secondaryContainerInk, 0.12) : M3.Md.alpha(root.ink, 0.08)
                                    M3.Icon { anchors.centerIn: parent; name: Audio.deviceIcon(outRow.modelData); size: 22; filled: outRow.on
                                        color: outRow.on ? M3.Md.secondaryContainerInk : root.inkVar }
                                }
                                M3.Txt { Layout.fillWidth: true; role: "titleSmall"; emphasized: outRow.on; elide: Text.ElideRight
                                    color: outRow.ink; text: Audio.deviceName(outRow.modelData) }
                                M3.Icon { visible: outRow.on; name: "check"; size: 20; color: M3.Md.secondaryContainerInk }
                            }
                        }
                    }
                    // The microphone: a tap on its icon mutes it.
                    QuickSlider {
                        ink: root.ink; inkVar: root.inkVar
                        Layout.fillWidth: true
                        Layout.topMargin: 2
                        visible: Audio.hasMic
                        compact: true
                        label: Lang.t("Microphone") + " · " + Audio.deviceName(Audio.source)
                        amount: Audio.micMuted ? Lang.t("Muted") : Math.round(Audio.micVolume * 100) + " %"
                        icon: Audio.micMuted ? "mic_off" : "mic"
                        alert: Audio.micMuted
                        tip: Audio.micMuted ? Lang.t("Unmute") : Lang.t("Mute")
                        value: Audio.micVolume
                        onPress: Audio.toggleMic()
                        onMoved: v => Audio.setMicVolume(v)
                    }
                    // Each app that plays, with its own volume.
                    Repeater {
                        model: root.trackedApps
                        QuickSlider {
                            ink: root.ink; inkVar: root.inkVar
                            required property var modelData
                            readonly property bool ok: !!modelData.audio
                            Layout.fillWidth: true
                            compact: true
                            label: Audio.appName(modelData)
                            amount: ok ? (modelData.audio.muted ? Lang.t("Muted") : Math.round(modelData.audio.volume * 100) + " %") : ""
                            icon: ok && modelData.audio.muted ? "volume_off" : "graphic_eq"
                            alert: ok && modelData.audio.muted
                            tip: Audio.appName(modelData)
                            value: ok ? modelData.audio.volume : 0
                            onPress: if (ok) modelData.audio.muted = !modelData.audio.muted
                            onMoved: v => { if (ok) { modelData.audio.muted = false; modelData.audio.volume = v } }
                        }
                    }
                    M3.Button {
                        Layout.alignment: Qt.AlignRight
                        Layout.topMargin: 2
                        variant: "tonal"
                        text: Lang.t("Settings")
                        icon: "open_in_new"
                        onClicked: Shell.openSettings("sound")
                    }
                }
                QuickSlider {
                    ink: root.ink; inkVar: root.inkVar
                    Layout.fillWidth: true
                    dim: !root.hereCan
                    label: root.hereCan ? Lang.t("Brightness") + " · " + root.hereLabel : Lang.t("%1 has no brightness control").arg(root.hereLabel)
                    amount: root.hereCan ? Math.round(root.hereLevel * 100) + " %" : ""
                    icon: "light_mode"
                    tip: Lang.t("Brightness")
                    value: root.hereLevel
                    onMoved: v => root.setHere(v)
                    // The screen's quick settings, on the right of the slider.
                    trail: M3.IconButton {
                        icon: root.displayOpen ? "expand_less" : "display_settings"
                        selected: root.displayOpen
                        variant: root.displayOpen ? "standard" : "outlined"
                        tip: Lang.t("Display")
                        onClicked: root.displayOpen = !root.displayOpen
                    }
                }

                // ---- quick display settings, folded out by the button above ----
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    visible: root.displayOpen
                    spacing: 6
                    Rectangle { Layout.fillWidth: true; Layout.bottomMargin: 4; implicitHeight: 1; color: M3.Md.outlineVariant; opacity: 0.6 }
                    // This screen: name, mode and scale.
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Rectangle {
                            implicitWidth: 40; implicitHeight: 40; radius: M3.Md.cornerM
                            color: M3.Md.secondaryContainer
                            M3.Icon { anchors.centerIn: parent; name: "monitor"; size: 22; filled: true; color: M3.Md.secondaryContainerInk }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            M3.Txt { Layout.fillWidth: true; role: "titleSmall"; emphasized: true; elide: Text.ElideRight; color: root.ink
                                text: root.hereOutput && root.hereOutput.description ? root.hereOutput.description : root.hereLabel }
                            M3.Txt { Layout.fillWidth: true; role: "bodySmall"; elide: Text.ElideRight; color: root.inkVar; text: root.hereDetails }
                        }
                        M3.Button {
                            variant: "tonal"
                            text: Lang.t("Settings")
                            icon: "open_in_new"
                            onClicked: Shell.openSettings("display")
                        }
                    }
                    // Night light, with how warm.
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 4
                        visible: Appearance.nightAvailable
                        spacing: 12
                        Rectangle {
                            implicitWidth: 40; implicitHeight: 40; radius: 20
                            color: Config.nightLight ? M3.Md.tertiaryContainer : M3.Md.alpha(root.ink, 0.08)
                            M3.Icon { anchors.centerIn: parent; name: "nightlight"; size: 22; filled: Config.nightLight
                                color: Config.nightLight ? M3.Md.tertiaryContainerInk : root.inkVar }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            M3.Txt { role: "titleSmall"; emphasized: true; color: root.ink; text: Lang.t("Night light") }
                            M3.Txt { Layout.fillWidth: true; role: "bodySmall"; elide: Text.ElideRight; color: root.inkVar
                                text: Config.nightLight ? Config.nightLightTemp + " K" : Lang.t("Off") }
                        }
                        M3.Switch { checked: Config.nightLight; onToggled: Config.nightLight = !Config.nightLight }
                    }
                    M3.Segmented {
                        Layout.fillWidth: true
                        visible: Appearance.nightAvailable && Config.nightLight
                        fill: true
                        options: [
                            { id: "5000", label: Lang.t("Slightly warm") },
                            { id: "4000", label: Lang.t("Warm") },
                            { id: "3200", label: Lang.t("Very warm") }
                        ]
                        value: String(Config.nightLightTemp)
                        onPicked: id => Config.nightLightTemp = Number(id)
                    }
                    // The other screens, one compact slider each.
                    Repeater {
                        model: root.otherScreens
                        QuickSlider {
                    ink: root.ink; inkVar: root.inkVar
                            required property var modelData
                            Layout.fillWidth: true
                            Layout.topMargin: 2
                            label: Lang.t("Brightness") + " · " + modelData.label
                            amount: Math.round(modelData.level * 100) + " %"
                            icon: "monitor"
                            tip: modelData.label
                            compact: true
                            value: modelData.level
                            onMoved: v => modelData.bus < 0 ? Brightness.set(v) : Brightness.setExternal(modelData.bus, v)
                        }
                    }
                }
            }
        }

        // ---- capture: a split button, picture on the left, video on the right -------
        RowLayout {
            Layout.fillWidth: true
            spacing: 2
            opacity: root.shown(3.4)
            transform: Translate { y: (1 - root.shown(3.4)) * 22 }
            M3.Button {
                Layout.fillWidth: true
                Layout.preferredWidth: (column.width - 2) / 2 - 28
                variant: "tonal"; size: "medium"
                icon: "screenshot_region"; text: Lang.t("Screenshot")
                restRadius: 28; topRightRadius: 6; bottomRightRadius: 6
                enabled: !Capture.recording
                opacity: Capture.recording ? 0.5 : 1
                Accessible.name: Lang.t("Screenshot of an area")
                onClicked: Capture.shoot("region")
            }
            M3.Button {
                Layout.fillWidth: true
                Layout.preferredWidth: (column.width - 2) / 2 + 28
                variant: "filled"; size: "medium"
                icon: Capture.recording ? "stop" : "radio_button_checked"
                text: Capture.recording ? root.recText : Lang.t("Record")
                color: Capture.recording ? M3.Md.error : M3.Md.primary
                content: Capture.recording ? M3.Md.errorInk : M3.Md.primaryInk
                restRadius: 28; topLeftRadius: 6; bottomLeftRadius: 6
                Accessible.name: Capture.recording ? Lang.t("Stop recording") + ", " + root.recText : Lang.t("Record the screen")
                onClicked: Capture.toggleRecording()
            }
        }

        // ---- notifications: titled like every settings list ------------------------
        Item {
            Layout.fillWidth: true
            Layout.topMargin: 4
            implicitHeight: 32
            opacity: root.shown(6.2)
            transform: Translate { y: (1 - root.shown(6.2)) * 22 }
            M3.Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: Lang.t("Notifications"); color: M3.Md.primary }
            M3.Button {
                visible: Notifs.list.length > 0 || Notifs.earlier.length > 0
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                variant: "text"; text: Lang.t("Clear all")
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
            id: notificationsList
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 280)
            visible: count > 0
            clip: true
            spacing: 6
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { view: notificationsList }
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
                    onDismissed: if (noteRow.modelData.n?.tracked) noteRow.modelData.n.dismiss()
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
                        text: noteRow.modelData.kind === "more" ? Lang.t("%1 more from %2", noteRow.modelData.count, Notifs.appTitle({ appName: noteRow.modelData.app }) || Lang.t("this app")) : ""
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
            id: historyList
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, 190)
            visible: count > 0
            clip: true
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { view: historyList }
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
