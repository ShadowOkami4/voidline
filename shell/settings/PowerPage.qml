import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Power (Starlight). Top: the battery (or mains power) as a large card
// beside the power mode. Middle: one timeline for "when left alone" —
// screen off, lock, sleep — whose markers move as the steps are set.
// Bottom: lid and power button, battery care, and the session buttons.
// A UPS gets its own card and is never called a battery.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860

    // ---- what this computer has ----
    // Plain properties, so tests/page-shot.sh can show a laptop on a desktop.
    property bool laptop: Battery.available
    // PC: live readings while the page is shown.
    property bool counted: false
    readonly property bool pcLive: !laptop && visible
    function count() { if (pcLive !== counted) { PcPower.users += pcLive ? 1 : -1; counted = pcLive } }
    onPcLiveChanged: count()
    Component.onCompleted: count()
    Component.onDestruction: if (counted) PcPower.users -= 1
    readonly property var gpuWatt: PcPower.gpu && typeof PcPower.gpu.w === "number" ? PcPower.gpu.w : null
    property var battery: Battery.available ? {
        percent: Battery.percent,
        charging: Battery.charging,
        full: UPower.displayDevice.state === UPowerDeviceState.FullyCharged,
        toFull: UPower.displayDevice.timeToFull,
        toEmpty: UPower.displayDevice.timeToEmpty,
        health: UPower.displayDevice.healthSupported ? Math.round(UPower.displayDevice.healthPercentage) : -1,
        rate: Math.abs(UPower.displayDevice.changeRate),
        energy: UPower.displayDevice.energy,
        capacity: UPower.displayDevice.energyCapacity
    } : null
    property var ups: {
        const d = UPower.devices.values.find(x => x.type === UPowerDeviceType.Ups && x.isPresent)
        return d ? { model: d.model || "", percent: Math.round(d.percentage * 100), onBattery: d.state === UPowerDeviceState.Discharging,
            toEmpty: d.timeToEmpty } : null
    }
    property bool profilesReady: false
    property bool hasLid: false
    Process {
        running: true
        command: ["sh", "-c", `
busctl --system --no-pager list 2>/dev/null | grep -qE '^(net[.]hadess[.]PowerProfiles|org[.]freedesktop[.]UPower[.]PowerProfiles) ' && echo profiles
busctl --system get-property org.freedesktop.UPower /org/freedesktop/UPower org.freedesktop.UPower LidIsPresent 2>/dev/null | grep -q true && echo lid
for p in HandleLidSwitch HandlePowerKey; do busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager $p 2>/dev/null | sed 's/^s "\\(.*\\)"$/'"$p"'=\\1/'; done`]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    const p = line.split("=")
                    if (line === "profiles") page.profilesReady = true
                    else if (line === "lid") page.hasLid = true
                    else if (p[0] === "HandleLidSwitch") page.lid = p[1]
                    else if (p[0] === "HandlePowerKey") page.button = p[1]
                }
            }
        }
    }
    function duration(seconds) {
        if (!seconds || seconds <= 0) return ""
        const h = Math.floor(seconds / 3600), m = Math.round((seconds % 3600) / 60)
        return h > 0 ? Lang.t("%1 h %2 min", h, m) : Lang.t("%1 min", m)
    }
    function after(minutes) { return minutes <= 0 ? Lang.t("Never") : (minutes >= 60 ? Lang.t("1 hour") : minutes + " min") }
    readonly property bool low: !!battery && battery.percent <= 15 && !battery.charging

    // ---- lid and power button (system-wide, systemd-logind) ----
    property string lid: ""
    property string button: ""
    property string buttonsNote: ""
    function setButtons(lidValue, buttonValue) {
        const ok = ["suspend", "lock", "ignore", "poweroff", "hibernate"]
        if (!ok.includes(lidValue) || !ok.includes(buttonValue)) return
        buttonsNote = ""
        buttonsWrite.command = ["pkexec", "sh", "-c",
            "mkdir -p /etc/systemd/logind.conf.d && printf '# Written by Voidline Settings\\n[Login]\\nHandleLidSwitch=%s\\nHandleLidSwitchExternalPower=%s\\nHandlePowerKey=%s\\n' \"$1\" \"$1\" \"$2\" > /etc/systemd/logind.conf.d/50-voidline.conf && systemctl kill -s HUP systemd-logind",
            "sh", lidValue, buttonValue]
        buttonsWrite.running = true
    }
    Process {
        id: buttonsWrite
        onExited: code => { page.buttonsNote = code === 0 ? "" : Lang.t("Not changed. It needs your password."); buttonsRead.running = true }
    }
    Process {
        id: buttonsRead
        command: ["sh", "-c", "for p in HandleLidSwitch HandlePowerKey; do busctl get-property org.freedesktop.login1 /org/freedesktop/login1 org.freedesktop.login1.Manager $p 2>/dev/null | sed 's/^s \"\\(.*\\)\"$/'\"$p\"'=\\1/'; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    const p = line.split("=")
                    if (p[0] === "HandleLidSwitch") page.lid = p[1]
                    else if (p[0] === "HandlePowerKey") page.button = p[1]
                }
            }
        }
    }

    // ---- session: the ones that end it ask for a second click ----
    property string armed: ""
    Timer { id: disarm; interval: 3000; onTriggered: page.armed = "" }
    function power(action) {
        if (action === "lock") { Shell.lock(); return }
        if (armed !== action) { armed = action; disarm.restart(); return }
        armed = ""
        if (action === "logout") Compositor.quit()
        else Quickshell.execDetached(["systemctl", action])
    }

    // ---- 1. battery or mains | power mode ----
    Grid {
        id: top
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        spacing: 16
        readonly property real colW: page.wide ? (width - spacing) / 2 : width

        M3.Card {
            id: bat
            width: top.colW
            height: 248
            variant: page.low ? "tertiary" : "primary"
            radius: M3.Md.cornerXXL
            Column {
                x: 28; y: 24
                width: parent.width - 56
                spacing: 4
                Row {
                    spacing: 8
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; filled: true; color: bat.ink
                        name: page.laptop ? (page.battery && page.battery.charging ? "battery_charging_full" : "battery_horiz_075") : "desktop_windows" }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; color: bat.ink
                        text: page.laptop ? Lang.t("Battery") : (page.ups ? Lang.t("This PC · on a UPS") : Lang.t("This PC · on mains")) }
                }
                M3.Txt { visible: page.laptop; role: "displayLarge"; emphasized: true; color: bat.ink; text: page.battery ? page.battery.percent + " %" : "" }
                // PC: what the graphics card draws now (or the processor's load without one).
                Row {
                    visible: !page.laptop
                    spacing: 6
                    M3.Txt { id: watt; role: "displayLarge"; emphasized: true; color: bat.ink
                        text: page.gpuWatt !== null ? Math.round(page.gpuWatt) : Math.round(Sys.cpu * 100) }
                    M3.Txt { role: "headlineSmall"; color: bat.ink; anchors.baseline: watt.baseline; text: page.gpuWatt !== null ? "W" : "%" }
                }
                M3.Txt {
                    width: parent.width; role: "bodyMedium"; color: bat.ink; opacity: 0.85
                    wrapMode: page.laptop ? Text.WordWrap : Text.NoWrap
                    elide: Text.ElideRight
                    text: !page.laptop ? (page.gpuWatt !== null
                            ? Lang.t("drawn by the graphics card right now") + (PcPower.gpu.cap > 0 ? " · " + Lang.t("up to %1 W", Math.round(PcPower.gpu.cap)) : "")
                            : Lang.t("processor load right now"))
                        : !page.battery ? ""
                        : page.battery.full ? Lang.t("Fully charged")
                        : page.battery.charging ? (page.duration(page.battery.toFull) ? Lang.t("Charging · full in %1", page.duration(page.battery.toFull)) : Lang.t("Charging"))
                        : (page.duration(page.battery.toEmpty) ? Lang.t("On battery · %1 left", page.duration(page.battery.toEmpty)) : Lang.t("On battery"))
                }
            }
            // Laptop: the battery drawn as an expressive bar (fill, gap, rest, cap).
            Item {
                visible: page.laptop
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 28 }
                height: 40
                readonly property real usable: width - 12
                readonly property real split: usable * (page.battery ? page.battery.percent : 0) / 100
                Rectangle { width: parent.split; height: 40; radius: 14; color: bat.ink
                    Behavior on width { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    M3.Icon { visible: !!page.battery && page.battery.charging; anchors.centerIn: parent; name: "bolt"; filled: true; color: bat.color } }
                Rectangle { x: parent.split + 4; width: Math.max(0, parent.usable - parent.split - 4); height: 40; radius: 14; color: M3.Md.alpha(bat.ink, 0.18) }
                Rectangle { x: parent.usable + 4; y: 12; width: 8; height: 16; radius: 4; color: M3.Md.alpha(bat.ink, 0.18) }
            }
            // PC: three readings as tonal tiles, each with a short history.
            Row {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 20 }
                visible: !page.laptop
                height: 64
                spacing: 8
                Repeater {
                    model: [
                        { label: Lang.t("Processor load"), value: Math.round(Sys.cpu * 100) + " %", hist: PcPower.cpuHistory },
                        { label: Lang.t("Processor"), value: PcPower.cpuHeat > 0 ? PcPower.cpuHeat + " °C" : (Sys.temperature > 0 ? Sys.temperature + " °C" : "–"), hist: [] },
                        { label: Lang.t("Graphics"), value: PcPower.gpu ? Math.round(PcPower.gpu.t) + " °C · " + Math.round(PcPower.gpu.load) + " %" : "–", hist: PcPower.gpuHistory }
                    ]
                    // Clipped, so the history fills the tile's rounded corners
                    // instead of running square past them.
                    ClippingRectangle {
                        id: tile
                        required property var modelData
                        width: (parent.width - 16) / 3
                        height: 64
                        radius: M3.Md.cornerL
                        color: M3.Md.alpha(bat.ink, 0.12)
                        Canvas {   // sparkline
                            anchors.fill: parent
                            readonly property var hist: tile.modelData.hist
                            readonly property color ink: bat.ink
                            onHistChanged: requestPaint()
                            onInkChanged: requestPaint()
                            onPaint: {
                                const c = getContext("2d")
                                c.reset()
                                if (!hist || hist.length < 2) return
                                const w = width, h = height, n = hist.length
                                c.beginPath()
                                c.moveTo(w - (n - 1) * (w / 39), h)
                                for (let i = 0; i < n; i++) c.lineTo(w - (n - 1 - i) * (w / 39), h - 6 - hist[i] * (h - 16))
                                c.lineTo(w, h)
                                c.closePath()
                                c.fillStyle = Qt.rgba(ink.r, ink.g, ink.b, 0.16)
                                c.fill()
                            }
                        }
                        Column {
                            x: 12
                            width: parent.width - 24
                            anchors.verticalCenter: parent.verticalCenter
                            M3.Txt { width: parent.width; elide: Text.ElideRight; role: "labelMedium"; text: tile.modelData.label; color: bat.ink; opacity: 0.8 }
                            M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleMedium"; emphasized: true; text: tile.modelData.value; color: bat.ink }
                        }
                    }
                }
            }
        }

        // Power mode: a connected button group whose chosen button grows.
        Rectangle {
            id: modeCard
            width: top.colW
            height: page.wide ? 248 : modeCol.implicitHeight + 48
            radius: M3.Md.cornerXXL
            color: M3.Md.surfaceContainer
            readonly property var options: PowerProfiles.hasPerformanceProfile
                ? [{ id: PowerProfile.PowerSaver, icon: "eco", label: Lang.t("Power saver") }, { id: PowerProfile.Balanced, icon: "balance", label: Lang.t("Balanced") }, { id: PowerProfile.Performance, icon: "speed", label: Lang.t("Performance") }]
                : [{ id: PowerProfile.PowerSaver, icon: "eco", label: Lang.t("Power saver") }, { id: PowerProfile.Balanced, icon: "balance", label: Lang.t("Balanced") }]
            Column {
                id: modeCol
                x: 24; y: 24
                width: parent.width - 48
                spacing: 16
                Column {
                    id: modeHead
                    width: parent.width
                    M3.Txt { role: "titleMedium"; text: page.profilesReady ? Lang.t("Power mode") : Lang.t("Power modes are not available") }
                    M3.Txt {
                        width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                        text: !page.profilesReady ? Lang.t("Needs power-profiles-daemon (or tuned-ppd) running. Install it and enable the service to switch between saver, balanced and performance.")
                            : PowerProfiles.profile === PowerProfile.PowerSaver ? (page.laptop ? Lang.t("Longer battery life, lower speed.") : Lang.t("Quieter and cooler, lower speed."))
                            : PowerProfiles.profile === PowerProfile.Performance ? Lang.t("Full speed, more heat and fan noise.") : Lang.t("A sensible mix for everyday use.")
                    }
                }
                Row {
                    id: modes
                    visible: page.profilesReady
                    width: parent.width
                    spacing: 4
                    readonly property int n: modeCard.options.length
                    Repeater {
                        model: modeCard.options
                        M3.Interactive {
                            id: mb
                            required property var modelData
                            required property int index
                            readonly property bool on: PowerProfiles.profile === modelData.id
                            readonly property real big: modes.n === 3 ? 0.44 : 0.6
                            width: on ? modes.width * big - 2 : (modes.width * (1 - big)) / (modes.n - 1) - 2
                            height: page.wide ? 248 - 48 - modeHead.height - 16 : 96
                            restRadius: on ? M3.Md.cornerXL : M3.Md.cornerM
                            pressedRadius: M3.Md.cornerS
                            topLeftRadius: index === 0 || on ? restRadius : M3.Md.cornerS
                            bottomLeftRadius: index === 0 || on ? restRadius : M3.Md.cornerS
                            topRightRadius: index === modes.n - 1 || on ? restRadius : M3.Md.cornerS
                            bottomRightRadius: index === modes.n - 1 || on ? restRadius : M3.Md.cornerS
                            color: on ? M3.Md.primary : M3.Md.surfaceContainerHighest
                            ink: on ? M3.Md.primaryInk : M3.Md.surfaceInk
                            Behavior on width { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                            onClicked: PowerProfiles.profile = modelData.id
                            Column {
                                anchors.centerIn: parent
                                spacing: 6
                                M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: mb.modelData.icon; size: 28; filled: mb.on; color: mb.ink }
                                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; emphasized: mb.on; text: mb.modelData.label; color: mb.ink }
                            }
                        }
                    }
                }
            }
        }
    }

    // A UPS is its own device, never "the battery".
    M3.ListItem {
        visible: !!page.ups
        Layout.fillWidth: true
        color: page.ups && page.ups.onBattery ? M3.Md.tertiaryContainer : M3.Md.surfaceContainer
        icon: "battery_charging_full"; accent: 4; lobes: 5
        headline: Lang.t("Uninterruptible power supply") + (page.ups && page.ups.model ? "  ·  " + page.ups.model : "")
        supporting: !page.ups ? "" : page.ups.onBattery
            ? Lang.t("Power cut: running on the UPS.") + (page.duration(page.ups.toEmpty) ? " " + Lang.t("About %1 left.", page.duration(page.ups.toEmpty)) : "")
            : Lang.t("On mains power. The UPS is ready.")
        value: page.ups ? page.ups.percent + " %" : ""
        interactive: false
    }

    // ---- 2. when left alone: one timeline ----
    readonly property var minuteSteps: [0, 2, 5, 10, 15, 30, 60]
    readonly property var idleSteps: [
        { key: "screenOffAfter", icon: "desktop_access_disabled", name: Lang.t("Turn the screen off"), accent: 2, lobes: 4,
          says: m => m > 0 ? Lang.t("After %1. Any key or mouse movement wakes it. Nothing is locked by this alone.", page.after(m)) : Lang.t("Stays on.") },
        { key: "lockAfter", icon: "lock", name: Lang.t("Lock the screen"), accent: 0, lobes: 8,
          says: m => m > 0 ? Lang.t("After %1. Your password is needed to get back in.", page.after(m)) : Lang.t("Only when you ask.") },
        { key: "sleepAfter", icon: "bedtime", name: Lang.t("Go to sleep"), accent: 4, lobes: 5,
          says: m => m > 0 ? Lang.t("After %1. Open apps stay open; the computer uses almost no power.", page.after(m)) : Lang.t("Never on its own.") }
    ]
    readonly property int sleepAt: Config.sleepAfter
    // What the chosen order means, in words.
    readonly property string chainNote: {
        const notes = []
        if (sleepAt > 0 && Config.lockAfter > 0 && Config.lockAfter >= sleepAt)
            notes.push(Config.lockOnSleep ? Lang.t("Sleep comes first, and it locks on the way, so the lock timer never runs.")
                : Lang.t("Sleep comes before the lock timer, and lock before sleep is off: it wakes up unlocked."))
        if (sleepAt > 0 && Config.screenOffAfter >= sleepAt)
            notes.push(Lang.t("Sleep comes first, so the screen-off timer never runs."))
        if (Idle.awake) notes.push(Lang.t("Keep awake is on in quick settings: none of these run until you switch it off."))
        return notes.join(" ")
    }
    readonly property bool anyStep: Config.screenOffAfter > 0 || Config.lockAfter > 0 || Config.sleepAfter > 0

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        M3.Section { Layout.fillWidth: true; title: Lang.t("When left alone") }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: tl.implicitHeight + 48
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainer
            Column {
                id: tl
                x: 24; y: 24
                width: parent.width - 48
                spacing: 20

                // The track: a marker where each step happens.
                Item {
                    id: track
                    width: parent.width
                    height: 92
                    function at(m) { return Math.max(0, page.minuteSteps.indexOf(m)) / (page.minuteSteps.length - 1) * (width - 48) + 24 }
                    readonly property real reach: Math.max(24, ...page.idleSteps.map(s => Config[s.key] > 0 ? at(Config[s.key]) : 24))
                    Rectangle { x: 24; y: 62; width: track.width - 48; height: 8; radius: 4; color: M3.Md.surfaceContainerHighest }
                    Rectangle { x: 24; y: 62; width: track.reach - 24; height: 8; radius: 4; color: M3.Md.primary
                        Behavior on width { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } } }
                    Repeater {
                        model: page.minuteSteps
                        M3.Txt { required property int modelData
                            x: track.at(modelData) - width / 2; y: 76; role: "labelSmall"; color: M3.Md.surfaceVariantInk
                            text: modelData === 0 ? Lang.t("Last input") : page.after(modelData) }
                    }
                    Repeater {
                        model: page.idleSteps
                        Item {
                            id: mk
                            required property var modelData
                            required property int index
                            readonly property int minutes: Config[modelData.key]
                            // Steps on the same minute stack up.
                            readonly property int stack: page.idleSteps.slice(0, index).filter(s => Config[s.key] === minutes).length
                            // After sleep nothing else gets its turn.
                            opacity: modelData.key !== "sleepAfter" && page.sleepAt > 0 && minutes >= page.sleepAt ? 0.4 : 1
                            visible: minutes > 0
                            x: track.at(minutes) - 22 + stack * 14
                            y: 8 - stack * 4
                            width: 44; height: 44
                            z: 3 - index
                            Behavior on x { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                            Blob { anchors.centerIn: parent; size: 44; lobes: mk.modelData.lobes; fill: M3.Md.accent(mk.modelData.accent) }
                            M3.Icon { anchors.centerIn: parent; name: mk.modelData.icon; size: 22; filled: true; color: M3.Md.accentInk(mk.modelData.accent) }
                            Rectangle { x: 21; y: 44; width: 2; height: 10; color: M3.Md.accent(mk.modelData.accent) }
                        }
                    }
                }

                // One row per step: name, what it means, a slider over the same stops.
                Repeater {
                    model: page.idleSteps
                    Row {
                        id: st
                        required property var modelData
                        required property int index
                        width: tl.width
                        spacing: 16
                        Blob { anchors.verticalCenter: parent.verticalCenter; size: 40; lobes: st.modelData.lobes; fill: M3.Md.accent(st.modelData.accent)
                            M3.Icon { anchors.centerIn: parent; name: st.modelData.icon; size: 20; filled: true; color: M3.Md.accentInk(st.modelData.accent) } }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: page.wide ? 260 : 150
                            M3.Txt { role: "bodyLarge"; text: st.modelData.name }
                            M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; text: st.modelData.says(Config[st.modelData.key]) }
                        }
                        M3.Slider {
                            anchors.verticalCenter: parent.verticalCenter
                            width: st.width - 40 - (page.wide ? 260 : 150) - 32
                            trackHeight: 24
                            stops: page.minuteSteps.length
                            step: 1 / (page.minuteSteps.length - 1)
                            value: Math.max(0, page.minuteSteps.indexOf(Config[st.modelData.key])) / (page.minuteSteps.length - 1)
                            labelOf: v => page.after(page.minuteSteps[Math.round(v * (page.minuteSteps.length - 1))])
                            onMoved: v => {
                                const m = page.minuteSteps[Math.round(v * (page.minuteSteps.length - 1))]
                                if (Config[st.modelData.key] !== m) Config[st.modelData.key] = m
                            }
                        }
                    }
                }
                M3.Txt {
                    width: parent.width
                    wrapMode: Text.WordWrap
                    role: "bodyMedium"
                    color: page.chainNote ? M3.Md.tertiary : M3.Md.surfaceVariantInk
                    text: !page.anyStep ? Lang.t("Nothing happens on its own. The screen stays on and unlocked until you lock it (Super + L).")
                        : page.chainNote || Lang.t("Counted from the last key press or mouse movement. Video players and calls can hold these back.")
                }
            }
        }
    }

    // ---- 3. lid, power button | battery care ----
    GridLayout {
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 32

        M3.ListGroup {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: page.hasLid || page.laptop ? Lang.t("Lid and power button") : Lang.t("Power button")
            M3.ListItem {
                icon: "shield_lock"; accent: 4; lobes: 8
                headline: Lang.t("Lock before sleep")
                supporting: page.hasLid ? Lang.t("Ask for your password after closing the lid or waking up.") : Lang.t("Ask for your password after waking up.")
                toggle: true; checked: Config.lockOnSleep
                onClicked: Config.lockOnSleep = !Config.lockOnSleep
            }
            M3.ListItem {
                visible: page.button.length > 0 && (page.hasLid || page.laptop)
                icon: "laptop_chromebook"; accent: 5; lobes: 0
                headline: Lang.t("When the lid closes")
                supporting: page.buttonsNote || Lang.t("Applies to every user.")
                interactive: false
                trailing: Component { Dropdown {
                    width: 180
                    value: page.lid
                    options: [
                        { value: "suspend", label: Lang.t("Sleep") },
                        { value: "lock", label: Lang.t("Lock") },
                        { value: "ignore", label: Lang.t("Do nothing") },
                        { value: "poweroff", label: Lang.t("Shut down") }
                    ]
                    onPicked: v => page.setButtons(v, page.button || "poweroff")
                } }
            }
            M3.ListItem {
                visible: page.button.length > 0
                icon: "power_settings_new"; accent: 0; lobes: 5
                headline: Lang.t("Power button")
                supporting: page.buttonsNote && !(page.hasLid || page.laptop) ? page.buttonsNote : Lang.t("A short press. Holding it always switches off.")
                interactive: false
                trailing: Component { Dropdown {
                    width: 180
                    value: page.button
                    options: [
                        { value: "poweroff", label: Lang.t("Shut down") },
                        { value: "suspend", label: Lang.t("Sleep") },
                        { value: "lock", label: Lang.t("Lock") },
                        { value: "ignore", label: Lang.t("Do nothing") }
                    ]
                    onPicked: v => page.setButtons(page.lid || "suspend", v)
                } }
            }
            M3.ListItem {
                icon: "lock"; accent: 1; lobes: 9
                headline: Lang.t("Lock screen")
                supporting: Lang.t("Clock and widgets")
                chevron: true
                onClicked: Shell.openSettings("lockscreen")
            }
            M3.ListItem {
                icon: "web_stories"; accent: 2; lobes: 5
                headline: Lang.t("How the lock screen looks")
                supporting: Lang.t("Shell screens")
                chevron: true
                onClicked: Shell.showScreen("lock")
            }
        }

        M3.ListGroup {
            visible: page.laptop
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            title: Lang.t("Battery")
            M3.ListItem {
                visible: Battery.limitAvailable
                icon: "battery_saver"; accent: 0; lobes: 8
                headline: Lang.t("Protect the battery")
                supporting: Lang.t("Stops charging at about 60 % so the battery lasts more years. Asks for your password.")
                toggle: true; checked: Battery.limitOn
                onClicked: Battery.setLimit(!Battery.limitOn)
            }
            M3.ListItem {
                icon: "battery_alert"; accent: 1; lobes: 0
                headline: Lang.t("Low battery warnings")
                supporting: Lang.t("A notification at 20 % and at 10 %.")
                toggle: true; checked: Config.batteryWarnings
                onClicked: Config.batteryWarnings = !Config.batteryWarnings
            }
            M3.ListItem {
                icon: "favorite"; accent: 2; lobes: 5
                headline: Lang.t("Health")
                value: page.battery && page.battery.health >= 0 ? page.battery.health + " %" : "–"
                interactive: false
            }
            M3.ListItem {
                icon: "electric_bolt"; accent: 3; lobes: 4
                headline: page.battery && page.battery.charging ? Lang.t("Charging at") : Lang.t("Using now")
                value: page.battery && page.battery.rate > 0 ? page.battery.rate.toFixed(1) + " W" : "–"
                interactive: false
            }
            M3.ListItem {
                icon: "battery_full"; accent: 4; lobes: 9
                headline: Lang.t("Energy stored")
                value: page.battery && page.battery.capacity > 0 ? page.battery.energy.toFixed(1) + " / " + page.battery.capacity.toFixed(0) + " Wh" : "–"
                interactive: false
            }
        }
    }

    // ---- 4. session ----
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        M3.Section { Layout.fillWidth: true; title: Lang.t("Session") }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { id: "lock", icon: "lock", label: Lang.t("Lock"), hue: 2, lobes: 8 },
                    { id: "suspend", icon: "bedtime", label: Lang.t("Sleep"), hue: 4, lobes: 5 },
                    { id: "logout", icon: "logout", label: Lang.t("Log out"), hue: 5, lobes: 4 },
                    { id: "reboot", icon: "restart_alt", label: Lang.t("Restart"), hue: 0, lobes: 9 },
                    { id: "poweroff", icon: "power_settings_new", label: Lang.t("Shut down"), hue: 3, lobes: 0 }
                ]
                M3.Interactive {
                    id: act
                    required property var modelData
                    readonly property bool hot: page.armed === modelData.id
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 112
                    restRadius: hot ? M3.Md.cornerXXL : M3.Md.cornerXL
                    pressedRadius: M3.Md.cornerL
                    color: hot ? M3.Md.errorContainer : M3.Md.surfaceContainer
                    ink: hot ? M3.Md.errorContainerInk : M3.Md.surfaceInk
                    Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                    onClicked: page.power(modelData.id)
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 10
                        Blob {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: 48
                            lobes: act.hot ? 8 : act.modelData.lobes
                            fill: act.hot ? M3.Md.error : M3.Md.accent(act.modelData.hue)
                            M3.Icon { anchors.centerIn: parent; name: act.hot ? "check" : act.modelData.icon; size: 24; filled: true
                                color: act.hot ? M3.Md.errorInk : M3.Md.accentInk(act.modelData.hue) }
                        }
                        M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; role: "labelLarge"; emphasized: true
                            text: act.hot ? Lang.t("Click again") : act.modelData.label; color: act.ink }
                    }
                }
            }
        }
    }
}
