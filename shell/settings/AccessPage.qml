import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Accessibility: make things larger, calmer and easier to see.
ColumnLayout {
    id: page
    spacing: 24

    // Text size of apps (GTK and many others read this).
    property real textScale: 1
    Process {
        running: true
        command: ["gsettings", "get", "org.gnome.desktop.interface", "text-scaling-factor"]
        stdout: StdioCollector { onStreamFinished: page.textScale = parseFloat(text) || 1 }
    }
    function setTextScale(v) {
        textScale = v
        Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", "text-scaling-factor", String(v)])
    }

    // ---- the main aids, one tap each ---------------------------------------------------
    readonly property var aids: [
        { id: "contrast", on: Config.highContrast, icon: "contrast", title: Lang.t("High contrast"), ok: true },
        { id: "motion", on: Config.reduceMotion, icon: "animation", title: Lang.t("Reduce motion"), ok: true },
        { id: "zoom", on: Config.zoom > 1, icon: "zoom_in", title: Lang.t("Magnifier"), ok: Access.canSee },
        { id: "keyboard", on: Config.onScreenKeyboard, icon: "keyboard", title: Lang.t("On-screen keyboard"), ok: Access.canType },
        { id: "reader", on: Config.screenReader, icon: "record_voice_over", title: Lang.t("Screen reader"), ok: Access.hasReader },
        { id: "calm", on: Config.gameMode, icon: "blur_off", title: Lang.t("Calm windows"), ok: true }
    ]
    readonly property int aidsOn: aids.filter(a => a.on).length
    function flip(id) {
        if (id === "contrast") Config.highContrast = !Config.highContrast
        else if (id === "motion") Config.reduceMotion = !Config.reduceMotion
        else if (id === "zoom") Access.setZoom(Config.zoom > 1 ? 1 : 2)
        else if (id === "keyboard") Config.onScreenKeyboard = !Config.onScreenKeyboard
        else if (id === "reader") Config.screenReader = !Config.screenReader
        else if (id === "calm") Config.gameMode = !Config.gameMode
    }

    HeroCard {
        icon: "accessibility_new"
        lobes: 9
        active: page.aidsOn > 0
        title: page.aidsOn === 0 ? Lang.t("Accessibility") : page.aidsOn === 1 ? Lang.t("1 aid is on") : Lang.t("%1 aids are on", page.aidsOn)
        subtitle: Lang.t("Switch on what helps you. Sizes, the magnifier and colour filters are below.")

        extra: GridLayout {
            Layout.fillWidth: true
            columns: 3
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: page.aids
                Tile {
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    icon: modelData.icon
                    title: modelData.title
                    subtitle: !modelData.ok ? Lang.t("Not installed") : (modelData.on ? Lang.t("On") : Lang.t("Off"))
                    active: modelData.on
                    enabledInput: modelData.ok
                    opacity: modelData.ok ? 1 : 0.5
                    onClicked: page.flip(modelData.id)
                }
            }
        }
    }

    SegGroup {
        title: Lang.t("Sizes")
        SegItem {
            icon: "format_size"
            hue: 0
            lobes: 8
            title: Lang.t("Size of the shell")
            description: Lang.t("Bar, panels and Settings. The shell restarts briefly.")
            extra: Choice {
                Layout.fillWidth: true
                value: Config.uiScale
                options: [
                    { value: 0.75, label: Lang.t("Default") },
                    { value: 0.9, label: Lang.t("Large") },
                    { value: 1.0, label: Lang.t("Larger") },
                    { value: 1.2, label: Lang.t("Largest") }
                ]
                onPicked: v => Config.uiScale = v
            }
        }
        SegItem {
            icon: "text_increase"
            hue: 1
            lobes: 0
            title: Lang.t("Text size in apps")
            description: Lang.t("Restart an app to see the new size.")
            extra: Choice {
                Layout.fillWidth: true
                value: page.textScale
                options: [
                    { value: 1, label: Lang.t("Default") },
                    { value: 1.15, label: Lang.t("Large") },
                    { value: 1.3, label: Lang.t("Larger") },
                    { value: 1.5, label: Lang.t("Largest") }
                ]
                onPicked: v => page.setTextScale(v)
            }
        }
        SegItem {
            icon: "arrow_selector_tool"
            hue: 2
            lobes: 4
            title: Lang.t("Mouse pointer size")
            description: Lang.t("Easier to find on a large or bright screen.")
            extra: Choice {
                Layout.fillWidth: true
                value: Appearance.cursorSize
                options: [
                    { value: 24, label: Lang.t("Default") },
                    { value: 32, label: Lang.t("Large") },
                    { value: 48, label: Lang.t("Larger") },
                    { value: 64, label: Lang.t("Largest") }
                ]
                onPicked: v => Appearance.setCursor(Appearance.cursorTheme || "Voidline", v)
            }
        }
    }

    SegGroup {
        visible: Access.canSee
        title: Lang.t("Magnifier and colours")
        SegItem {
            icon: "zoom_in"
            hue: 4
            lobes: 8
            title: Lang.t("Magnifier")
            description: Config.zoom > 1 ? Lang.t("The screen is magnified %1 times around the pointer. Super + Alt + Minus zooms out.", Number(Config.zoom).toLocaleString(Lang.locale, "f", Config.zoom % 1 === 0 ? 0 : 2))
                : Lang.t("Magnifies the screen around the pointer. Super + Alt + Plus to zoom in, Super + Alt + Minus to zoom out.")
            Row {
                spacing: 6
                IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: "remove"; size: 40; tonal: true; enabledInput: Config.zoom > 1; opacity: enabledInput ? 1 : 0.4; onClicked: Access.zoomOut() }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 64
                    horizontalAlignment: Text.AlignHCenter
                    text: Config.zoom > 1 ? Number(Config.zoom).toLocaleString(Lang.locale, "f", Config.zoom % 1 === 0 ? 0 : 2) + "×" : Lang.t("Off")
                    font.pixelSize: Theme.textTitle
                    font.weight: Font.Black
                    color: Theme.primary
                }
                IconBtn { anchors.verticalCenter: parent.verticalCenter; icon: "add"; size: 40; tonal: true; enabledInput: Config.zoom < 8; opacity: enabledInput ? 1 : 0.4; onClicked: Access.zoomIn() }
            }
        }
        SegItem {
            icon: "palette"
            hue: 5
            lobes: 4
            title: Lang.t("Colour filter")
            description: Lang.t("Changes the colours of the whole screen, for colour blindness or less glare. Screenshots keep the real colours.")
            Dropdown {
                width: 250
                value: Config.colourFilter
                options: [
                    { value: "", label: Lang.t("None") },
                    { value: "deutan", label: Lang.t("Red-green (green weak)") },
                    { value: "protan", label: Lang.t("Red-green (red weak)") },
                    { value: "tritan", label: Lang.t("Blue-yellow") },
                    { value: "grayscale", label: Lang.t("Shades of grey") },
                    { value: "invert", label: Lang.t("Inverted colours") }
                ]
                onPicked: v => Config.colourFilter = v
            }
        }
    }

    SegGroup {
        title: Lang.t("More")
        SegItem {
            icon: "timer"
            hue: 5
            lobes: 0
            title: Lang.t("Notifications stay longer")
            description: Lang.t("Popups remain for 15 seconds.")
            Toggle { checked: Config.notifTimeout >= 15; onToggled: v => Config.notifTimeout = v ? 15 : 5 }
        }
        SegItem {
            icon: "tablet"
            hue: 3
            lobes: 0
            title: Lang.t("Tablet mode")
            description: Lang.t("Puts a keyboard button into the bar and lets you swipe between workspaces on a touch screen.")
            Toggle { checked: Config.tabletMode; onToggled: v => Config.tabletMode = v }
        }
        SegItem {
            visible: Access.hasReader
            icon: "record_voice_over"
            hue: 3
            lobes: 9
            title: Lang.t("Screen reader")
            description: Lang.t("Orca reads apps and Voidline aloud. %1 switches it on and off from anywhere. Tab moves between buttons, Space presses one, and F6 jumps between the list and the page in Settings.",
                Keybinds.parts(Keybinds.combo("reader")).join(" + ") || "Super + Alt + O")
            Toggle { checked: Config.screenReader; onToggled: v => Config.screenReader = v }
        }
        SegItem {
            visible: !Access.canType || !Access.hasReader
            icon: "download"
            hue: 1
            lobes: 4
            title: Lang.t("Missing helpers")
            description: (!Access.canType ? Lang.t("The on-screen keyboard needs the package “wtype”.") + " " : "")
                + (!Access.hasReader ? Lang.t("The screen reader needs the package “orca”.") : "")
        }
    }
}
