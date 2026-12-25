import QtQuick
import qs.widgets

// The two panels every style has, as the shell has them now
// (panels/Launcher.qml, panels/QuickSettings.qml), redone in Material 3
// Expressive. Same parts, same order; tidier shapes and colours. Placed
// where Style.qml puts them:
//   launcher  Voidline top-centre, attached to the bar (6 columns)
//             Windows  bottom-centre over the taskbar (5 columns), turned
//                      upside down so the search sits by the Start button
//             macOS    the middle of the screen (6 columns)
//   quick     top-right (Voidline attached), bottom-right on Windows; 420 wide
Item {
    id: p
    property var desk                 // the DesktopMock
    property string which: "launcher" // launcher | quick
    readonly property var pal: desk.pal
    readonly property bool attached: desk.voidline
    // An attached panel is part of the bar: its colour and ink. A floating
    // one is a surface of its own.
    readonly property color bg: attached ? Md.alpha(pal.bg, pal.a) : Md.alpha(Md.surfaceContainer, Proto.barTone === "glass" ? 0.86 : 1)
    readonly property color ink: attached ? pal.ink : Md.surfaceInk
    readonly property color inkVar: attached ? pal.inkVar : Md.surfaceVariantInk
    readonly property color chip: attached ? pal.chip : Md.surfaceContainerHighest
    readonly property color well: attached ? Md.alpha(pal.chip, 0.55) : Md.surfaceContainerHigh
    anchors.fill: parent

    readonly property var apps: [
        { i: "folder", t: Proto.t("Dateien"), a: 1 }, { i: "public", t: "Browser", a: 3, pin: true }, { i: "terminal", t: "Terminal", a: 0, pin: true },
        { i: "music_note", t: Proto.t("Musik"), a: 2 }, { i: "sports_esports", t: "Steam", a: 4 }, { i: "photo_library", t: Proto.t("Fotos"), a: 5 },
        { i: "settings", t: Proto.t("Einstellungen"), a: 0 }, { i: "calculate", t: Proto.t("Rechner"), a: 2 }, { i: "calendar_month", t: Proto.t("Kalender"), a: 3 },
        { i: "edit_note", t: "Editor", a: 1 }, { i: "mail", t: "Mail", a: 4 }, { i: "chat", t: "Chat", a: 5 },
        { i: "videocam", t: "OBS", a: 3 }, { i: "map", t: Proto.t("Karten"), a: 2 }, { i: "schedule", t: Proto.t("Uhr"), a: 0 },
        { i: "download", t: "Downloads", a: 1 }, { i: "photo_camera", t: Proto.t("Kamera"), a: 4 }, { i: "sticky_note_2", t: Proto.t("Notizen"), a: 5 }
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
        radius: Md.cornerXL
        topLeftRadius: p.attached ? 0 : Md.cornerXL; topRightRadius: p.attached ? 0 : Md.cornerXL
        border.width: p.attached ? 0 : 1; border.color: Md.alpha(Md.outlineVariant, 0.6)
        Notch { visible: p.attached; x: -24; onLeft: true }
        Notch { visible: p.attached; x: ln.width; onLeft: false }

        // the parts, in the shell's order; on Windows the other way round
        Component { id: lSearch
            Rectangle {
                width: lcol.width; height: 56; radius: 28
                color: p.chip
                border.width: 2; border.color: Md.primary        // it has the focus when the launcher opens
                Icon { id: si; x: 20; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 24; color: Md.primary }
                Rectangle { x: si.x + 38; anchors.verticalCenter: parent.verticalCenter; width: 2; height: 24; radius: 1; color: Md.primary }
                Txt { x: si.x + 46; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 20; elide: Text.ElideRight
                    role: "bodyLarge"; color: p.inkVar; text: Proto.t("Apps, Einstellungen, Dateien – oder rechnen") }
            } }
        Component { id: lTabs
            Row {
                spacing: 8
                Repeater {
                    model: [{ i: "apps", t: "Apps", n: 64, on: true }, { i: "sports_esports", t: Proto.t("Spiele"), n: 12 }]
                    Rectangle {
                        required property var modelData
                        width: tr.width + 28; height: 40
                        radius: modelData.on ? 14 : 20
                        color: modelData.on ? Md.secondaryContainer : "transparent"
                        border.width: modelData.on ? 0 : 1; border.color: Md.alpha(p.inkVar, 0.35)
                        Row { id: tr; anchors.centerIn: parent; spacing: 8
                            Icon { name: parent.parent.modelData.i; size: 18; filled: !!parent.parent.modelData.on; anchors.verticalCenter: parent.verticalCenter
                                color: parent.parent.modelData.on ? Md.secondaryContainerInk : p.inkVar }
                            Txt { role: "labelLarge"; emphasized: !!parent.parent.modelData.on; text: parent.parent.modelData.t; anchors.verticalCenter: parent.verticalCenter
                                color: parent.parent.modelData.on ? Md.secondaryContainerInk : p.inkVar }
                            Rectangle { width: Math.max(22, cn.width + 10); height: 22; radius: 11; anchors.verticalCenter: parent.verticalCenter
                                color: parent.parent.modelData.on ? Md.secondaryContainerInk : p.chip
                                Txt { id: cn; anchors.centerIn: parent; role: "labelSmall"; emphasized: true; text: parent.parent.parent.modelData.n
                                    color: parent.parent.parent.modelData.on ? Md.secondaryContainer : p.inkVar } } }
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
                        required property var modelData
                        required property int index
                        width: parent.cw; height: 112
                        // the highlighted app: a tonal cell, its corners
                        // tighter than the panel's (shape follows state)
                        Rectangle { anchors.fill: parent; anchors.margins: 2; radius: Md.cornerLI
                            visible: parent.index === 0; color: Md.secondaryContainer }
                        Icon { visible: !!parent.modelData.pin; anchors { right: parent.right; top: parent.top; margins: 10 }
                            name: "keep"; filled: true; size: 14; color: Md.primary }
                        Column {
                            anchors.centerIn: parent; spacing: 10
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 52; height: 52; radius: 17
                                color: Md.accent(parent.parent.modelData.a)
                                scale: parent.parent.index === 0 ? 1.06 : 1
                                Icon { anchors.centerIn: parent; name: parent.parent.parent.modelData.i; size: 28; filled: true; color: Md.accentInk(parent.parent.parent.modelData.a) }
                            }
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; text: parent.parent.modelData.t
                                emphasized: parent.parent.index === 0
                                color: parent.parent.index === 0 ? Md.secondaryContainerInk : p.ink }
                        }
                    }
                }
            } }
        Component { id: lFoot
            // no user bar: a quiet row with the same icon buttons as the
            // quick settings head, and a way to the apps page
            Item {
                width: lcol.width; height: 48
                Button { anchors.verticalCenter: parent.verticalCenter; variant: "text"; icon: "tune"; text: Proto.t("Apps verwalten") }
                Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 4
                    IconButton { icon: "settings"; variant: "tonal"; tip: Proto.t("Einstellungen") }
                    IconButton { icon: "lock"; variant: "tonal"; tip: Proto.t("Sperren") }
                    IconButton { icon: "power_settings_new"; variant: "filled"; tip: Proto.t("Ausschalten"); restRadius: Md.cornerM } }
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
        color: p.attached ? p.bg : Md.alpha(Md.surfaceContainerLow, Proto.barTone === "glass" ? 0.88 : 1)
        radius: Md.cornerXL
        topLeftRadius: p.attached ? 0 : Md.cornerXL; topRightRadius: p.attached ? 0 : Md.cornerXL
        border.width: p.attached ? 0 : 1; border.color: Md.alpha(Md.outlineVariant, 0.6)
        Notch { visible: p.attached; x: -24; onLeft: true; c: qs.color }

        // what the mock remembers while you click around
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
                    Txt { role: "headlineLarge"; emphasized: true; text: "18:42"; color: p.ink }
                    Txt { role: "labelLarge"; text: Proto.t("Freitag, 18. Dezember"); color: p.inkVar } }
                Row { anchors { right: parent.right; verticalCenter: parent.verticalCenter } spacing: 4
                    IconButton { icon: "settings"; variant: "tonal"; tip: Proto.t("Einstellungen") }
                    IconButton { icon: "lock"; variant: "tonal"; tip: Proto.t("Sperren") }
                    IconButton { icon: "power_settings_new"; variant: "filled"; tip: Proto.t("Ausschalten"); restRadius: Md.cornerM } }
            }

            // ---- connections: two cards like on the home page ----
            Row {
                spacing: 8
                Repeater {
                    model: [{ k: "wifi", i: "wifi", off: "wifi_off", t: Proto.t("WLAN"), s: Proto.t("Verbunden"), a: 0, l: 8 },
                            { k: "bt", i: "bluetooth", off: "bluetooth_disabled", t: "Bluetooth", s: Proto.t("Headset verbunden"), a: 3, l: 5 }]
                    Interactive {
                        id: ct
                        required property var modelData
                        readonly property bool isOn: !!qs.on[modelData.k]
                        width: (qcol.width - 8) / 2; height: 112
                        restRadius: Md.cornerXL; pressedRadius: Md.cornerL
                        color: isOn ? Md.primaryContainer : Md.surfaceContainerHigh
                        ink: isOn ? Md.primaryContainerInk : Md.surfaceInk
                        onClicked: qs.flip(modelData.k)
                        Behavior on color { ColorAnimation { duration: Md.short4 } }
                        Blob { x: 14; y: 14; size: 44; lobes: ct.modelData.l
                            fill: ct.isOn ? Md.primary : Md.surfaceContainerHighest
                            Icon { anchors.centerIn: parent; name: ct.isOn ? ct.modelData.i : ct.modelData.off; size: 22; filled: true
                                color: ct.isOn ? Md.primaryInk : Md.surfaceVariantInk } }
                        Switch { anchors { right: parent.right; top: parent.top; margins: 14 } checked: ct.isOn; interactive: false }
                        Column { x: 16; anchors { bottom: parent.bottom; bottomMargin: 14 } width: parent.width - 32
                            Txt { width: parent.width; role: "titleSmall"; emphasized: true; text: ct.modelData.t; color: ct.ink }
                            Txt { width: parent.width; role: "bodySmall"; text: ct.isOn ? ct.modelData.s : Proto.t("Aus"); elide: Text.ElideRight; color: ct.ink; opacity: 0.8 } }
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
                        { k: "dnd", i: "do_not_disturb_on", t: Proto.t("Nicht stören") }, { k: "dark", i: "dark_mode", t: Proto.t("Dunkel") },
                        { k: "night", i: "nightlight", t: Proto.t("Nachtlicht") }, { k: "awake", i: "coffee", t: Proto.t("Wach bleiben") },
                        { k: "mic", i: "mic", off: "mic_off", t: Proto.t("Mikrofon") }, { k: "game", i: "sports_esports", t: Proto.t("Spielmodus") },
                        { k: "", i: "colorize", t: Proto.t("Farbpipette") }, { k: "", i: "keyboard", t: Proto.t("Tastatur") }
                    ]
                    Column {
                        id: tb
                        required property var modelData
                        readonly property bool isOn: modelData.k !== "" && !!qs.on[modelData.k]
                        width: tg.cw; spacing: 6
                        Interactive {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: tg.cw; height: 56
                            restRadius: tb.isOn ? Md.cornerL : 28; pressedRadius: Md.cornerM
                            color: tb.isOn ? Md.primary : Md.alpha(p.attached ? p.chip : Md.surfaceContainerHighest, 1)
                            ink: tb.isOn ? Md.primaryInk : p.ink
                            onClicked: if (tb.modelData.k) qs.flip(tb.modelData.k)
                            Behavior on color { ColorAnimation { duration: Md.short4 } }
                            Icon { anchors.centerIn: parent; size: 24; filled: tb.isOn
                                name: !tb.isOn && tb.modelData.off ? tb.modelData.off : tb.modelData.i
                                color: tb.isOn ? Md.primaryInk : p.ink }
                        }
                        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "labelMedium"; text: tb.modelData.t
                            emphasized: tb.isOn; color: tb.isOn ? p.ink : p.inkVar; elide: Text.ElideRight }
                    }
                }
            }

            // ---- sliders: the expressive slider of the settings pages ----
            Rectangle {
                width: qcol.width; height: sl.height + 20
                radius: Md.cornerXL
                color: p.attached ? Md.alpha(p.chip, 0.6) : Md.surfaceContainer
                Column {
                    id: sl
                    x: 14; y: 10; width: parent.width - 28
                    Repeater {
                        model: [{ i: "volume_up", t: Proto.t("Lautstärke · Headset"), v: 0.62 }, { i: "light_mode", t: Proto.t("Helligkeit · PD156"), v: 0.8 }]
                        Item {
                            id: lv
                            required property var modelData
                            property real v: modelData.v
                            width: sl.width; height: 64
                            Txt { y: 2; x: 2; role: "labelLarge"; text: lv.modelData.t; color: p.inkVar }
                            Icon { y: 30; name: lv.modelData.i; size: 22; filled: true; color: p.ink }
                            Slider { x: 34; y: 18; width: parent.width - 34; trackHeight: 32; value: lv.v; onMoved: v => lv.v = v }
                        }
                    }
                }
            }

            // ---- capture: a split button ----
            Row {
                spacing: 2
                Button { width: (qcol.width - 2) / 2 - 28; variant: "tonal"; size: "medium"; icon: "screenshot_region"; text: "Screenshot"
                    restRadius: 28; topRightRadius: 6; bottomRightRadius: 6 }
                Button { width: (qcol.width - 2) / 2 + 28; variant: "filled"; size: "medium"; icon: "radio_button_checked"; text: Proto.t("Aufnehmen")
                    restRadius: 28; topLeftRadius: 6; bottomLeftRadius: 6 }
            }

            // ---- notifications: a list group, like every settings list ----
            ListGroup {
                width: qcol.width
                title: Proto.t("Benachrichtigungen")
                action: Proto.t("Alle löschen")
                ListItem { icon: "system_update"; accent: 0; lobes: 8; headline: Proto.t("Updates bereit"); supporting: Proto.t("System · 12 Pakete"); value: Proto.t("5 Min.") }
                ListItem { icon: "download_done"; accent: 2; lobes: 5; headline: Proto.t("Download fertig"); supporting: "Browser · Projekt.zip"; value: Proto.t("18 Min.") }
            }
        }
    }
}
