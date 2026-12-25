import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Accessibility (Starlight): grouped by need (seeing, hearing, using), each
// a large card that says how many aids are on. Sizes have a live sample;
// colour filters show their effect on a strip of colours. Helpers that are
// missing say which package they need.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860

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
    function zoomText() { return Number(Config.zoom).toLocaleString(Lang.locale, "f", Config.zoom % 1 === 0 ? 0 : 2) }

    readonly property var shellSizes: [0.75, 0.9, 1.0, 1.2]
    readonly property var appSizes: [1, 1.15, 1.3, 1.5]
    readonly property var sizeNames: [Lang.t("Default"), Lang.t("Large"), Lang.t("Larger"), Lang.t("Largest")]
    function nearest(list, v) { let b = 0; list.forEach((x, i) => { if (Math.abs(x - v) < Math.abs(list[b] - v)) b = i }); return b }

    readonly property int seeOn: (Config.uiScale > 0.75 ? 1 : 0) + (page.textScale > 1 ? 1 : 0) + (Config.highContrast ? 1 : 0)
        + (Config.zoom > 1 ? 1 : 0) + (Config.colourFilter !== "" ? 1 : 0) + (Config.screenReader ? 1 : 0)
    readonly property int hearOn: Config.notifTimeout >= 15 ? 1 : 0
    readonly property int useOn: (Config.reduceMotion ? 1 : 0) + (GamingMode.active ? 1 : 0) + (Config.onScreenKeyboard ? 1 : 0)
        + (Config.tabletMode ? 1 : 0) + (Appearance.cursorSize > 24 ? 1 : 0)
    function countText(n) { return n === 0 ? Lang.t("Nothing on") : n === 1 ? Lang.t("1 aid is on") : Lang.t("%1 aids are on", n) }

    // ---- the three needs ----
    Grid {
        id: needs
        Layout.fillWidth: true
        columns: page.wide ? 3 : 1
        spacing: 12
        Repeater {
            model: [
                { t: Lang.t("Seeing"), i: "visibility", n: page.seeOn, v: "primary" },
                { t: Lang.t("Hearing"), i: "hearing", n: page.hearOn, v: "secondary" },
                { t: Lang.t("Using"), i: "touch_app", n: page.useOn, v: "tertiary" }
            ]
            M3.Card {
                id: nc
                required property var modelData
                required property int index
                width: (needs.width - needs.spacing * (needs.columns - 1)) / needs.columns
                height: 148
                variant: modelData.v
                radius: index === 0 ? M3.Md.cornerXXL : M3.Md.cornerXL
                Blob { x: 20; y: 20; size: 52; lobes: [9, 5, 8][nc.index]; fill: M3.Md.alpha(nc.ink, 0.15)
                    M3.Icon { anchors.centerIn: parent; size: 26; name: nc.modelData.i; filled: true; color: nc.ink } }
                Column {
                    x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 18
                    M3.Txt { role: "headlineSmall"; emphasized: true; text: nc.modelData.t; color: nc.ink }
                    M3.Txt { role: "bodyMedium"; text: page.countText(nc.modelData.n); color: nc.ink; opacity: 0.85 }
                }
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24
        rowSpacing: 32

        // ---- seeing ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Seeing") }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: sizes.implicitHeight + 40
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                Column {
                    id: sizes
                    x: 20; y: 20; width: parent.width - 40
                    spacing: 14
                    M3.Txt {
                        width: parent.width
                        wrapMode: Text.WordWrap
                        font.pixelSize: 16 * page.shellSizes[page.nearest(page.shellSizes, Config.uiScale)] / 0.75
                        text: Lang.t("This is how large text is in the bar, in menus and here in Settings.")
                    }
                    M3.Txt { role: "labelLarge"; text: Lang.t("Size of the shell") }
                    M3.Slider {
                        width: parent.width; trackHeight: 32; stops: 4; step: 1 / 3
                        value: page.nearest(page.shellSizes, Config.uiScale) / 3
                        labelOf: v => page.sizeNames[Math.round(v * 3)]
                        onMoved: v => { const i = Math.round(v * 3); if (page.shellSizes[i] !== Config.uiScale) Config.uiScale = page.shellSizes[i] }
                    }
                    M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                        text: Lang.t("Bar, panels and Settings. The shell restarts briefly.") }
                    M3.Txt { role: "labelLarge"; text: Lang.t("Text size in apps") }
                    M3.Segmented {
                        width: parent.width; fill: true
                        value: page.nearest(page.appSizes, page.textScale)
                        options: page.sizeNames.map((n, i) => ({ id: i, label: n }))
                        onPicked: id => page.setTextScale(page.appSizes[id])
                    }
                    M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                        text: Lang.t("Restart an app to see the new size.") }
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem { icon: "contrast"; accent: 0; lobes: 8; headline: Lang.t("High contrast"); toggle: true; checked: Config.highContrast
                    onClicked: Config.highContrast = !Config.highContrast }
                M3.ListItem {
                    visible: Access.canSee
                    icon: "zoom_in"; accent: 2; lobes: 5
                    headline: Lang.t("Magnifier")
                    supporting: Config.zoom > 1 ? Lang.t("%1× around the pointer", page.zoomText()) : "Super + Alt + Plus"
                    onClicked: Access.setZoom(Config.zoom > 1 ? 1 : 2)
                    trailing: Row {
                        spacing: 4
                        M3.IconButton { variant: "tonal"; icon: "remove"; enabled: Config.zoom > 1; onClicked: Access.zoomOut() }
                        M3.Txt { width: 48; horizontalAlignment: Text.AlignHCenter; anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; color: M3.Md.primary
                            text: Config.zoom > 1 ? page.zoomText() + "×" : Lang.t("Off") }
                        M3.IconButton { variant: "tonal"; icon: "add"; enabled: Config.zoom < 8; onClicked: Access.zoomIn() }
                    }
                }
                M3.ListItem {
                    icon: "record_voice_over"; accent: 4; lobes: 4
                    headline: Lang.t("Screen reader")
                    supporting: Access.hasReader ? (Keybinds.parts(Keybinds.combo("reader")).join(" + ") || "Super + Alt + O") : Lang.t("The screen reader needs the package “orca”.")
                    enabled: Access.hasReader
                    toggle: Access.hasReader; checked: Config.screenReader
                    onClicked: Config.screenReader = !Config.screenReader
                }
            }
            M3.Section { visible: Access.canSee; Layout.fillWidth: true; title: Lang.t("Colour filter") }
            Rectangle {
                visible: Access.canSee
                Layout.fillWidth: true
                implicitHeight: filterCol.implicitHeight + 40
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                Column {
                    id: filterCol
                    x: 20; y: 20; width: parent.width - 40
                    spacing: 14
                    // A strip of colours as the filter shows them.
                    Row {
                        spacing: 4
                        Repeater {
                            model: ["#E53935", "#FB8C00", "#FDD835", "#43A047", "#1E88E5", "#8E24AA"]
                            Rectangle {
                                required property string modelData
                                readonly property color c: Qt.color(modelData)
                                readonly property real grey: 0.3 * c.r + 0.59 * c.g + 0.11 * c.b
                                readonly property string f: Config.colourFilter
                                width: (filterCol.width - 20) / 6; height: 32; radius: 8
                                color: f === "grayscale" ? Qt.rgba(grey, grey, grey, 1)
                                     : f === "invert" ? Qt.rgba(1 - c.r, 1 - c.g, 1 - c.b, 1)
                                     : f === "deutan" || f === "protan" ? Qt.rgba((c.r + c.g) / 2, (c.r + c.g) / 2, c.b, 1)
                                     : f === "tritan" ? Qt.rgba(c.r, (c.g + c.b) / 2, (c.g + c.b) / 2, 1) : c
                                Behavior on color { ColorAnimation { duration: M3.Md.medium2 } }
                            }
                        }
                    }
                    Flow {
                        width: parent.width
                        spacing: 8
                        Repeater {
                            model: [
                                { value: "", label: Lang.t("None") },
                                { value: "deutan", label: Lang.t("Red-green (green weak)") },
                                { value: "protan", label: Lang.t("Red-green (red weak)") },
                                { value: "tritan", label: Lang.t("Blue-yellow") },
                                { value: "grayscale", label: Lang.t("Shades of grey") },
                                { value: "invert", label: Lang.t("Inverted colours") }
                            ]
                            M3.Chip {
                                required property var modelData
                                text: modelData.label
                                selected: Config.colourFilter === modelData.value
                                onClicked: Config.colourFilter = modelData.value
                            }
                        }
                    }
                    M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                        text: Lang.t("Changes the colours of the whole screen, for colour blindness or less glare. Screenshots keep the real colours.") }
                }
            }
        }

        // ---- hearing and using ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Hearing") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem { icon: "timer"; accent: 1; lobes: 9; headline: Lang.t("Notifications stay longer"); supporting: Lang.t("Popups remain for 15 seconds.")
                    toggle: true; checked: Config.notifTimeout >= 15; onClicked: Config.notifTimeout = Config.notifTimeout >= 15 ? 5 : 15 }
            }
            M3.Section { Layout.fillWidth: true; title: Lang.t("Using") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem { icon: "animation"; accent: 2; lobes: 4; headline: Lang.t("Reduce motion"); toggle: true; checked: Config.reduceMotion
                    onClicked: Config.reduceMotion = !Config.reduceMotion }
                M3.ListItem { icon: "blur_off"; accent: 5; lobes: 8; headline: Lang.t("Calm windows"); toggle: true; checked: GamingMode.active
                    onClicked: GamingMode.choose(GamingMode.active ? "off" : "always") }
                M3.ListItem {
                    icon: "keyboard"; accent: 0; lobes: 9
                    headline: Lang.t("On-screen keyboard")
                    supporting: Access.canType ? "" : Lang.t("The on-screen keyboard needs the package “wtype”.")
                    enabled: Access.canType
                    toggle: Access.canType; checked: Config.onScreenKeyboard
                    onClicked: Config.onScreenKeyboard = !Config.onScreenKeyboard
                }
                M3.ListItem { icon: "tablet"; accent: 1; lobes: 5; headline: Lang.t("Tablet mode")
                    supporting: Lang.t("Puts a keyboard button into the bar and lets you swipe between workspaces on a touch screen.")
                    toggle: true; checked: Config.tabletMode; onClicked: Config.tabletMode = !Config.tabletMode }
            }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: pointerCol.implicitHeight + 40
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                Column {
                    id: pointerCol
                    x: 20; y: 20; width: parent.width - 40
                    spacing: 12
                    M3.Txt { role: "labelLarge"; text: Lang.t("Mouse pointer size") }
                    M3.Segmented {
                        width: parent.width; fill: true
                        value: Appearance.cursorSize
                        options: [24, 32, 48, 64].map((v, i) => ({ id: v, label: page.sizeNames[i] }))
                        onPicked: id => Appearance.setCursor(Appearance.cursorTheme || "Voidline", id)
                    }
                    M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                        text: Lang.t("Easier to find on a large or bright screen.") }
                }
            }
        }
    }
}
