import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The small widgets: network, sound, power mode, phone, timer, battery.
// `kind` picks. Two variants: a pill (a shaped symbol at the start, the
// value large) and a tile (one square: the shape, the value, its name).
Item {
    id: w
    property string kind: "network"
    property var options: ({})
    property bool live: true
    readonly property string variant: options.style === "tile" ? "tile" : "pill"
    readonly property bool tile: variant === "tile"
    readonly property var pal: Widgets.palette(options.accent)
    readonly property real cardRadius: tile ? M3.Md.cornerXXL : height / 2
    implicitWidth: tile ? 200 : (kind === "power" ? 360 : 340)
    implicitHeight: tile ? 200 : 100

    // ---- what each kind shows ----
    readonly property real vol: Audio.volume
    readonly property var phone: Phone.main
    property int speed: 0
    readonly property string netTitle: !Network.connected ? Lang.t("Offline") : Network.type === "ethernet" ? Lang.t("Cable") : Network.name
    readonly property string netText: !Network.connected ? Lang.t("Not connected")
        : speed > 0 ? Lang.t("Connected · %1").arg(speed >= 1000 ? Lang.t("%1 Gbit/s").arg(+(speed / 1000).toFixed(1)) : Lang.t("%1 Mbit/s").arg(speed)) : Lang.t("Connected")
    readonly property string phoneTitle: phone ? phone.name : Lang.t("Phone")
    readonly property string phoneText: !Phone.installed ? Lang.t("Needs KDE Connect")
        : !phone ? Lang.t("Not paired") : !phone.reachable ? Lang.t("Out of reach")
        : phone.charge >= 0 ? Lang.t("%1 % battery").arg(phone.charge) + (phone.charging ? " · " + Lang.t("charging") : "") : Lang.t("Connected")
    property bool profiles: false
    readonly property var modes: [
        { id: PowerProfile.PowerSaver, i: "energy_savings_leaf", l: Lang.t("Saver") },
        { id: PowerProfile.Balanced, i: "balance", l: Lang.t("Balanced") },
        { id: PowerProfile.Performance, i: "speed", l: Lang.t("Performance") }].filter(m => m.id !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
    readonly property var mode: modes.find(m => m.id === PowerProfiles.profile) || modes[1]
    readonly property int preset: 25
    readonly property string timerText: Countdown.running ? Countdown.text : preset + ":00"
    readonly property real timerPart: Countdown.running && Countdown.total > 0 ? Countdown.left / Countdown.total : 1

    // The link speed, now and then, while it can be seen.
    Process {
        id: speedRead
        command: ["sh", "-c", "d=$(ip -4 route get 1.1.1.1 2>/dev/null | sed -n 's/.* dev \\([^ ]*\\).*/\\1/p'); [ -n \"$d\" ] && cat /sys/class/net/$d/speed 2>/dev/null"]
        stdout: StdioCollector { onStreamFinished: w.speed = Math.max(0, parseInt(text) || 0) }
    }
    Timer { running: w.kind === "network" && w.live; interval: 30000; repeat: true; triggeredOnStart: true; onTriggered: speedRead.running = true }
    // Power modes need power-profiles-daemon (or tuned-ppd).
    Process {
        running: w.kind === "power"
        command: ["sh", "-c", "busctl --system --no-pager list 2>/dev/null | grep -qE '^(net[.]hadess[.]PowerProfiles|org[.]freedesktop[.]UPower[.]PowerProfiles) ' && echo yes"]
        stdout: StdioCollector { onStreamFinished: w.profiles = text.includes("yes") }
    }
    Component.onCompleted: if (kind === "phone") Phone.refresh()

    function symbol() {
        return ({ network: Network.type === "wifi" ? "wifi" : Network.connected ? "lan" : "signal_disconnected", phone: "smartphone",
            sound: Audio.muted ? "volume_off" : "volume_up", power: w.profiles ? w.mode.i : "power_off", timer: "timer",
            battery: !Battery.available ? "battery_unknown" : Battery.charging ? "battery_charging_full" : "battery_full" })[kind] || "circle"
    }
    function act() {
        if (kind === "network") Shell.openSettings("network")
        else if (kind === "phone") Shell.openSettings("phone")
        else if (kind === "sound") Audio.toggleMute()
        else if (kind === "battery") Shell.openSettings("power")
        else if (kind === "power" && !profiles) Shell.openSettings("power")
        else if (kind === "timer") Countdown.running ? Countdown.stop() : Countdown.start(preset * 60)
    }
    readonly property color shapeFill: kind === "phone" || kind === "battery" ? M3.Md.tertiaryContainer : kind === "timer" ? M3.Md.secondaryContainer : pal.soft
    readonly property color shapeInk: kind === "phone" || kind === "battery" ? M3.Md.tertiaryContainerInk : kind === "timer" ? M3.Md.secondaryContainerInk : pal.onSoft
    readonly property int lobes: ({ network: 9, phone: 5, sound: 4, power: 12, timer: 4, battery: 8 })[kind] || 0

    // ---- tile ----
    Item {
        visible: w.tile
        anchors.fill: parent
        readonly property bool ring: w.kind === "sound" || w.kind === "timer" || (w.kind === "battery" && Battery.available)
        M3.Interactive {
            anchors.centerIn: parent; anchors.verticalCenterOffset: -12
            width: 140; height: 140
            color: "transparent"; showLayer: false
            onClicked: w.act()
            WArc { visible: parent.parent.ring; anchors.fill: parent; thickness: 14
                value: w.kind === "sound" ? w.vol : w.kind === "timer" ? w.timerPart : Battery.percent / 100
                ink: w.kind === "timer" ? M3.Md.secondary : w.kind === "battery" ? M3.Md.tertiary : w.pal.accent }
            WNum { visible: parent.parent.ring; anchors.centerIn: parent; px: w.kind === "timer" ? 34 : 40
                text: w.kind === "timer" ? w.timerText : w.kind === "sound" ? Math.round(w.vol * 100) : Math.round(Battery.percent) }
            Blob {
                visible: !parent.parent.ring
                anchors.horizontalCenter: parent.horizontalCenter; y: 6
                size: 104; lobes: w.lobes; fill: w.shapeFill
                M3.Icon { anchors.centerIn: parent; size: 44; filled: true; color: w.shapeInk; name: w.symbol() }
            }
        }
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 }
            width: parent.width - 24
            M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; role: "titleMedium"; emphasized: true
                text: ({ network: w.netTitle, phone: w.phoneTitle, sound: Lang.t("Volume"), power: w.profiles ? w.mode.l : Lang.t("Power mode"),
                    timer: Lang.t("Timer"), battery: Battery.available ? (Battery.charging ? Lang.t("Charging") : Lang.t("Battery")) : Lang.t("No battery") })[w.kind] || "" }
            M3.Txt { visible: text.length > 0; width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; role: "labelSmall"; color: M3.Md.surfaceVariantInk
                text: w.kind === "network" ? (Network.connected && w.speed > 0 ? (w.speed >= 1000 ? Lang.t("%1 Gbit/s").arg(+(w.speed / 1000).toFixed(1)) : Lang.t("%1 Mbit/s").arg(w.speed)) : "")
                    : w.kind === "phone" ? w.phoneText : w.kind === "power" && !w.profiles ? Lang.t("Not available") : "" }
        }
    }

    // ---- pill: network, phone, sound, battery ----
    Row {
        visible: !w.tile && ["network", "phone", "sound", "battery"].includes(w.kind)
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 16
        M3.Interactive {
            width: 80; height: 80; color: "transparent"; showLayer: false
            anchors.verticalCenter: parent.verticalCenter
            onClicked: w.act()
            Blob { anchors.centerIn: parent; size: 80; lobes: w.lobes; fill: w.shapeFill
                M3.Icon { anchors.centerIn: parent; size: 30; filled: true; color: w.shapeInk; name: w.symbol() } }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            visible: w.kind !== "sound"
            width: w.width - 130
            Row {
                spacing: 8
                WNum { visible: w.kind === "battery" && Battery.available; px: 40; text: Math.round(Battery.percent) + "%" }
                M3.Txt { visible: !(w.kind === "battery" && Battery.available); width: w.width - 130; elide: Text.ElideRight; role: "titleLarge"
                    text: ({ network: w.netTitle, phone: w.phoneTitle, battery: Lang.t("No battery") })[w.kind] || "" }
            }
            M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                text: ({ network: w.netText, phone: w.phoneText,
                    battery: Battery.available ? (Battery.charging ? Lang.t("Charging") : Lang.t("On battery")) : Lang.t("This computer runs on mains power") })[w.kind] || "" }
        }
        // sound: an expressive slider pill with the value inside
        Rectangle {
            id: track
            visible: w.kind === "sound"
            anchors.verticalCenter: parent.verticalCenter
            width: w.width - 120; height: 52; radius: 26
            color: M3.Md.surfaceContainerHighest
            Rectangle { width: Math.max(52, parent.width * w.vol); height: 52; radius: 26; color: w.pal.accent
                Behavior on width { enabled: !slide.pressed; NumberAnimation { duration: M3.Md.short4 } }
                WNum { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } px: 24; text: Math.round(w.vol * 100); color: w.pal.onAccent } }
            MouseArea {
                id: slide
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function set(x) { Audio.setVolume(Math.max(0, Math.min(1, x / width))) }
                onPressed: e => set(e.x)
                onPositionChanged: e => { if (pressed) set(e.x) }
                onWheel: e => Audio.setVolume(Math.max(0, Math.min(1, Audio.volume + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
            }
        }
    }

    // ---- pill: power, a connected button group, the chosen one grows ----
    Row {
        visible: !w.tile && w.kind === "power" && w.profiles
        anchors.fill: parent; anchors.margins: 10
        spacing: 4
        Repeater {
            model: w.modes
            M3.Interactive {
                id: pm
                required property var modelData
                required property int index
                readonly property bool on: w.mode.id === modelData.id
                readonly property int n: w.modes.length
                width: on ? (parent.width - 4 * (n - 1)) * (n === 3 ? 0.5 : 0.6) : (parent.width - 4 * (n - 1)) * (n === 3 ? 0.25 : 0.4)
                height: parent.height
                restRadius: on ? height / 2 : M3.Md.cornerM
                topLeftRadius: index === 0 || on ? height / 2 : M3.Md.cornerS
                bottomLeftRadius: topLeftRadius
                topRightRadius: index === n - 1 || on ? height / 2 : M3.Md.cornerS
                bottomRightRadius: topRightRadius
                color: on ? w.pal.accent : M3.Md.surfaceContainerHighest
                ink: on ? w.pal.onAccent : M3.Md.surfaceInk
                tip: modelData.l
                onClicked: PowerProfiles.profile = modelData.id
                Behavior on width { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                Row { anchors.centerIn: parent; spacing: 8
                    M3.Icon { name: pm.modelData.i; filled: pm.on; color: pm.on ? w.pal.onAccent : M3.Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                    M3.Txt { visible: pm.on; role: "titleMedium"; emphasized: true; text: pm.modelData.l; color: w.pal.onAccent; anchors.verticalCenter: parent.verticalCenter } }
            }
        }
    }
    Row {   // power without power-profiles-daemon
        visible: !w.tile && w.kind === "power" && !w.profiles
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 16
        Blob { size: 80; lobes: 12; fill: M3.Md.surfaceContainerHighest; anchors.verticalCenter: parent.verticalCenter
            M3.Icon { anchors.centerIn: parent; size: 30; name: "power_off"; color: M3.Md.surfaceVariantInk } }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            width: w.width - 130
            M3.Txt { role: "titleLarge"; text: Lang.t("Power mode") }
            M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("Needs power-profiles-daemon") }
        }
    }

    // ---- pill: timer, the time left and preset chips ----
    Row {
        visible: !w.tile && w.kind === "timer"
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 14
        M3.Interactive {
            width: 80; height: 80; color: "transparent"; showLayer: false
            anchors.verticalCenter: parent.verticalCenter
            tip: Countdown.running ? Lang.t("Stop") : Lang.t("Start")
            onClicked: w.act()
            Blob { anchors.centerIn: parent; size: 80; lobes: 4; fill: w.shapeFill
                M3.Icon { anchors.centerIn: parent; size: 30; name: Countdown.running ? "stop" : "timer"; filled: true; color: w.shapeInk } }
        }
        WNum { px: 44; text: w.timerText; anchors.verticalCenter: parent.verticalCenter; width: 120 }
        Column { anchors.verticalCenter: parent.verticalCenter; spacing: 4
            Repeater { model: [5, 10]
                M3.Interactive {
                    required property int modelData
                    width: 60; height: 30; color: M3.Md.surfaceContainerHighest
                    onClicked: Countdown.start(modelData * 60)
                    M3.Txt { anchors.centerIn: parent; role: "labelMedium"; text: Lang.t("%1 min").arg(parent.modelData) } } } }
    }
}
