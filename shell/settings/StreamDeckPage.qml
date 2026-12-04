import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Elgato Stream Decks: access for apps, StreamController to lay out the
// keys, and Voidline's own actions as commands for them.
ColumnLayout {
    id: page
    spacing: 24

    Component.onCompleted: StreamDeck.refresh()

    Rectangle {
        visible: StreamDeck.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: issue.implicitHeight + 32
        radius: Theme.cornerL
        color: Theme.errorContainer
        Label { id: issue; x: 20; y: 16; width: parent.width - 40; wrapMode: Text.Wrap; text: StreamDeck.problem; font.weight: Font.DemiBold; color: Theme.inkOnErrorContainer }
    }

    SegGroup {
        title: Lang.t("Devices")
        SegItem {
            visible: StreamDeck.scanned && StreamDeck.decks.length === 0
            icon: "usb"
            hue: 3
            lobes: 8
            title: Lang.t("No Stream Deck connected")
            description: Lang.t("Plug it in; it shows up here by itself.")
            clickable: true
            onClicked: StreamDeck.refresh()
            MIcon { icon: "refresh"; size: 22; color: Theme.inkMuted }
        }
        Repeater {
            model: StreamDeck.decks
            SegItem {
                required property var modelData
                icon: "grid_view"
                hue: 4
                lobes: 4
                title: modelData.name
                description: StreamDeck.locked ? Lang.t("Connected, but apps may not use it yet.") : Lang.t("Connected and ready.")
            }
        }
        // Apps may only write to the deck with a rule for it.
        SegItem {
            visible: StreamDeck.locked || (StreamDeck.decks.length === 0 && StreamDeck.scanned && !StreamDeck.hasRule)
            icon: "key"
            hue: 0
            lobes: 0
            title: Lang.t("Allow apps to use Stream Decks")
            description: Lang.t("Adds the system rule StreamController needs, once, with your password. Decks that are plugged in work right away.")
            Pressable {
                width: 130
                height: 42
                color: Theme.primary
                tint: Theme.inkOnPrimary
                enabled: !StreamDeck.busy
                onClicked: StreamDeck.allowAccess()
                Label { anchors.centerIn: parent; text: Lang.t("Allow"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
            }
        }
    }

    SegGroup {
        title: "StreamController"
        SegItem {
            visible: StreamDeck.scanned && StreamDeck.app.length === 0
            icon: "download"
            hue: 1
            lobes: 8
            title: Lang.t("StreamController is not installed")
            description: Lang.t("The app for the keys: pages, icons, plugins and what each key does. It comes from Flathub.")
            Pressable {
                width: 120
                height: 42
                color: Theme.primary
                tint: Theme.inkOnPrimary
                onClicked: Shell.findApp("StreamController")
                Label { anchors.centerIn: parent; text: Lang.t("Install"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
            }
        }
        SegItem {
            visible: StreamDeck.app.length > 0
            icon: "open_in_new"
            hue: 5
            lobes: 0
            title: Lang.t("Set up the keys")
            description: StreamDeck.running ? Lang.t("StreamController is running.") : Lang.t("Opens StreamController.")
            clickable: true
            onClicked: StreamDeck.openApp()
            MIcon { icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
        SegItem {
            visible: StreamDeck.app.length > 0
            icon: "login"
            hue: 2
            lobes: 5
            title: Lang.t("Start with the session")
            description: Lang.t("Runs in the background from login on, so the keys work without opening the window.")
            Toggle {
                checked: StreamDeck.autostart
                onToggled: v => StreamDeck.setAutostart(v)
            }
        }
    }

    // Voidline's actions, ready to paste into a key.
    SegGroup {
        title: Lang.t("Voidline on your keys")
        SegItem {
            icon: "info"
            hue: 3
            lobes: 0
            title: Lang.t("How it works")
            description: Lang.t("In StreamController give a key the action \"Run command\" (Os plugin) and paste one of these. Copy one by clicking it.")
        }
        Repeater {
            model: StreamDeck.actions
            SegItem {
                required property var modelData
                required property int index
                icon: modelData.icon
                hue: index
                lobes: 4
                title: modelData.label
                description: StreamDeck.commandFor(modelData)
                clickable: true
                onClicked: StreamDeck.copy(modelData)
                Label {
                    visible: StreamDeck.copied === modelData.args
                    text: Lang.t("Copied")
                    font.weight: Font.DemiBold
                    color: Theme.primary
                }
                MIcon { visible: StreamDeck.copied !== modelData.args; icon: "content_copy"; size: 20; color: Theme.inkMuted }
            }
        }
    }
}
