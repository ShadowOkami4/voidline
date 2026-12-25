import QtQuick
import qs.core
import qs.compositor
import qs.m3 as M3
import qs.services
import qs.widgets

// Network / sound / Bluetooth / battery. Opens quick settings. Drawn as
// each style draws it (Settings > Styles > Desktop):
//   Windows  one tonal pill, as the quick-settings button
//   macOS    the symbols, then the control centre: a small tonal pill
//   Voidline the symbols on the bar
// In the colours of the bar (Md.barPal).
Pressable {
    id: root

    required property var screen
    property bool contained: true
    readonly property string kind: Style.windows ? "pill" : Style.macos ? "mac" : "plain"
    readonly property var pal: M3.Md.barPal

    implicitWidth: row.implicitWidth + (kind === "pill" ? 24 : kind === "mac" ? 8 : 22)
    implicitHeight: kind === "pill" ? Math.max(28, Style.taskCell - 8) : 30
    selected: Shell.panel === "quick"
    color: selected && kind !== "mac" ? M3.Md.primaryContainer : kind === "pill" ? pal.chip : "transparent"
    tint: ink
    restRadius: height / 2
    pressedRadius: height / 2
    Behavior on color { Tint {} }

    readonly property color ink: selected && kind !== "mac" ? M3.Md.primaryContainerInk : pal.ink
    readonly property int glyph: kind === "pill" ? 19 : kind === "mac" ? 18 : 19

    wheelEnabled: true
    onClicked: Shell.toggle("quick", screen)
    // Read out with what the icons show (battery, volume…), as far as it is text.
    label: Lang.t("Quick settings") + (A11y.textIn(root).length > 0 ? ", " + A11y.textIn(root) : "")
    // 5 % per wheel notch; a touchpad's many small steps are added up first.
    property real wheelSum: 0
    onWheel: wheel => {
        wheelSum += wheel.angleDelta.y
        const notches = Math.trunc(wheelSum / 120)
        if (notches === 0) return
        wheelSum -= notches * 120
        Audio.setVolume(Audio.volume + notches * 0.05)
    }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.kind === "mac" ? 16 : 10

        // Keyboard layout, when there is more than one. Click for the next.
        Label {
            visible: KeyLayout.several
            anchors.verticalCenter: parent.verticalCenter
            text: KeyLayout.current
            font.pixelSize: Theme.textLabel
            font.weight: Font.Bold
            color: root.ink
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: KeyLayout.next()
            }
        }
        // A running timer counts down here.
        Row {
            visible: Countdown.running
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "timer"; size: 17; color: Theme.primary }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Countdown.text
                font.pixelSize: Theme.textLabel
                font.weight: Font.Bold
                font.features: ({ tnum: 1 })
                color: Countdown.left <= 10 ? Theme.error : root.ink
            }
        }
        // The screen is being shared or recorded by an app.
        MIcon {
            visible: Compositor.sharing
            anchors.verticalCenter: parent.verticalCenter
            icon: "screen_share"
            filled: true
            size: 17
            color: Theme.error
        }
        // An app is listening to the microphone.
        MIcon {
            visible: Audio.micInUse
            anchors.verticalCenter: parent.verticalCenter
            icon: "mic"
            filled: true
            size: 17
            color: Theme.error
            SequentialAnimation on opacity {
                running: Audio.micInUse
                loops: Animation.Infinite
                NumberAnimation { to: 0.45; duration: 900; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
            }
        }
        // macOS: battery, network and search stand alone; the control
        // centre follows as its own small pill.
        Row {
            visible: root.kind !== "mac" || Battery.available
            spacing: 3
            anchors.verticalCenter: parent.verticalCenter
            MIcon {
                visible: Battery.available
                icon: Battery.icon
                size: root.glyph
                filled: true
                color: Battery.percent <= 15 && !Battery.charging ? Theme.error : root.ink
                anchors.verticalCenter: parent.verticalCenter
            }
            M3.Txt {
                visible: Battery.available && root.kind !== "mac"
                role: "labelMedium"
                text: Battery.percent + "%"
                color: root.ink
                anchors.verticalCenter: parent.verticalCenter
            }
        }
        MIcon { icon: Network.icon; size: root.glyph; filled: true; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
        MIcon { visible: root.kind !== "mac"; icon: Audio.icon; size: root.glyph; filled: true; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
        MIcon {
            visible: root.kind !== "mac" && Bt.on
            icon: Bt.connected.length > 0 ? "bluetooth_connected" : "bluetooth"
            size: root.glyph
            filled: true
            color: root.ink
            anchors.verticalCenter: parent.verticalCenter
        }
        MIcon {
            visible: root.kind === "mac"
            icon: "search"
            size: root.glyph
            color: root.ink
            anchors.verticalCenter: parent.verticalCenter
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.PointingHandCursor
                onClicked: Shell.toggle("launcher", root.screen)
            }
        }
        Rectangle {
            visible: root.kind === "mac"
            width: 34; height: 24; radius: 12
            anchors.verticalCenter: parent.verticalCenter
            color: root.selected ? M3.Md.primaryContainer : root.pal.chip
            Behavior on color { Tint {} }
            MIcon {
                anchors.centerIn: parent
                icon: "toggle_on"
                size: 18
                filled: true
                color: root.selected ? M3.Md.primaryContainerInk : root.ink
            }
        }
    }
}
