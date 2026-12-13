import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Drawing tablets and pen displays: which screen the pen works on (any
// tablet), a surface to try the pen, and through OpenTabletDriver what most
// people change: pressure, how hard to press, left hand, area, pen buttons.
// OpenTabletDriver's own window stays for everything else.
ColumnLayout {
    id: page
    spacing: 24

    Component.onCompleted: Tablet.refresh()
    // OTD can change its virtual bounds even when the connector stays the same.
    readonly property string layoutKey: Quickshell.screens.map(s =>
        [s.name, s.x, s.y, s.width, s.height].join(",")).join("|")
    onLayoutKeyChanged: layoutRefresh.restart()
    Timer {
        id: layoutRefresh
        interval: 800
        onTriggered: Tablet.refresh()
    }

    function screenLabel(s) { return s.name + (s.model ? "  ·  " + s.model : "") }
    readonly property bool ready: Tablet.running && Tablet.settings !== null

    Rectangle {
        visible: Tablet.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: issue.implicitHeight + 32
        radius: Theme.cornerL
        color: Theme.errorContainer
        Label { id: issue; x: 20; y: 16; width: parent.width - 40; wrapMode: Text.Wrap; text: Tablet.problem; font.weight: Font.DemiBold; color: Theme.inkOnErrorContainer }
    }

    // ---- getting OpenTabletDriver going ------------------------------------------------
    SegGroup {
        visible: (Tablet.scanned && !Tablet.installed) || (Tablet.installed && !Tablet.running)
            || (Tablet.running && Tablet.kernelDrivers.length > 0) || (Tablet.running && Tablet.tablets.length === 0)
        title: "OpenTabletDriver"

        SegItem {
            visible: Tablet.scanned && !Tablet.installed
            icon: "download"
            hue: 1
            lobes: 8
            title: Lang.t("OpenTabletDriver is not installed")
            description: Lang.t("The driver for Wacom, Huion, XP-Pen, Gaomon and many other tablets: pen pressure, tablet area and pen buttons. It comes from the AUR.")
            Pressable {
                width: 120
                height: 42
                color: Theme.primary
                tint: Theme.inkOnPrimary
                // It lives in the AUR, so the search there is switched on.
                onClicked: { Config.aurSearch = true; Shell.findApp("opentabletdriver") }
                Label { anchors.centerIn: parent; text: Lang.t("Install"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
            }
        }
        SegItem {
            visible: Tablet.installed && !Tablet.running
            icon: "play_circle"
            hue: 2
            lobes: 5
            title: Lang.t("OpenTabletDriver is not running")
            description: Lang.t("Start its background service. It then starts by itself after every login.")
            Pressable {
                width: 120
                height: 42
                color: Theme.primary
                tint: Theme.inkOnPrimary
                enabled: !Tablet.busy
                onClicked: Tablet.startDaemon()
                Label { anchors.centerIn: parent; text: Lang.t("Start"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
            }
        }
        SegItem {
            visible: Tablet.running && Tablet.kernelDrivers.length > 0
            icon: "warning"
            hue: 0
            lobes: 0
            title: Lang.t("The system's tablet driver is still loaded")
            description: Lang.t("%1 takes the tablet before OpenTabletDriver can. After the next restart it stays away by itself; free the tablet now with your password.", Tablet.kernelDrivers.split(" ").join(", "))
            Pressable {
                width: 120
                height: 42
                color: Theme.primary
                tint: Theme.inkOnPrimary
                enabled: !Tablet.busy
                onClicked: Tablet.freeKernelDrivers()
                Label { anchors.centerIn: parent; text: Lang.t("Free it"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
            }
        }
        SegItem {
            visible: Tablet.running && Tablet.tablets.length === 0
            icon: "search"
            hue: 3
            lobes: 8
            title: Lang.t("No tablet found")
            description: Lang.t("Plug the tablet in. If it is plugged in, OpenTabletDriver may not know this model yet.")
            clickable: true
            onClicked: Tablet.refresh()
            MIcon { icon: "refresh"; size: 22; color: Theme.inkMuted }
        }
    }

    // ---- where the pen goes, and trying it ---------------------------------------------
    SegGroup {
        title: Lang.t("Pen")
        SegItem {
            icon: "stylus"
            hue: 4
            lobes: 0
            title: Lang.t("Screen for the pen")
            description: Compositor.supported
                ? Lang.t("For a pen display choose the screen built into the tablet, so the pen tip and the pointer meet. A tablet without screen can work on one monitor or on all of them.")
                : Lang.t("Needs Hyprland or Niri.")
            Dropdown {
                width: 280
                value: Config.tabletScreen
                options: [{ value: "", label: Lang.t("All screens") }].concat(Quickshell.screens.map(s => ({ value: s.name, label: page.screenLabel(s) })))
                onPicked: v => {
                    const output = Compositor.outputs.find(o => o.name === v)
                    Config.tabletIdentity = output?.identity || ""
                    Tablet.moveScreen(Config.tabletScreen, v)
                    Config.tabletScreen = v
                }
            }
        }
        SegItem {
            visible: Config.tabletScreen.length > 0 && Quickshell.screens.length > 1
            icon: "toolbar"
            hue: 3
            lobes: 4
            title: Lang.t("Bar on the pen screen")
            description: Lang.t("Without the bar the whole pen display is for drawing.")
            Toggle {
                checked: !Config.barHidden.includes(Config.tabletScreen)
                onToggled: v => Config.barHidden = v ? Config.barHidden.filter(n => n !== Config.tabletScreen) : Config.barHidden.concat([Config.tabletScreen])
            }
        }
        SegItem {
            icon: "gesture"
            hue: 5
            lobes: 5
            title: Lang.t("Try the pen")
            description: Lang.t("Lines get thicker the harder you press. If it says mouse, apps get no pressure: switch the mode below to drawing.")
            extra: PenTest { Layout.fillWidth: true }
        }
    }

    // ---- per tablet ----------------------------------------------------------------------
    Repeater {
        model: page.ready ? Tablet.tablets : []
        SegGroup {
            id: tab
            required property var modelData
            required property int index
            readonly property string name: modelData.name
            readonly property string mode: Tablet.modeOf(name)
            Layout.fillWidth: true
            title: name

            SegItem {
                icon: "draw"
                hue: tab.index + 4
                lobes: 4
                title: Lang.t("Mode")
                description: tab.mode === "artist" && tab.modelData.mode && !Tablet.isArtist(tab.modelData) && !Tablet.busy
                    ? Lang.t("The driver reports a different mode. Check the daemon and reload the tablet profile.")
                    : tab.mode === "artist" ? Lang.t("Pen with pressure and tilt, for drawing apps.")
                    : (tab.mode === "relative" ? Lang.t("Moves the pointer like a touchpad, no pressure.")
                    : Lang.t("The pen works like a mouse: no pressure. Some games want this."))
                Choice {
                    segmentWidth: 110
                    value: tab.mode
                    options: [
                        { value: "artist", label: Lang.t("Drawing") },
                        { value: "absolute", label: Lang.t("Mouse") },
                        { value: "relative", label: Lang.t("Touchpad") }
                    ].filter(o => (o.value === "relative" ? Tablet.relativeMode : o.value === "artist" ? Tablet.artistMode : Tablet.absoluteMode).length > 0)
                    onPicked: v => Tablet.setMode(tab.name, v)
                }
            }
            SegItem {
                visible: Compositor.supported && (tab.mode === "absolute" || tab.mode === "artist")
                icon: "center_focus_strong"
                title: Lang.t("Pen alignment")
                readonly property bool available: !!Tablet.destination(tab.mode)
                description: !available ? Lang.t("Check the selected screen and refresh the tablet list.")
                    : Tablet.aligned(tab.name, tab.mode) ? Lang.t("Display mapping matches this mode. Check the corners with your pen.")
                    : Lang.t("Align replaces the custom display mapping. Your drawing area and buttons stay the same.")
                Pressable {
                    width: 130
                    height: 42
                    visible: !!Tablet.destination(tab.mode)
                    enabled: !Tablet.busy && !Tablet.scanning
                    color: Theme.primary
                    tint: Theme.inkOnPrimary
                    onClicked: Tablet.align(tab.name)
                    Label { anchors.centerIn: parent; text: Lang.t("Align pen"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                }
            }
            SliderItem {
                visible: tab.mode !== "relative"
                icon: "compress"
                hue: 2
                lobes: 8
                title: Lang.t("Press to draw from")
                description: Lang.t("How hard the tip has to press before it draws. Raise it if the pen draws while it only touches.")
                from: 0; to: 30; step: 1; suffix: " %"
                value: Tablet.tipThreshold(tab.name)
                onChanged: v => Tablet.setTipThreshold(tab.name, v)
            }
            SliderItem {
                visible: tab.mode === "relative"
                icon: "speed"
                hue: 2
                lobes: 8
                title: Lang.t("Pointer speed")
                from: 1; to: 50; step: 1
                value: Tablet.speed(tab.name)
                onChanged: v => Tablet.setSpeed(tab.name, v)
            }
            SegItem {
                icon: "front_hand"
                hue: 3
                lobes: 0
                title: Lang.t("Left-handed")
                description: Lang.t("Turns the tablet around, so its buttons are on the right.")
                Toggle {
                    checked: Tablet.leftHanded(tab.name)
                    onToggled: v => Tablet.setLeftHanded(tab.name, v)
                }
            }
            SegItem {
                visible: tab.mode !== "relative" && Tablet.fullSize(tab.name) !== null
                icon: "aspect_ratio"
                hue: 1
                lobes: 5
                title: Lang.t("Drawing area")
                description: Lang.t("Shaped like the screen keeps circles round; the whole surface uses every bit of the tablet.")
                Choice {
                    segmentWidth: 130
                    value: Tablet.areaKind(tab.name)
                    options: [{ value: "screen", label: Lang.t("Like the screen") }, { value: "whole", label: Lang.t("Whole surface") }]
                    onPicked: v => Tablet.setArea(tab.name, v)
                }
            }
            Repeater {
                model: Tablet.buttonCount(tab.name)
                SegItem {
                    id: btn
                    required property int index
                    readonly property string kind: Tablet.buttonKind(tab.name, index)
                    icon: "ads_click"
                    hue: 5 + index
                    lobes: 4
                    title: Tablet.buttonCount(tab.name) === 2 ? (index === 0 ? Lang.t("Lower pen button") : Lang.t("Upper pen button")) : Lang.t("Pen button %1", index + 1)
                    readonly property var choices: Tablet.buttonChoices()
                    readonly property bool known: choices.some(c => c.value === kind)
                    description: known ? "" : Lang.t("Set in OpenTabletDriver's window.")
                    Dropdown {
                        width: 280
                        value: btn.kind
                        options: btn.known ? btn.choices : btn.choices.concat([{ value: btn.kind, label: Lang.t("Something else") }])
                        onPicked: v => { if (v !== btn.kind) Tablet.setButton(tab.name, btn.index, v) }
                    }
                }
            }
        }
    }

    // ---- the tablet's own keys ------------------------------------------------------------
    Repeater {
        model: page.ready ? Tablet.tablets.filter(t => Tablet.keyCount(t.name) > 0) : []
        SegGroup {
            id: keys
            required property var modelData
            readonly property string name: modelData.name
            Layout.fillWidth: true
            title: Lang.t("Keys on %1", name)

            SegItem {
                icon: "keyboard"
                hue: 3
                lobes: 0
                title: Lang.t("What the tablet's keys do")
                description: Lang.t("Counted as OpenTabletDriver counts them, usually from the top. Keys like undo and brush size work in most drawing apps.")
                    + (Tablet.modeOf(keys.name) === "artist" ? " " + Lang.t("In the drawing mode they cannot click.") : "")
            }
            Repeater {
                model: Tablet.keyCount(keys.name)
                SegItem {
                    id: key
                    required property int index
                    readonly property string kind: Tablet.keyKind(keys.name, index)
                    icon: "radio_button_checked"
                    hue: index
                    lobes: 4
                    title: Lang.t("Key %1", index + 1)
                    readonly property var choices: Tablet.keyChoicesFor(keys.name)
                    readonly property bool known: choices.some(c => c.value === kind)
                    description: known ? "" : Lang.t("Set in OpenTabletDriver's window.")
                    Dropdown {
                        width: 280
                        value: key.kind
                        options: key.known ? key.choices : key.choices.concat([{ value: key.kind, label: Lang.t("Something else") }])
                        onPicked: v => { if (v !== key.kind) Tablet.setKey(keys.name, key.index, v) }
                    }
                }
            }
        }
    }

    // ---- for the rest ---------------------------------------------------------------------
    SegGroup {
        visible: Tablet.running
        title: Lang.t("Advanced")
        SegItem {
            visible: Tablet.hasGui
            icon: "open_in_new"
            hue: 5
            lobes: 0
            title: Lang.t("OpenTabletDriver window")
            description: Lang.t("Exact areas, tablet keys, filters and plugins. Which screen the pen works on is set above; leave the display area there on the whole virtual screen.")
            clickable: true
            onClicked: Tablet.openApp()
            MIcon { icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
        SegItem {
            icon: "restart_alt"
            hue: 2
            lobes: 8
            title: Lang.t("Restart the driver")
            description: Lang.t("Helps when the pen stops reacting.")
            clickable: true
            onClicked: Tablet.restartDaemon()
            MIcon { icon: "refresh"; size: 22; color: Theme.inkMuted }
        }
    }
}
