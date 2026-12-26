import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The two panels every style has (the launcher and quick settings), drawn
// for the desktop preview of Settings > Styles > Desktop, where each style
// puts them:
//   launcher  Voidline top-centre, attached to the bar (6 columns)
//             Windows  bottom-centre over the taskbar (5 columns), turned
//                      upside down so the search sits by the Start button
//             macOS    the middle of the screen (6 columns)
//   quick     top-right (Voidline attached), bottom-right on Windows; 420 wide
// A picture: the toggles remember clicks, nothing is switched for real.
Item {
    id: p
    property var desk                 // the DeskPreview
    property string which: "launcher" // launcher | quick
    readonly property var pal: M3.Md.barPal
    readonly property bool attached: desk.voidline
    // An attached panel is part of the bar: its colour and ink. A floating
    // one is a surface of its own.
    readonly property color bg: attached ? M3.Md.alpha(pal.bg, pal.a) : M3.Md.alpha(M3.Md.surfaceContainer, M3.Md.barTone === "glass" ? 0.86 : 1)
    readonly property color ink: attached ? pal.ink : M3.Md.surfaceInk
    readonly property color inkVar: attached ? pal.inkVar : M3.Md.surfaceVariantInk
    readonly property color chip: attached ? pal.chip : M3.Md.surfaceContainerHighest
    anchors.fill: parent

    SystemClock { id: clock; precision: SystemClock.Minutes }

    readonly property var apps: [
        { i: "folder", t: Lang.t("Files"), a: 1 }, { i: "public", t: Lang.t("Browser"), a: 3, pin: true }, { i: "terminal", t: Lang.t("Terminal"), a: 0, pin: true },
        { i: "music_note", t: Lang.t("Music"), a: 2 }, { i: "sports_esports", t: "Steam", a: 4 }, { i: "photo_library", t: Lang.t("Photos"), a: 5 },
        { i: "settings", t: Lang.t("Settings"), a: 0 }, { i: "calculate", t: Lang.t("Calculator"), a: 2 }, { i: "calendar_month", t: Lang.t("Calendar"), a: 3 },
        { i: "edit_note", t: Lang.t("Editor"), a: 1 }, { i: "mail", t: Lang.t("Mail"), a: 4 }, { i: "chat", t: Lang.t("Chat"), a: 5 },
        { i: "videocam", t: "OBS", a: 3 }, { i: "map", t: Lang.t("Maps"), a: 2 }, { i: "schedule", t: Lang.t("Clock"), a: 0 },
        { i: "download", t: Lang.t("Downloads"), a: 1 }, { i: "photo_camera", t: Lang.t("Camera"), a: 4 }, { i: "sticky_note_2", t: Lang.t("Notes"), a: 5 }
    ]
    // the concave corner where an attached panel meets the bar
    component Notch: Canvas {
        property bool onLeft: true
        property color c: p.bg
        width: 24; height: 24
        onCChanged: requestPaint()
        onPaint: {
            const g = getContext("2d"); g.reset(); g.fillStyle = c; g.beginPath()
            if (onLeft) { g.moveTo(0, 0); g.lineTo(24, 0); g.lineTo(24, 24); g.arc(0, 24, 24, 0, -Math.PI / 2, true) }
            else { g.moveTo(24, 0); g.lineTo(0, 0); g.lineTo(0, 24); g.arc(24, 24, 24, Math.PI, -Math.PI / 2, false) }
            g.closePath(); g.fill()
        }
    }

    // ============================ launcher ============================
    Rectangle {
        id: ln
        visible: p.which === "launcher"
        readonly property bool win: p.desk.windows
        readonly property int cols: win ? 5 : 6
        width: win ? 560 : 700
        height: lcol.height + 40
        x: (p.width - width) / 2
        y: p.attached ? p.desk.roomTop
           : win ? p.height - p.desk.roomBottom - 10 - height
           : (p.height - height) / 2
        color: p.bg
        radius: M3.Md.cornerXL
        topLeftRadius: p.attached ? 0 : M3.Md.cornerXL; topRightRadius: p.attached ? 0 : M3.Md.cornerXL
        border.width: p.attached ? 0 : 1; border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)
        Notch { visible: p.attached; x: -24; onLeft: true }
        Notch { visible: p.attached; x: ln.width; onLeft: false }

        // the parts, in the shell's order; on Windows the other way round
        Component { id: lSearch
            Rectangle {
                width: lcol.width; height: 56; radius: 28
                color: p.chip
                border.width: 2; border.color: M3.Md.primary        // it has the focus when the launcher opens
                M3.Icon { id: si; x: 20; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 24; color: M3.Md.primary }
                Rectangle { x: si.x + 38; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 24; radius: 1; color: M3.Md.primary }
                M3.Txt { x: si.x + 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 20; elide: Text.ElideRight
                    role: "bodyLarge"; color: p.inkVar; text: Lang.t("Apps, settings, files – or a sum") }
            } }
        Component { id: lTabs
            Row {
                spacing: 8
                Repeater {
                    model: [{ i: "apps", t: Lang.t("Apps"), n: Apps.listed.length, on: true }, { i: "sports_esports", t: Lang.t("Games"), n: Games.steam.length }]
                    Rectangle {
                        id: tab
                        required property var modelData
                        width: tr.width + 28; height: 40
                        radius: modelData.on ? 14 : 20
                        color: modelData.on ? M3.Md.secondaryContainer : "transparent"
                        border.width: modelData.on ? 0 : 1; border.color: M3.Md.alpha(p.inkVar, 0.35)
                        Row { id: tr; anchors.centerIn: parent; spacing: 8
                            M3.Icon { name: tab.modelData.i; size: 18; filled: !!tab.modelData.on; anchors.verticalCenter: parent.verticalCenter
                                color: tab.modelData.on ? M3.Md.secondaryContainerInk : p.inkVar }
                            M3.Txt { role: "labelLarge"; emphasized: !!tab.modelData.on; text: tab.modelData.t; anchors.verticalCenter: parent.verticalCenter
                                color: tab.modelData.on ? M3.Md.secondaryContainerInk : p.inkVar }
                            Rectangle { width: Math.max(22, cn.width + 10); height: 22; radius: 11; anchors.verticalCenter: parent.verticalCenter
                                color: tab.modelData.on ? M3.Md.secondaryContainerInk : p.chip
                                M3.Txt { id: cn; anchors.centerIn: parent; role: "labelSmall"; emphasized: true; text: tab.modelData.n
                                    color: tab.modelData.on ? M3.Md.secondaryContainer : p.inkVar } } }
                    }
                }
            } }
        Component { id: lGrid
            Grid {
                columns: ln.cols
                readonly property real cw: lcol.width / ln.cols
                Repeater {
                    model: p.apps.slice(0, ln.cols * 3)
                    Item {
                        id: cell
                        required property var modelData
                        required property int index
                        width: parent.cw; height: 112
                        // the highlighted app: a tonal cell, its corners
                        // tighter than the panel's (shape follows state)
                        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: M3.Md.cornerL
                            visible: cell.index === 0; color: M3.Md.secondaryContainer }
                        M3.Icon { visible: !!cell.modelData.pin; anchors { right: parent.right; top: parent.top; margins: 10 }
                            name: "keep"; filled: true; size: 14; color: M3.Md.primary }
                        Column {
                            anchors.centerIn: parent; spacing: 10
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 52; height: 52; radius: 17
                                color: M3.Md.accent(cell.modelData.a)
                                scale: cell.index === 0 ? 1.06 : 1
                                M3.Icon { anchors.centerIn: parent; name: cell.modelData.i; size: 28; filled: true; color: M3.Md.accentInk(cell.modelData.a) }
                            }
                            M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; text: cell.modelData.t
                                emphasized: cell.index === 0
                                color: cell.index === 0 ? M3.Md.secondaryContainerInk : p.ink }
                        }
                    }
                }
            } }
        Component { id: lFoot
            // no user bar: a quiet row with the same icon buttons as the
            // quick settings head, and a way to the apps page
            Item {
                width: lcol.width; height: 48
                M3.Button { anchors.verticalCenter: parent.verticalCenter; variant: "text"; icon: "tune"; text: Lang.t("Manage apps") }
                Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 4
                    M3.IconButton { icon: "settings"; variant: "tonal" }
                    M3.IconButton { icon: "lock"; variant: "tonal" }
                    M3.IconButton { icon: "power_settings_new"; variant: "filled"; restRadius: M3.Md.cornerM } }
            } }
        Column {
            id: lcol
            x: 20; y: 20; width: ln.width - 40
            spacing: 14
            Repeater {
                model: ln.win ? [lFoot, lGrid, lTabs, lSearch] : [lSearch, lTabs, lGrid, lFoot]
                Loader { required property var modelData; sourceComponent: modelData }
            }
        }
    }

    // ============================ quick settings ============================
    // Built from the same parts as the settings pages: tiles like the home
    // page's cards (shaped icon, title, state, switch), toggle buttons that
    // square off when on, the expressive Slider, a ListGroup for messages.
    Rectangle {
        id: qs
        visible: p.which === "quick"
        width: 420
        height: qcol.height + 32
        x: p.width - width - (p.attached ? 6 : 12)
        y: p.attached ? p.desk.roomTop : p.desk.windows ? p.height - p.desk.roomBottom - 10 - height : 34 + 8
        color: p.attached ? p.bg : M3.Md.alpha(M3.Md.surfaceContainerLow, M3.Md.barTone === "glass" ? 0.88 : 1)
        radius: M3.Md.cornerXL
        topLeftRadius: p.attached ? 0 : M3.Md.cornerXL; topRightRadius: p.attached ? 0 : M3.Md.cornerXL
        border.width: p.attached ? 0 : 1; border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)
        Notch { visible: p.attached; x: -24; onLeft: true; c: qs.color }

        // what the picture remembers while you click around
        property var on: ({ wifi: true, bt: true, dnd: false, dark: true, night: false, awake: false, mic: true, game: false })
        function flip(k) { const o = Object.assign({}, on); o[k] = !o[k]; on = o }

        Column {
            id: qcol
            x: 16; y: 16; width: qs.width - 32
            spacing: 12

            // ---- head: the time, the day; settings, lock, power ----
            Item {
                width: parent.width; height: 64
                Column { x: 6; anchors.verticalCenter: parent.verticalCenter
                    M3.Txt { role: "headlineLarge"; emphasized: true; text: Qt.formatTime(clock.date, Config.clock24h === false ? "h:mm AP" : "HH:mm"); color: p.ink }
                    M3.Txt { role: "labelLarge"; text: Lang.date(clock.date, Lang.t("dddd, d MMMM")); color: p.inkVar } }
                Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 4
                    M3.IconButton { icon: "settings"; variant: "tonal" }
                    M3.IconButton { icon: "lock"; variant: "tonal" }
                    M3.IconButton { icon: "power_settings_new"; variant: "filled"; restRadius: M3.Md.cornerM } }
            }

            // ---- connections: two cards like on the home page ----
            Row {
                spacing: 8
                Repeater {
                    model: [{ k: "wifi", i: "wifi", off: "wifi_off", t: Lang.t("Wi-Fi"), s: Lang.t("Connected"), l: 8 },
                            { k: "bt", i: "bluetooth", off: "bluetooth_disabled", t: "Bluetooth", s: Lang.t("Headset connected"), l: 5 }]
                    M3.Interactive {
                        id: ct
                        required property var modelData
                        readonly property bool isOn: !!qs.on[modelData.k]
                        width: (qcol.width - 8) / 2; height: 112
                        restRadius: M3.Md.cornerXL; pressedRadius: M3.Md.cornerL
                        color: isOn ? M3.Md.primaryContainer : M3.Md.surfaceContainerHigh
                        ink: isOn ? M3.Md.primaryContainerInk : M3.Md.surfaceInk
                        onClicked: qs.flip(modelData.k)
                        Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                        Blob { x: 14; y: 14; size: 44; lobes: ct.modelData.l
                            fill: ct.isOn ? M3.Md.primary : M3.Md.surfaceContainerHighest
                            M3.Icon { anchors.centerIn: parent; name: ct.isOn ? ct.modelData.i : ct.modelData.off; size: 22; filled: true
                                color: ct.isOn ? M3.Md.primaryInk : M3.Md.surfaceVariantInk } }
                        M3.Switch { anchors { right: parent.right; top: parent.top; margins: 14 } checked: ct.isOn; enabled: false }
                        Column { x: 16; anchors { bottom: parent.bottom; bottomMargin: 14 } width: parent.width - 32
                            M3.Txt { width: parent.width; role: "titleSmall"; emphasized: true; text: ct.modelData.t; color: ct.ink }
                            M3.Txt { width: parent.width; role: "bodySmall"; text: ct.isOn ? ct.modelData.s : Lang.t("Off"); elide: Text.ElideRight; color: ct.ink; opacity: 0.8 } }
                    }
                }
            }

            // ---- toggles: round when off, squared off and filled when on ----
            Grid {
                id: tg
                columns: 4
                columnSpacing: 8; rowSpacing: 10
                readonly property real cw: (qcol.width - 3 * columnSpacing) / 4
                Repeater {
                    model: [
                        { k: "dnd", i: "do_not_disturb_on", t: Lang.t("Do not disturb") }, { k: "dark", i: "dark_mode", t: Lang.t("Dark") },
                        { k: "night", i: "nightlight", t: Lang.t("Night light") }, { k: "awake", i: "coffee", t: Lang.t("Stay awake") },
                        { k: "mic", i: "mic", off: "mic_off", t: Lang.t("Microphone") }, { k: "game", i: "sports_esports", t: Lang.t("Game mode") },
                        { k: "", i: "colorize", t: Lang.t("Colour picker") }, { k: "", i: "keyboard", t: Lang.t("Keyboard") }
                    ]
                    Column {
                        id: tb
                        required property var modelData
                        readonly property bool isOn: modelData.k !== "" && !!qs.on[modelData.k]
                        width: tg.cw; spacing: 6
                        M3.Interactive {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: tg.cw; height: 56
                            restRadius: tb.isOn ? M3.Md.cornerL : 28; pressedRadius: M3.Md.cornerM
                            color: tb.isOn ? M3.Md.primary : (p.attached ? p.chip : M3.Md.surfaceContainerHighest)
                            ink: tb.isOn ? M3.Md.primaryInk : p.ink
                            onClicked: if (tb.modelData.k) qs.flip(tb.modelData.k)
                            Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                            M3.Icon { anchors.centerIn: parent; size: 24; filled: tb.isOn
                                name: !tb.isOn && tb.modelData.off ? tb.modelData.off : tb.modelData.i
                                color: tb.isOn ? M3.Md.primaryInk : p.ink }
                        }
                        M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "labelMedium"; text: tb.modelData.t
                            emphasized: tb.isOn; color: tb.isOn ? p.ink : p.inkVar; elide: Text.ElideRight }
                    }
                }
            }

            // ---- sliders: the expressive slider of the settings pages ----
            Rectangle {
                width: qcol.width; height: sl.height + 20
                radius: M3.Md.cornerXL
                color: p.attached ? M3.Md.alpha(p.chip, 0.6) : M3.Md.surfaceContainer
                Column {
                    id: sl
                    x: 14; y: 10; width: parent.width - 28
                    Repeater {
                        model: [{ i: "volume_up", t: Lang.t("Volume"), v: 0.62 }, { i: "light_mode", t: Lang.t("Brightness"), v: 0.8 }]
                        Item {
                            id: lv
                            required property var modelData
                            property real v: modelData.v
                            width: sl.width; height: 64
                            M3.Txt { y: 2; x: 2; role: "labelLarge"; text: lv.modelData.t; color: p.inkVar }
                            M3.Icon { y: 30; name: lv.modelData.i; size: 22; filled: true; color: p.ink }
                            M3.Slider { x: 34; y: 18; width: parent.width - 34; trackHeight: 32; value: lv.v; onMoved: v => lv.v = v }
                        }
                    }
                }
            }

            // ---- capture: a split button ----
            Row {
                spacing: 2
                M3.Button { width: (qcol.width - 2) / 2 - 28; variant: "tonal"; size: "medium"; icon: "screenshot_region"; text: Lang.t("Screenshot")
                    restRadius: 28; topRightRadius: 6; bottomRightRadius: 6 }
                M3.Button { width: (qcol.width - 2) / 2 + 28; variant: "filled"; size: "medium"; icon: "radio_button_checked"; text: Lang.t("Record")
                    restRadius: 28; topLeftRadius: 6; bottomLeftRadius: 6 }
            }

            // ---- notifications: a list group, like every settings list ----
            M3.ListGroup {
                width: qcol.width
                title: Lang.t("Notifications")
                action: Lang.t("Clear all")
                M3.ListItem { width: parent?.width ?? 0; icon: "system_update"; accent: 0; lobes: 8; headline: Lang.t("Updates ready"); supporting: Lang.t("System · 12 packages"); value: Lang.t("5 min") }
                M3.ListItem { width: parent?.width ?? 0; icon: "download_done"; accent: 2; lobes: 5; headline: Lang.t("Download finished"); supporting: Lang.t("Browser · Project.zip"); value: Lang.t("18 min") }
            }
        }
    }
}
