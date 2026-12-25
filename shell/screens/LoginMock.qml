import QtQuick
import qs.widgets

// The login screen for SDDM (sddm/voidline/Main.qml), redone. SDDM cannot
// use the shell's files or its colours: everything here comes from the
// theme itself plus `accent=` in theme.conf, so this mock uses fixed colours
// (the logo's), not the live scheme.
//
// Same two moments as now: resting (the time, large) and asking (your
// picture in a turning cookie, the password). Same corners: the mark top
// left, session and keyboard layout bottom left, power bottom right.
// New: the background is the intro's void with its shapes, so the login,
// the welcome and the showcase look like one thing.
Item {
    id: g
    width: 1920; height: 1200
    readonly property bool ask: Proto.loginAsk
    // theme.conf: accent=#8E6BFF; the rest is derived in the theme
    readonly property color accent: "#8E6BFF"
    readonly property color accentSoft: "#c3b1ff"
    readonly property color accentInk: "#1b0d4a"
    readonly property color ink: "#ece6f6"
    readonly property color inkSoft: "#b8b0c8"
    readonly property color glass: Qt.rgba(1, 1, 1, .08)
    readonly property string face: "Noto Sans"
    property real a: ask ? 1 : 0
    Behavior on a { NumberAnimation { duration: 450; easing.type: Easing.BezierSpline; easing.bezierCurve: [.2, 0, 0, 1, 1, 1] } }

    LogoIntro { t: 6; showLockup: false; showGhost: false; opacity: 1 - .45 * g.a }
    Canvas {   // a dark halo in the middle, so the time and the field read over the shapes
        anchors.centerIn: parent
        width: 1500; height: 900
        onPaint: {
            const c = getContext("2d"); c.reset()
            c.translate(width / 2, height / 2); c.scale(width / height, 1)
            const r = height / 2, gr = c.createRadialGradient(0, 0, 0, 0, 0, r)
            gr.addColorStop(0, "rgba(8,7,12,0.92)"); gr.addColorStop(.5, "rgba(8,7,12,0.85)"); gr.addColorStop(1, "rgba(8,7,12,0)")
            c.fillStyle = gr; c.fillRect(-r, -r, 2 * r, 2 * r)
        }
    }

    component Pill: Rectangle {
        property string icon
        property string text
        width: pr.implicitWidth + 32; height: 48; radius: 24
        color: g.glass
        border.width: 1; border.color: Qt.rgba(1, 1, 1, .08)
        Row { id: pr; anchors.centerIn: parent; spacing: 10
            Icon { name: parent.parent.icon; size: 20; filled: true; color: g.accentSoft; anchors.verticalCenter: parent.verticalCenter }
            Text { text: parent.parent.text; color: g.ink; font.family: g.face; font.pixelSize: 17; font.weight: Font.DemiBold; anchors.verticalCenter: parent.verticalCenter } }
    }
    component Round: Rectangle {
        property string icon
        property bool strong: false
        width: 56; height: 56; radius: strong ? 18 : 28
        color: strong ? g.accent : g.glass
        border.width: strong ? 0 : 1; border.color: Qt.rgba(1, 1, 1, .08)
        Icon { anchors.centerIn: parent; name: parent.icon; size: 24; color: parent.strong ? "#ffffff" : g.ink }
    }

    // ---- corners ----
    Row {
        x: 48; y: 44; spacing: 14
        Image { source: "intro/logo-full.png"; width: 44; height: 44; sourceSize: Qt.size(88, 88); smooth: true; mipmap: true; anchors.verticalCenter: parent.verticalCenter }
        Text { text: "VOIDLINE"; color: g.ink; font.family: g.face; font.styleName: "ExtraCondensed Black"; font.pixelSize: 34; anchors.verticalCenter: parent.verticalCenter }
    }
    Row {
        x: 48; anchors { bottom: parent.bottom; bottomMargin: 44 }
        spacing: 10
        Pill { icon: "desktop_windows"; text: "Hyprland" }
        Pill { icon: "keyboard"; text: Proto.t("Deutsch") }
    }
    Row {
        anchors { right: parent.right; rightMargin: 48; bottom: parent.bottom; bottomMargin: 40 }
        spacing: 10
        Round { icon: "bedtime" }
        Round { icon: "restart_alt" }
        Round { icon: "power_settings_new"; strong: true }
    }

    // ---- resting: the time, large, and a breathing hint ----
    Item {
        anchors.fill: parent
        opacity: 1 - g.a
        visible: opacity > 0
        scale: 1 + .06 * g.a
        Column {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -40
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatTime(new Date(), "HH:mm")
                color: g.ink
                font.family: g.face; font.styleName: "ExtraCondensed Black"; font.pixelSize: 330
                lineHeightMode: Text.ProportionalHeight; lineHeight: .85
            }
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Proto.locale.toString(new Date(), Proto.t("dddd, d. MMMM"))
                color: g.accentSoft
                font.family: g.face; font.pixelSize: 40; font.weight: Font.DemiBold
            }
        }
        Row {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 120 }
            spacing: 12
            Blob { size: 22; lobes: 4; depth: .1; fill: g.accentSoft; anchors.verticalCenter: parent.verticalCenter
                SequentialAnimation on opacity { loops: Animation.Infinite; NumberAnimation { to: .35; duration: 1400; easing.type: Easing.InOutSine } NumberAnimation { to: 1; duration: 1400; easing.type: Easing.InOutSine } } }
            Text { text: Proto.t("Taste drücken oder klicken"); color: g.inkSoft; font.family: g.face; font.pixelSize: 22; anchors.verticalCenter: parent.verticalCenter }
        }
    }

    // ---- asking: picture, name, password ----
    Column {
        anchors.centerIn: parent
        anchors.verticalCenterOffset: 30 * (1 - g.a)
        opacity: g.a
        visible: opacity > 0
        spacing: 22
        Item {   // the picture in a turning cookie, ringed by a slower one
            anchors.horizontalCenter: parent.horizontalCenter
            width: 240; height: 240
            Blob { anchors.centerIn: parent; size: 240; lobes: 12; depth: .05; fill: Qt.rgba(142 / 255, 107 / 255, 1, .22)
                RotationAnimation on rotation { from: 0; to: -360; duration: 60000; loops: Animation.Infinite } }
            Blob { anchors.centerIn: parent; size: 196; lobes: 9; fill: g.accent
                RotationAnimation on rotation { from: 0; to: 360; duration: 30000; loops: Animation.Infinite } }
            Text { anchors.centerIn: parent; text: "B"; color: "#ffffff"; font.family: g.face; font.pixelSize: 88; font.weight: Font.Black }
        }
        Text { anchors.horizontalCenter: parent.horizontalCenter; text: Proto.t("Benutzer"); color: g.ink; font.family: g.face; font.pixelSize: 40; font.weight: Font.Bold }
        Rectangle {   // a picture of the field
            anchors.horizontalCenter: parent.horizontalCenter
            width: 480; height: 72; radius: 36
            color: Qt.rgba(1, 1, 1, .1)
            border.width: 2; border.color: g.accentSoft
            Text { x: 28; anchors.verticalCenter: parent.verticalCenter; text: Proto.t("Passwort"); color: g.inkSoft; font.family: g.face; font.pixelSize: 22 }
            Icon { anchors { right: arrow.left; rightMargin: 14; verticalCenter: parent.verticalCenter } name: "visibility"; size: 22; color: g.inkSoft }
            Rectangle {
                id: arrow
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: 56; height: 56; radius: 18; color: g.accent
                Icon { anchors.centerIn: parent; name: "arrow_forward"; size: 26; color: "#ffffff" }
            }
        }
        Row {   // others on this computer
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 10
            Rectangle {
                width: gu.implicitWidth + 24; height: 44; radius: 22; color: g.glass
                Row { id: gu; anchors.centerIn: parent; spacing: 8
                    Blob { size: 28; lobes: 5; fill: "#5ed3dc"; anchors.verticalCenter: parent.verticalCenter
                        Text { anchors.centerIn: parent; text: "G"; color: "#08070c"; font.family: g.face; font.pixelSize: 14; font.weight: Font.Black } }
                    Text { text: Proto.t("Gast"); color: g.ink; font.family: g.face; font.pixelSize: 17; anchors.verticalCenter: parent.verticalCenter } }
            }
            Rectangle {
                width: ou.implicitWidth + 24; height: 44; radius: 22; color: g.glass
                Row { id: ou; anchors.centerIn: parent; spacing: 8
                    Icon { name: "person_add"; size: 20; color: g.accentSoft; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: Proto.t("Jemand anderes"); color: g.ink; font.family: g.face; font.pixelSize: 17; anchors.verticalCenter: parent.verticalCenter } }
            }
        }
    }
}
