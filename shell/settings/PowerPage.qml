import Quickshell
import Quickshell.Services.UPower
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    spacing: 24

    readonly property var battery: UPower.displayDevice
    readonly property bool hasBattery: Battery.available
    property string armed: ""

    function duration(seconds) {
        if (!seconds || seconds <= 0) return ""
        const h = Math.floor(seconds / 3600), m = Math.round((seconds % 3600) / 60)
        return h > 0 ? h + " h " + m + " min" : m + " min"
    }
    readonly property string estimate: !hasBattery ? ""
        : (Battery.charging ? (duration(battery.timeToFull) ? duration(battery.timeToFull) + Lang.t(" until full") : Lang.t("Plugged in"))
            : (duration(battery.timeToEmpty) ? duration(battery.timeToEmpty) + Lang.t(" left") : Lang.t("On battery")))

    Timer { id: disarm; interval: 3000; onTriggered: page.armed = "" }
    function power(action) {
        if (action === "lock") { Shell.lock(); return }
        if (armed !== action) { armed = action; disarm.restart(); return }
        armed = ""
        if (action === "logout") Compositor.quit()
        else Quickshell.execDetached(["systemctl", action])
    }

    // ---- battery ---------------------------------------------------------------------
    readonly property bool low: Battery.percent <= 15 && !Battery.charging
    HeroCard {
        visible: page.hasBattery
        icon: Battery.charging ? "battery_charging_full" : Battery.icon
        lobes: 9
        active: !page.low
        title: Battery.percent + "%"
        titleSize: 60
        subtitle: page.estimate

        // The battery itself: a body that fills up, with the cap on the right.
        Row {
            spacing: 3
            Rectangle {
                id: body
                width: 180
                height: 72
                radius: Theme.cornerL
                color: "transparent"
                border.width: 3
                border.color: Theme.alpha(page.low ? Theme.error : Theme.inkOnPrimaryContainer, 0.55)
                Rectangle {
                    x: 7
                    y: 7
                    height: parent.height - 14
                    width: Math.max(height * 0.4, (parent.width - 14) * Battery.percent / 100)
                    radius: Theme.cornerS
                    color: page.low ? Theme.error : Theme.primary
                    Behavior on width { Spring { duration: Motion.spatialSlow; easing.bezierCurve: Motion.spatialSlowCurve } }
                }
                MIcon {
                    anchors.centerIn: parent
                    visible: Battery.charging
                    icon: "bolt"
                    filled: true
                    size: 34
                    color: Theme.inkOnPrimaryContainer
                    style: Text.Outline
                    styleColor: Theme.primaryContainer
                }
            }
            Rectangle {
                anchors.verticalCenter: body.verticalCenter
                width: 8
                height: 26
                radius: 3
                color: Theme.alpha(page.low ? Theme.error : Theme.inkOnPrimaryContainer, 0.55)
            }
        }

        extra: RowLayout {
            Layout.fillWidth: true
            spacing: 10
            StatTile {
                icon: "favorite"
                hue: 0
                value: page.battery.healthSupported ? Math.round(page.battery.healthPercentage) + "%" : "–"
                label: Lang.t("Health")
            }
            StatTile {
                icon: "electric_bolt"
                hue: 2
                value: Math.abs(page.battery.changeRate).toFixed(1) + " W"
                label: Battery.charging ? Lang.t("Charging at") : Lang.t("Using now")
            }
            StatTile {
                icon: "battery_full"
                hue: 4
                value: page.battery.energyCapacity > 0 ? page.battery.energy.toFixed(1) + " / " + page.battery.energyCapacity.toFixed(0) + " Wh" : "–"
                label: Lang.t("Energy stored")
            }
        }
    }

    // A desktop: no battery, just mains power.
    HeroCard {
        visible: !page.hasBattery
        icon: "power"
        lobes: 9
        title: Lang.t("Mains power")
        subtitle: Lang.t("This computer has no battery.")
    }

    // ---- power mode --------------------------------------------------------------------
    SegGroup {
        title: Lang.t("Power mode")
        SegItem {
            icon: "bolt"
            hue: 1
            lobes: 8
            title: PowerProfiles.profile === PowerProfile.PowerSaver ? Lang.t("Power saver")
                : (PowerProfiles.profile === PowerProfile.Performance ? Lang.t("Performance") : Lang.t("Balanced"))
            description: PowerProfiles.profile === PowerProfile.PowerSaver ? Lang.t("Longer battery life, lower speed.")
                : (PowerProfiles.profile === PowerProfile.Performance ? Lang.t("Full speed, more heat and fan noise.") : Lang.t("A sensible mix for everyday use."))
            extra: Choice {
                Layout.fillWidth: true
                value: PowerProfiles.profile
                options: PowerProfiles.hasPerformanceProfile ? [
                    { value: PowerProfile.PowerSaver, label: Lang.t("Power saver") },
                    { value: PowerProfile.Balanced, label: Lang.t("Balanced") },
                    { value: PowerProfile.Performance, label: Lang.t("Performance") }
                ] : [
                    { value: PowerProfile.PowerSaver, label: Lang.t("Power saver") },
                    { value: PowerProfile.Balanced, label: Lang.t("Balanced") }
                ]
                onPicked: v => PowerProfiles.profile = v
            }
        }
    }

    SegGroup {
        visible: page.hasBattery
        title: Lang.t("Battery")
        SegItem {
            visible: Battery.limitAvailable
            icon: "battery_saver"
            hue: 0
            lobes: 8
            title: Lang.t("Protect the battery")
            description: Lang.t("Stops charging at about 60 % so the battery lasts more years. Best when the laptop is mostly plugged in. Asks for your password.")
            Toggle { checked: Battery.limitOn; onToggled: v => Battery.setLimit(v) }
        }
        SegItem {
            icon: "battery_alert"
            hue: 1
            lobes: 0
            title: Lang.t("Low battery warnings")
            description: Lang.t("A notification at 20 % and at 10 %.")
            Toggle { checked: Config.batteryWarnings; onToggled: v => Config.batteryWarnings = v }
        }
    }

    // ---- session -----------------------------------------------------------------------
    // Big buttons in a row. The ones that end the session ask for a second
    // click first.
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 10
        Label {
            Layout.leftMargin: 8
            text: Lang.t("Session")
            font.pixelSize: Theme.textBody
            font.weight: Font.Bold
            color: Theme.primary
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { id: "lock", icon: "lock", label: Lang.t("Lock"), hue: 2 },
                    { id: "suspend", icon: "bedtime", label: Lang.t("Sleep"), hue: 4 },
                    { id: "logout", icon: "logout", label: Lang.t("Log out"), hue: 5 },
                    { id: "reboot", icon: "restart_alt", label: Lang.t("Restart"), hue: 0 },
                    { id: "poweroff", icon: "power_settings_new", label: Lang.t("Shut down"), hue: 3 }
                ]
                Pressable {
                    id: act
                    required property var modelData
                    readonly property bool hot: page.armed === modelData.id
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 112
                    restRadius: Theme.cornerXL
                    pressedRadius: Theme.cornerL
                    color: hot ? Theme.errorContainer : Theme.surfaceContainerHigh
                    tint: hot ? Theme.inkOnErrorContainer : Theme.ink
                    Behavior on color { ColorAnimation { duration: Motion.effects } }
                    onClicked: page.power(modelData.id)
                    Column {
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 10
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 48
                            height: 48
                            Blob {
                                anchors.fill: parent
                                lobes: act.hot ? 8 : 5
                                fill: act.hot ? Theme.error : Theme.hueContainer(act.modelData.hue)
                            }
                            MIcon {
                                anchors.centerIn: parent
                                icon: act.hot ? "check" : act.modelData.icon
                                size: 24
                                filled: true
                                color: act.hot ? Theme.errorContainer : Theme.hueInk(act.modelData.hue)
                            }
                        }
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: act.hot ? Lang.t("Click again") : act.modelData.label
                            elide: Text.ElideRight
                            font.weight: Font.DemiBold
                            color: act.hot ? Theme.inkOnErrorContainer : Theme.ink
                        }
                    }
                }
            }
        }
    }
}
