import Quickshell
import Quickshell.Services.UPower
import QtQuick
import qs.core
import qs.services
import qs.widgets

// The widgets chosen for one place of the bar (`zone`), as compact
// expressive chips (BarChip), in the order of the widgets file, in every
// style. A click opens the full widget in a panel (recording starts and
// stops; media can play and pause instead), a right click opens it with
// its settings; the wheel changes the power mode (and the track, when
// asked). `contained` and `chipHeight` come from the bar's style.
Row {
    id: root

    required property var screen
    property string zone: "right"
    property bool contained: true
    property int chipHeight: 30

    readonly property var kinds: Widgets.inZone(zone)

    spacing: Widgets.barGap
    visible: kinds.length > 0 || (bell && Config.bellZone === zone)
    // The bell, where it was placed; the Windows taskbar puts it after the clock itself.
    property bool bell: true
    Loader {
        active: root.bell && Config.bellZone === root.zone
        visible: active
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: Bell { screen: root.screen; size: Math.max(28, root.chipHeight) }
    }

    Repeater {
        model: root.kinds

        Item {
            id: slot
            required property string modelData
            readonly property var info: Widgets.info(modelData)
            readonly property var options: Widgets.barOptions(modelData)
            readonly property bool open: Shell.panel === "widget" && Shell.widgetKind === modelData
            // The media widget can step aside while nothing plays.
            visible: !(modelData === "media" && options.hide && !Media.available)
            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
            implicitWidth: chip.implicitWidth
            implicitHeight: root.chipHeight

            Accessible.role: Accessible.Button
            Accessible.name: (info ? info.label : "") + (modelData === "power" ? ", " + power.modeName(PowerProfiles.profile) : "")
            Accessible.onPressAction: Shell.openWidget(modelData, root.screen, false, middle())
            // Its middle on the screen (the bar spans the screen), so the
            // panel opens right at it.
            function middle() { return slot.mapToItem(null, slot.width / 2, 0).x }
            Connections {
                target: Shell
                function onWidgetAsked(kind, withSettings) {
                    if (kind === slot.modelData && slot.visible && root.screen === Shell.here())
                        Shell.openWidget(kind, root.screen, withSettings, slot.middle())
                }
            }

            // Under the chip: its own buttons (play, power modes) come first.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) Shell.openWidget(slot.modelData, root.screen, true, slot.middle())
                    else if (slot.modelData === "record") Capture.toggleRecording()
                    else if (slot.modelData === "media" && slot.options.click === "toggle") Media.toggle()
                    else Shell.openWidget(slot.modelData, root.screen, false, slot.middle())
                }
                property real wheelSum: 0
                onWheel: wheel => {
                    if (slot.modelData !== "power" && !(slot.modelData === "media" && slot.options.wheel === true)) { wheel.accepted = false; return }
                    wheelSum += wheel.angleDelta.y
                    const notches = Math.trunc(wheelSum / 120)
                    if (notches === 0) return
                    wheelSum -= notches * 120
                    if (slot.modelData === "media") { if (notches > 0) Media.previous(); else Media.next() }
                    else power.step(notches > 0 ? 1 : -1)
                }
            }
            BarChip {
                id: chip
                anchors.verticalCenter: parent.verticalCenter
                kind: slot.modelData
                options: slot.options
                ch: root.chipHeight
                selected: slot.open
            }
        }
    }
    PowerMode { id: power; visible: false; width: 0; height: 0 }
}
