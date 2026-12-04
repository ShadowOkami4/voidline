import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Drawing tablets and pen displays: which screen the pen works on (any
// tablet), and OpenTabletDriver for pressure, areas and pen buttons.
ColumnLayout {
    id: page
    spacing: 24

    Component.onCompleted: Tablet.refresh()

    function screenLabel(s) { return s.name + (s.model ? "  ·  " + s.model : "") }

    Rectangle {
        visible: Tablet.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: issue.implicitHeight + 32
        radius: Theme.cornerL
        color: Theme.errorContainer
        Label { id: issue; x: 20; y: 16; width: parent.width - 40; wrapMode: Text.Wrap; text: Tablet.problem; font.weight: Font.DemiBold; color: Theme.inkOnErrorContainer }
    }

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
                onPicked: v => Config.tabletScreen = v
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
    }

    SegGroup {
        title: "OpenTabletDriver"

        // Not installed.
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

        // Installed, but the background service is not running.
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

        // The system's own drivers hold on to the tablet.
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

        Repeater {
            model: Tablet.running ? Tablet.tablets : []
            SegItem {
                required property var modelData
                required property int index
                icon: "draw"
                hue: index + 4
                lobes: 4
                title: modelData.name
                description: Tablet.artistMode.length === 0 ? (modelData.mode || "")
                    : (Tablet.isArtist(modelData) ? Lang.t("Pen pressure is on.") : Lang.t("Pen pressure is off: apps see the pen as a mouse."))
                Row {
                    spacing: 10
                    Label {
                        visible: Tablet.artistMode.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lang.t("Pressure")
                        font.weight: Font.DemiBold
                        color: Theme.inkMuted
                    }
                    Toggle {
                        visible: Tablet.artistMode.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        checked: Tablet.isArtist(modelData)
                        onToggled: v => { if (!Tablet.busy) Tablet.setArtist(modelData, v) }
                    }
                }
            }
        }

        SegItem {
            visible: Tablet.running && Tablet.hasGui
            icon: "open_in_new"
            hue: 5
            lobes: 0
            title: Lang.t("Areas and pen buttons")
            description: Lang.t("Opens OpenTabletDriver's own window. Which screen the pen works on is set above; leave the display area there on the whole virtual screen.")
            clickable: true
            onClicked: Tablet.openApp()
            MIcon { icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
    }
}
