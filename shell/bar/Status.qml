import QtQuick
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Network / volume / battery cluster. Opens quick settings.
Pressable {
    id: root

    required property var screen
    property bool contained: true

    implicitWidth: row.implicitWidth + 22
    implicitHeight: 30
    selected: Shell.panel === "quick"
    color: selected ? Theme.primaryContainer : (contained ? Theme.surfaceContainerHigh : "transparent")
    restRadius: selected ? Theme.cornerM : Theme.cornerFull
    Behavior on color { Tint {} }

    readonly property color ink: selected ? Theme.inkOnPrimaryContainer : Theme.inkMuted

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
        spacing: 9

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
        MIcon { icon: Network.icon; size: 17; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
        MIcon { icon: Audio.icon; size: 17; color: root.ink; anchors.verticalCenter: parent.verticalCenter }
        Row {
            visible: Battery.available
            spacing: 3
            anchors.verticalCenter: parent.verticalCenter
            MIcon {
                icon: Battery.icon
                size: 17
                filled: true
                color: Battery.percent <= 15 && !Battery.charging ? Theme.error : root.ink
                anchors.verticalCenter: parent.verticalCenter
            }
            Label {
                text: Battery.percent + "%"
                font.pixelSize: Theme.textLabel
                font.weight: Font.DemiBold
                color: root.ink
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }
}
