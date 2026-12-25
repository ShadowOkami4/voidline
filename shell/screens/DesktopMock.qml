import QtQuick
import qs.widgets

// A desktop of one style at real size (pixels as on a screen), drawn in the
// prototype's palette over the real wallpaper. Proportions from Style.qml:
//   Voidline  bar 44 × size, frame 6, frame radius 22 (NewBar + BarKit)
//   Windows   taskbar 42 / 52 / 64, or three floating pills; Windows 11's
//             layout in Material 3: tonal surfaces instead of Mica, an
//             active-indicator pill instead of the underline, shaped icons
//   macOS     menu bar 34, floating dock 68 (or hidden)
// Every colour is an Md role; the bar takes Md.bar(style, tone, opacity).
Item {
    id: d
    property string style: "voidline"
    property string variant: "normal"
    property bool window: true
    property bool panels: true      // off in the small previews
    width: 1920; height: 1200
    clip: true

    readonly property var pal: Md.bar(style, Proto.barTone, Proto.barAlpha)
    readonly property bool voidline: style === "voidline"
    readonly property bool windows: style === "windows"
    readonly property bool macos: style === "macos"
    readonly property bool pills: windows && variant === "pills"
    readonly property real vScale: ({ small: 0.84, normal: 1, big: 1.2 })[variant] ?? 1
    readonly property string wSize: Proto.winSize
    readonly property int taskH: ({ small: 42, normal: 52, big: 64 })[wSize]
    readonly property int cell: ({ small: 36, normal: 44, big: 54 })[wSize]
    readonly property int icon: ({ small: 22, normal: 28, big: 34 })[wSize]
    // room the chrome takes: top, bottom
    readonly property real roomTop: voidline ? Math.round(44 * vScale) : macos ? 34 : 0
    readonly property real roomBottom: windows ? (pills ? taskH + 12 : taskH) : macos && variant !== "hidden" ? 68 + 12 : voidline ? 6 : 0

    // ---- wallpaper ----
    Image {
        anchors.fill: parent
        source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1920
        asynchronous: true; cache: true
    }

    // ---- an app window: a file manager ----
    Rectangle {
        id: win
        visible: d.window
        // drawn for a 1920 px screen and scaled with the screen, while the
        // bars keep their pixel size: in a small preview they read larger
        width: 1040; height: 640
        scale: Math.min(1, d.width / 1920)
        transformOrigin: Item.Center
        x: (d.width - width) / 2 + (d.macos ? -60 * scale : 0)
        y: d.roomTop + (d.height - d.roomTop - d.roomBottom - height) / 2
        radius: d.windows ? 12 : Md.cornerL
        color: Md.surface
        border.width: 1; border.color: Md.alpha(Md.outline, 0.25)
        // title row
        Item {
            id: title
            width: parent.width; height: d.windows ? 44 : 52
            Txt { x: d.windows ? 20 : (parent.width - width) / 2; anchors.verticalCenter: parent.verticalCenter
                role: "titleSmall"; emphasized: true; text: Proto.t("Dateien") }
            // window buttons: macOS lights left, harmonized; others right
            Row {
                visible: d.macos
                x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Repeater { model: ["#FF5F57", "#FEBC2E", "#28C840"]
                    Rectangle { required property string modelData; width: 13; height: 13; radius: 6.5; color: Md.harmonize(modelData) } }
            }
            Row {
                visible: d.voidline
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 8
                Repeater { model: ["remove", "crop_square", "close"]
                    Rectangle { required property string modelData; required property int index
                        width: 28; height: 28; radius: 14; color: index === 2 ? Md.primaryContainer : Md.surfaceContainerHigh
                        Icon { anchors.centerIn: parent; name: parent.modelData; size: 16; color: index === 2 ? Md.primaryContainerInk : Md.surfaceVariantInk } } }
            }
            Row {
                visible: d.windows
                anchors { right: parent.right; top: parent.top }
                Repeater { model: ["remove", "crop_square", "close"]
                    Rectangle { required property string modelData; required property int index
                        width: 48; height: title.height
                        topRightRadius: index === 2 ? win.radius : 0
                        color: "transparent"
                        Icon { anchors.centerIn: parent; name: parent.modelData; size: 17; color: Md.surfaceInk } } }
            }
        }
        // sidebar
        Column {
            x: 12; y: title.height + 4
            spacing: 4
            Repeater {
                model: [["home", Proto.t("Persönlich")], ["description", Proto.t("Dokumente")], ["image", Proto.t("Bilder")], ["download", "Downloads"], ["music_note", Proto.t("Musik")]]
                Rectangle {
                    required property var modelData
                    required property int index
                    width: 220; height: 44; radius: 22
                    color: index === 0 ? Md.secondaryContainer : "transparent"
                    Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; name: modelData[0]; size: 22; filled: index === 0; color: index === 0 ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                    Txt { x: 52; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: modelData[1]; color: index === 0 ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                }
            }
        }
        Rectangle {   // content
            x: 244; y: title.height
            width: parent.width - 256; height: parent.height - title.height - 12
            radius: Md.cornerL
            color: Md.surfaceContainerLow
            Grid {
                x: 20; y: 20
                columns: 5; spacing: 16
                Repeater {
                    model: [Proto.t("Projekte"), Proto.t("Musik"), Proto.t("Fotos"), Proto.t("Spiele"), Proto.t("Notizen"), Proto.t("Urlaub.png"), "Steam", "Backups", "Videos", "Arch"]
                    Column {
                        required property string modelData
                        required property int index
                        spacing: 6
                        Rectangle {
                            width: 136; height: 96; radius: Md.cornerL
                            color: index === 5 ? Md.primaryContainer : Md.surfaceContainerHigh
                            border.width: index === 5 ? 3 : 0; border.color: Md.primary
                            Icon { anchors.centerIn: parent; name: index === 5 ? "image" : "folder"; size: 40; filled: true
                                color: index === 5 ? Md.primaryContainerInk : Md.accentInk([1, 2, 0, 3, 1, 0, 4, 2, 3, 0][index]) }
                        }
                        Txt { width: 136; horizontalAlignment: Text.AlignHCenter; role: "labelMedium"; text: modelData; elide: Text.ElideRight }
                    }
                }
            }
        }
    }

    // ================= Voidline =================
    NewBar {
        visible: d.voidline
        anchors.fill: parent
        h: Math.round(44 * d.vScale)
        frameWidth: 6
        pal: d.pal
    }

    // App icons as shaped tonal tiles: the same set everywhere.
    readonly property var apps: [
        { i: "folder", a: 1, run: true, on: true }, { i: "public", a: 3, run: true }, { i: "terminal", a: 0, run: true },
        { i: "music_note", a: 2 }, { i: "sports_esports", a: 4 }, { i: "photo_library", a: 5 }
    ]
    component AppTile: Rectangle {
        property var app
        property real s: 28
        width: s; height: s; radius: s * 0.32
        color: Md.accent(app.a)
        Icon { anchors.centerIn: parent; name: parent.app.i; size: parent.s * 0.6; filled: true; color: Md.accentInk(parent.app.a) }
    }

    // ================= Windows =================
    Item {
        id: task
        visible: d.windows
        anchors.fill: parent
        readonly property real by: d.height - d.taskH - (d.pills ? 12 : 0)
        component Surface: Rectangle {
            property bool pill: d.pills
            height: d.taskH
            radius: pill ? height / 2 : 0
            color: Md.alpha(d.pal.bg, d.pal.a)
            border.width: pill ? 1 : 0; border.color: Md.alpha(d.pal.line, 0.6)
        }
        // the bar itself (taskbar variant): full width, a hairline on top
        Surface {
            visible: !d.pills
            y: task.by; width: d.width
            Rectangle { width: parent.width; height: 1; color: d.pal.line }
        }
        // middle: start, search, pinned and running apps
        Surface {
            id: mid
            x: (d.width - width) / 2; y: task.by
            width: midRow.width + (d.pills ? 16 : 0)
            color: d.pills ? Md.alpha(d.pal.bg, d.pal.a) : "transparent"
            Row {
                id: midRow
                anchors.centerIn: parent
                spacing: 4
                Rectangle {   // start: the Voidline mark on primary container
                    width: d.cell; height: d.cell; radius: d.cell * 0.32
                    // on an accent bar the container would vanish: then primary
                    readonly property bool strong: Proto.barTone === "accent"
                    color: strong ? Md.primary : Md.primaryContainer
                    LogoMark { anchors.centerIn: parent; size: d.icon; mono: true; tint: parent.strong ? Md.primaryInk : Md.primaryContainerInk }
                }
                Rectangle {   // search
                    visible: d.wSize !== "small"
                    width: 200; height: d.cell - 8; radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: d.pal.chip
                    Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                        Icon { name: "search"; size: 20; color: d.pal.inkVar }
                        Txt { role: "bodyMedium"; text: Proto.t("Suchen"); color: d.pal.inkVar; anchors.verticalCenter: parent.verticalCenter } }
                }
                Repeater {
                    model: d.apps
                    Item {
                        required property var modelData
                        width: d.cell; height: d.cell
                        anchors.verticalCenter: parent.verticalCenter
                        Rectangle {   // focused app: a tonal cell
                            anchors.fill: parent
                            radius: d.cell * 0.32
                            visible: !!parent.modelData.on
                            color: Md.alpha(d.pal.ink, 0.1)
                        }
                        AppTile { anchors.centerIn: parent; app: parent.modelData; s: d.icon }
                        Rectangle {   // running: a pill, wide and primary when focused
                            visible: !!parent.modelData.run
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height - 3
                            width: parent.modelData.on ? 18 : 6; height: 4; radius: 2
                            color: parent.modelData.on ? Md.primary : d.pal.inkVar
                        }
                    }
                }
            }
        }
        // left: weather (taskbar) or workspaces (pills)
        Surface {
            x: d.pills ? 12 : 8; y: task.by
            width: leftRow.width + 32
            color: d.pills ? Md.alpha(d.pal.bg, d.pal.a) : "transparent"
            Row {
                id: leftRow
                anchors.centerIn: parent; spacing: 10
                Row {
                    visible: !d.pills
                    spacing: 8
                    Icon { name: "partly_cloudy_day"; size: d.icon; filled: true; color: Md.tertiary; anchors.verticalCenter: parent.verticalCenter }
                    Column { anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "labelLarge"; text: "4 °C"; color: d.pal.ink }
                        Txt { role: "labelSmall"; text: Proto.t("Bewölkt"); color: d.pal.inkVar } }
                }
                Row {
                    visible: d.pills
                    spacing: 6
                    Repeater { model: 4
                        Rectangle { required property int index; anchors.verticalCenter: parent.verticalCenter
                            width: index === 0 ? 26 : 10; height: 10; radius: 5
                            color: index === 0 ? Md.primary : Md.alpha(d.pal.inkVar, 0.5) } }
                }
            }
        }
        // right: tray, the status button, clock, notifications
        Surface {
            x: d.width - width - (d.pills ? 12 : 4); y: task.by
            width: rightRow.width + 24
            color: d.pills ? Md.alpha(d.pal.bg, d.pal.a) : "transparent"
            Row {
                id: rightRow
                anchors.centerIn: parent; spacing: 6
                Icon { name: "keyboard_arrow_up"; size: 20; color: d.pal.inkVar; anchors.verticalCenter: parent.verticalCenter }
                Rectangle {   // network · sound · battery: one tonal pill, as the quick-settings button
                    width: st.width + 24; height: d.cell - 8; radius: height / 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: d.pal.chip
                    Row { id: st; anchors.centerIn: parent; spacing: 10
                        Repeater { model: ["wifi", "volume_up", "bluetooth"]
                            Icon { required property string modelData; name: modelData; size: 19; filled: true; color: d.pal.ink } } }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 4; leftPadding: 4
                    Txt { anchors.right: parent.right; rightPadding: 4; role: "labelLarge"; emphasized: true; text: "18:42"; color: d.pal.ink }
                    Txt { anchors.right: parent.right; rightPadding: 4; role: "labelMedium"; text: "18.12.2026"; color: d.pal.inkVar }
                }
                Item {
                    width: 32; height: 32; anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; name: "notifications"; size: 20; color: d.pal.ink }
                    Rectangle { x: 18; y: 4; width: 10; height: 10; radius: 5; color: Md.primary; border.width: 2; border.color: d.pal.bg }
                }
            }
        }
    }

    // ================= macOS =================
    Item {
        visible: d.macos
        anchors.fill: parent
        Rectangle {   // menu bar
            width: d.width; height: 34
            color: Md.alpha(d.pal.bg, d.pal.a)
            Row {
                x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 22
                LogoMark { size: 18; mono: true; tint: d.pal.ink; anchors.verticalCenter: parent.verticalCenter }
                Txt { role: "labelLarge"; font.weight: Font.Bold; text: Proto.t("Dateien"); color: d.pal.ink; anchors.verticalCenter: parent.verticalCenter }
                Repeater { model: d.width >= 1500 ? [Proto.t("Ablage"), Proto.t("Bearbeiten"), Proto.t("Darstellung"), Proto.t("Gehe zu"), Proto.t("Fenster"), Proto.t("Hilfe")] : [Proto.t("Ablage"), Proto.t("Bearbeiten"), Proto.t("Darstellung")]
                    Txt { required property string modelData; role: "labelLarge"; text: modelData; color: d.pal.ink; anchors.verticalCenter: parent.verticalCenter } }
            }
            Row {     // workspaces, in the middle (Style.workspaceZone)
                anchors.centerIn: parent; spacing: 6
                Repeater { model: 4
                    Rectangle { required property int index; anchors.verticalCenter: parent.verticalCenter
                        width: index === 1 ? 22 : 8; height: 8; radius: 4
                        color: index === 1 ? Md.primary : Md.alpha(d.pal.inkVar, 0.5) } }
            }
            Row {
                anchors { right: parent.right; rightMargin: 14; verticalCenter: parent.verticalCenter } spacing: 16
                Repeater { model: ["battery_5_bar", "wifi", "search"]
                    Icon { required property string modelData; name: modelData; size: 18; filled: true; color: d.pal.ink; anchors.verticalCenter: parent.verticalCenter } }
                Rectangle {   // control centre: two stacked toggles in a tonal pill
                    width: 34; height: 24; radius: 12; color: d.pal.chip; anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; name: "toggle_on"; size: 18; filled: true; color: d.pal.ink }
                }
                Txt { role: "labelLarge"; text: Proto.t("Fr. 18. Dez.  18:42"); color: d.pal.ink; anchors.verticalCenter: parent.verticalCenter }
            }
        }
        Rectangle {   // dock
            id: dock
            readonly property bool hidden: d.variant === "hidden"
            x: (d.width - width) / 2
            y: hidden ? d.height + 8 : d.height - 68 - 12
            width: dockRow.width + 24; height: 68
            radius: 26
            color: Md.alpha(d.style === "macos" && Proto.barTone === "neutral" ? Md.surfaceContainerLow : d.pal.bg, d.pal.a)
            border.width: 1; border.color: Md.alpha(d.pal.line, 0.7)
            Behavior on y { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
            Row {
                id: dockRow
                anchors.centerIn: parent; spacing: 10
                Rectangle {   // launcher
                    width: 52; height: 52; radius: 17; color: Md.primary; anchors.verticalCenter: parent.verticalCenter
                    LogoMark { anchors.centerIn: parent; size: 30; mono: true; tint: Md.primaryInk }
                }
                Repeater {
                    model: d.apps
                    Item {
                        required property var modelData
                        width: 52; height: 52; anchors.verticalCenter: parent.verticalCenter
                        AppTile { app: parent.modelData; s: 52 }
                        Rectangle {
                            visible: !!parent.modelData.run
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height + 1
                            width: parent.modelData.on ? 14 : 5; height: 4; radius: 2
                            color: parent.modelData.on ? Md.primary : d.pal.ink
                        }
                    }
                }
                Rectangle { width: 1; height: 44; color: d.pal.line; anchors.verticalCenter: parent.verticalCenter }
                Rectangle {   // trash
                    width: 52; height: 52; radius: 17; color: d.pal.chip; anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; name: "delete"; size: 28; color: d.pal.inkVar }
                }
            }
        }
        Rectangle {   // where the hidden dock comes back
            visible: dock.hidden
            anchors.horizontalCenter: parent.horizontalCenter
            y: d.height - 8; width: 160; height: 4; radius: 2
            color: Md.alpha(Md.surfaceInk, 0.5)
        }
    }

    // ---- the panel open on the desktop page: launcher or quick settings ----
    Loader {
        anchors.fill: parent
        active: d.panels && Proto.deskPanel !== ""
        sourceComponent: DeskPanels { desk: d; which: Proto.deskPanel }
    }
    // the bar's own buttons open them
    component Opener: MouseArea {
        property string what
        enabled: d.panels
        cursorShape: Qt.PointingHandCursor
        onClicked: Proto.deskPanel = Proto.deskPanel === what ? "" : what
    }
    Opener {   // launcher button
        what: "launcher"
        x: d.voidline ? (d.width - 60) / 2 - 40 : d.windows ? (d.width - 600) / 2 : (d.width - 600) / 2
        y: d.windows ? d.height - d.taskH - (d.pills ? 12 : 0) : d.macos ? d.height - 80 : 0
        width: d.voidline ? 60 : d.windows ? 120 : 80
        height: d.windows ? d.taskH : d.macos ? 70 : d.roomTop
    }
    Opener {   // status icons
        what: "quick"
        x: d.width - 330
        y: d.windows ? d.height - d.taskH - (d.pills ? 12 : 0) : 0
        width: 200
        height: d.windows ? d.taskH : d.roomTop
    }
}
