import QtQuick
import qs.widgets

// "What do you want to share?" (SharePicker), redone. The screens are drawn
// in their real arrangement (the one from Displays), each showing its
// picture, so "which one is the left one?" never comes up. Windows and a
// part of the screen are the other two tabs. Sound and pointer as switches.
Item {
    id: sm
    width: 1920; height: 1200

    DeskBg { dim: 0.55 }
    property string tab: "screen"
    property string picked: (Proto.monitors.find(m => m.primary) || Proto.monitors[0]).name

    Rectangle {
        id: dlg
        anchors.horizontalCenter: parent.horizontalCenter
        y: 130
        width: 1180; height: 880
        radius: 44
        color: Md.surfaceContainerHigh

        Row {
            x: 40; y: 40
            spacing: 18
            Blob { size: 64; lobes: 8; fill: Md.primaryContainer
                Icon { anchors.centerIn: parent; name: "screen_share"; size: 32; filled: true; color: Md.primaryContainerInk } }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Txt { role: "headlineSmall"; text: Proto.t("Was möchtest du teilen?") }
                Txt { role: "bodyLarge"; color: Md.surfaceVariantInk; text: Proto.t("Eine App möchte deinen Bildschirm aufnehmen.") }
            }
        }
        Segmented {
            x: 40; y: 136
            width: parent.width - 80; fill: true
            value: sm.tab
            options: [{ id: "screen", label: Proto.t("Bildschirm"), icon: "desktop_windows" }, { id: "window", label: Proto.t("Fenster"), icon: "select_window" }, { id: "area", label: Proto.t("Bereich"), icon: "crop_free" }]
            onPicked: id => sm.tab = id
        }

        // ---- screens, as arranged ----
        Rectangle {
            id: arr
            visible: sm.tab === "screen"
            x: 40; y: 206
            width: parent.width - 80; height: 480
            radius: Md.cornerXL
            color: Md.surfaceContainer
            readonly property var mons: Proto.monitors
            readonly property var sizes: mons.map(m => Proto.size(m))
            readonly property var bounds: {
                let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
                mons.forEach((m, i) => { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + sizes[i].w); y1 = Math.max(y1, m.y + sizes[i].h) })
                return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
            }
            readonly property real k: Math.min((width - 80) / bounds.w, (height - 110) / bounds.h)
            readonly property real ox: (width - bounds.w * k) / 2
            readonly property real oy: 30 + (height - 110 - bounds.h * k) / 2
            Repeater {
                model: arr.mons
                Item {
                    id: sc
                    required property var modelData
                    required property int index
                    readonly property bool on: sm.picked === modelData.name
                    x: arr.ox + (modelData.x - arr.bounds.x) * arr.k + 6
                    y: arr.oy + (modelData.y - arr.bounds.y) * arr.k + 6
                    width: arr.sizes[index].w * arr.k - 12; height: arr.sizes[index].h * arr.k - 12
                    Rectangle {
                        anchors.fill: parent; anchors.margins: -8
                        radius: 26
                        color: "transparent"
                        border.width: sc.on ? 5 : 0; border.color: Md.primary
                    }
                    Item {
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: RoundMask { radius: 18 }
                        Image { anchors.fill: parent; source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 600; asynchronous: true }
                        Rectangle { width: parent.width; height: 8; color: Md.surfaceContainer; opacity: 0.9 }
                        Rectangle { anchors.fill: parent; color: Md.scrim; opacity: sc.on ? 0 : 0.35 }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: parent.bottom; anchors.topMargin: 18
                        width: lbl.implicitWidth + 24; height: 34; radius: 17
                        color: sc.on ? Md.primary : Md.surfaceContainerHighest
                        Txt { id: lbl; anchors.centerIn: parent; role: "labelLarge"; color: sc.on ? Md.primaryInk : Md.surfaceInk
                            text: sc.modelData.name + " · " + sc.modelData.w + " × " + sc.modelData.h + (sc.modelData.turn % 180 ? Proto.t(" · hochkant") : "") }
                    }
                    MouseArea { anchors.fill: parent; onClicked: sm.picked = sc.modelData.name }
                }
            }
        }

        // ---- windows ----
        Grid {
            visible: sm.tab === "window"
            x: 40; y: 214
            columns: 3; spacing: 20
            Repeater {
                model: [{ t: Proto.t("Dateien"), k: "files", i: "folder" }, { t: "Browser", k: "browser", i: "web" }, { t: "Terminal", k: "terminal", i: "terminal" },
                        { t: Proto.t("Musik"), k: "player", i: "music_note" }, { t: "Editor", k: "editor", i: "code" }]
                Column {
                    required property var modelData
                    required property int index
                    spacing: 10
                    Item {
                        width: 346; height: 194
                        Rectangle { visible: index === 1; anchors.fill: parent; anchors.margins: -8; radius: 24; color: "transparent"; border.width: 5; border.color: Md.primary }
                        MockWin { width: 1280; height: 720; scale: parent.width / 1280; transformOrigin: Item.TopLeft; title: modelData.t; symbol: modelData.i; kind: modelData.k; radius: 64 }
                    }
                    Txt { role: "titleSmall"; text: modelData.t }
                }
            }
        }

        // ---- area ----
        Rectangle {
            visible: sm.tab === "area"
            x: 40; y: 206; width: parent.width - 80; height: 480
            radius: Md.cornerXL
            color: Md.surfaceContainer
            Column { anchors.centerIn: parent; spacing: 14
                Blob { anchors.horizontalCenter: parent.horizontalCenter; size: 88; lobes: 4; fill: Md.secondaryContainer
                    Icon { anchors.centerIn: parent; name: "crop_free"; size: 40; color: Md.secondaryContainerInk } }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleLarge"; text: Proto.t("Bereich aufziehen") }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "bodyMedium"; color: Md.surfaceVariantInk; text: Proto.t("Nach „Teilen“ einen Rahmen auf dem Bildschirm ziehen.") } }
        }

        // ---- options and buttons ----
        Row {
            x: 40; y: 716
            spacing: 12
            Repeater {
                model: [{ i: "volume_up", t: Proto.t("Ton mitteilen"), on: true }, { i: "arrow_selector_tool", t: Proto.t("Mauszeiger zeigen"), on: true }, { i: "notifications_off", t: Proto.t("Benachrichtigungen ausblenden"), on: true }]
                Rectangle {
                    required property var modelData
                    height: 64; radius: 20
                    width: orow.implicitWidth + 28
                    color: Md.surfaceContainer
                    Row { id: orow; x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        Icon { anchors.verticalCenter: parent.verticalCenter; name: modelData.i; size: 22; color: Md.surfaceVariantInk }
                        Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: modelData.t }
                        Switch { anchors.verticalCenter: parent.verticalCenter; checked: modelData.on } }
                }
            }
        }
        Row {
            anchors { right: parent.right; rightMargin: 40; bottom: parent.bottom; bottomMargin: 36 }
            spacing: 10
            Button { variant: "text"; text: Proto.t("Abbrechen"); size: "medium" }
            Button { variant: "filled"; icon: "screen_share"; text: Proto.t("Teilen"); size: "medium" }
        }
    }
}
