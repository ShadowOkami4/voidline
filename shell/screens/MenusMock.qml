import Quickshell
import QtQuick
import qs.widgets

// The small menus at the edges, redone in one build. Those that open from
// the bar hang from it in the Voidline style (BarPanel), like quick settings;
// a surface container with large corners, rows that are whole targets, the chosen row as a
// tonal pill. Snap layouts (SnapPanel, Super + Z) over the window; the
// workspace menu (WorkspaceMenu) under the dots; a tray icon's menu
// (TrayMenu) and the Wi-Fi menu of quick settings (QuickMenu) on the right.
// Network names are examples.
Item {
    id: mm
    width: 1920; height: 1200

    DeskBg {}
    MockWin { x: 300; y: 120; width: 1140; height: 820; title: "Browser"; appIcon: "firefox"; symbol: "web"; kind: "browser"; focused: true }

    // hangs from the bar (Voidline style)
    component Menu: BarPanel {
        default property alias body: mcol.data
        height: mcol.height + 28
        Column { id: mcol; x: 12; y: 12; width: parent.width - 24; spacing: 2 }
    }
    // opens inside quick settings, so it floats
    component FloatMenu: Rectangle {
        radius: 32
        color: Md.surfaceContainerHigh
        border.width: 1; border.color: Md.alpha(Md.outlineVariant, 0.6)
        default property alias body: fcol.data
        height: fcol.height + 24
        Column { id: fcol; x: 12; y: 12; width: parent.width - 24; spacing: 2 }
    }
    component Row1: Rectangle {
        property string icon: ""
        property string text: ""
        property string trail: ""
        property bool on: false
        property bool chev: false
        width: parent ? parent.width : 300
        height: 52; radius: on ? 26 : Md.cornerM
        color: on ? Md.secondaryContainer : "transparent"
        Row { x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 14
            Icon { anchors.verticalCenter: parent.verticalCenter; name: parent.parent.icon; size: 22; color: parent.parent.on ? Md.secondaryContainerInk : Md.surfaceVariantInk }
            Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: parent.parent.text; color: parent.parent.on ? Md.secondaryContainerInk : Md.surfaceInk } }
        Txt { visible: parent.trail !== ""; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: parent.trail }
        Icon { visible: parent.chev; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter; name: "chevron_right"; size: 22; color: Md.surfaceVariantInk }
    }
    component Sep: Rectangle { width: parent ? parent.width - 32 : 100; x: 16; height: 1; color: Md.outlineVariant; Item { height: 6 } }
    component Head: Txt { leftPadding: 16; topPadding: 10; bottomPadding: 6; role: "labelLarge"; color: Md.primary }

    // ---- workspace menu, under the dots ----
    Menu {
        x: 900; width: 380
        Item {
            width: parent.width; height: 72
            Rectangle { x: 8; anchors.verticalCenter: parent.verticalCenter; width: 44; height: 44; radius: 22; color: Md.primary
                Txt { anchors.centerIn: parent; role: "titleMedium"; color: Md.primaryInk; text: "2" } }
            Rectangle {
                x: 64; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 72; height: 52; radius: 14
                color: "transparent"; border.width: 2; border.color: Md.outline
                Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: Proto.t("Arbeit") }
                Icon { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter; name: "edit"; size: 20; color: Md.surfaceVariantInk }
            }
        }
        Row1 { icon: "move_down"; text: Proto.t("Aktives Fenster hierher holen"); on: true }
        Sep {}
        Head { text: Proto.t("Fenster hier") }
        Row1 { icon: "code"; text: "Editor" }
        Row1 { icon: "terminal"; text: "Terminal" }
    }

    // ---- snap layouts, over the window ----
    Rectangle {
        id: snap
        x: 300 + (1140 - width) / 2; y: 520
        width: 720; height: sn.height + 56
        radius: 40
        color: Md.surfaceContainerHigh
        border.width: 1; border.color: Md.alpha(Md.outlineVariant, 0.6)
        Column {
            id: sn
            x: 28; y: 28; width: parent.width - 56
            spacing: 18
            Item {
                width: parent.width; height: 36
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; text: Proto.t("Fenster anordnen") }
                Rectangle { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; width: kz.implicitWidth + 22; height: 34; radius: 10
                    color: Md.surfaceContainerHighest; border.width: 1; border.color: Md.outlineVariant
                    Txt { id: kz; anchors.centerIn: parent; role: "labelLarge"; text: "Super + Z" } }
            }
            Grid {
                columns: 3; spacing: 14
                Repeater {
                    // zones as [x, y, w, h] in sixths of the screen
                    model: [
                        { z: [[0, 0, 3, 6], [3, 0, 3, 6]], hot: 0 },
                        { z: [[0, 0, 2, 6], [2, 0, 2, 6], [4, 0, 2, 6]], hot: -1 },
                        { z: [[0, 0, 4, 6], [4, 0, 2, 6]], hot: -1 },
                        { z: [[0, 0, 3, 3], [3, 0, 3, 3], [0, 3, 3, 3], [3, 3, 3, 3]], hot: -1 },
                        { z: [[0, 0, 3, 6], [3, 0, 3, 3], [3, 3, 3, 3]], hot: -1 },
                        { z: [[1, 1, 4, 4]], hot: -1 }
                    ]
                    Rectangle {
                        id: lt
                        required property var modelData
                        required property int index
                        width: (sn.width - 28) / 3; height: width * 9 / 16
                        radius: 18
                        color: index === 0 ? Md.secondaryContainer : Md.surfaceContainer
                        Repeater {
                            model: lt.modelData.z
                            Rectangle {
                                required property var modelData
                                required property int index
                                readonly property real u: (lt.width - 20) / 6
                                readonly property real v: (lt.height - 20) / 6
                                x: 10 + modelData[0] * u + 3; y: 10 + modelData[1] * v + 3
                                width: modelData[2] * u - 6; height: modelData[3] * v - 6
                                radius: 8
                                color: lt.modelData.hot === index ? Md.primary : lt.index === 0 ? Md.alpha(Md.secondaryContainerInk, 0.25) : Md.surfaceContainerHighest
                            }
                        }
                    }
                }
            }
            Row {
                spacing: 10
                Button { variant: "tonal"; icon: "grid_view"; text: Proto.t("Zurück in die Kacheln") }
                Button { variant: "text"; icon: "open_in_new"; text: Proto.t("Auf DP-2 schieben") }
            }
        }
    }

    // ---- tray menu, under the tray ----
    Menu {
        side: "right"; x: parent.width - width - 8; width: 340
        Item {
            width: parent.width; height: 60
            Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                Rectangle { width: 40; height: 40; radius: 12; color: Md.surfaceContainerHighest
                    Image { anchors.centerIn: parent; width: 26; height: 26; sourceSize: Qt.size(52, 52); source: Quickshell.iconPath("steam", true) } }
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: "Steam" } }
        }
        Row1 { icon: "sports_esports"; text: Proto.t("Bibliothek") }
        Row1 { icon: "storefront"; text: Proto.t("Shop") }
        Row1 { icon: "group"; text: Proto.t("Freunde"); chev: true; on: true }
        Sep {}
        Row1 { icon: "tv"; text: "Big Picture" }
        Row1 { icon: "logout"; text: Proto.t("Beenden") }
    }

    // ---- Wi-Fi menu of quick settings ----
    FloatMenu {
        x: parent.width - width - 28; y: 540; width: 400
        Item {
            width: parent.width; height: 64
            Row { x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                Blob { size: 40; lobes: 7; fill: Md.primaryContainer
                    Icon { anchors.centerIn: parent; name: "wifi"; size: 22; color: Md.primaryContainerInk } }
                Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: Proto.t("WLAN") } }
            Switch { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; checked: true }
        }
        Rectangle {
            width: parent.width; height: 68; radius: 34
            color: Md.secondaryContainer
            Row { x: 18; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                Icon { anchors.verticalCenter: parent.verticalCenter; name: "wifi"; filled: true; size: 24; color: Md.secondaryContainerInk }
                Column { anchors.verticalCenter: parent.verticalCenter
                    Txt { role: "bodyLarge"; text: Proto.t("Heimnetz"); color: Md.secondaryContainerInk }
                    Txt { role: "bodySmall"; text: Proto.t("Verbunden · 5 GHz"); color: Md.secondaryContainerInk } } }
            Icon { anchors.right: parent.right; anchors.rightMargin: 18; anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 22; color: Md.secondaryContainerInk }
        }
        Head { text: Proto.t("Gespeichert") }
        Row1 { icon: "wifi_2_bar"; text: Proto.t("Heimnetz Gast"); trail: Proto.t("Verbinden") }
        Head { text: Proto.t("In der Nähe") }
        Row1 { icon: "wifi_1_bar"; text: Proto.t("Offenes Netz"); trail: Proto.t("ungesichert") }
        Sep {}
        Row1 { icon: "settings"; text: Proto.t("WLAN-Einstellungen"); chev: true }
    }
}
