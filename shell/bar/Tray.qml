import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Window
import qs.core
import qs.widgets

Row {
    id: root

    required property var window
    spacing: 2
    visible: SystemTray.items.values.length > 0

    Repeater {
        model: SystemTray.items

        Pressable {
            id: item
            required property var modelData
            width: 28
            height: 28
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            selected: Shell.panel === "tray" && Shell.trayItem === modelData
            label: modelData.tooltipTitle || modelData.title || modelData.id || ""
            // Scrolling over an icon is passed on (volume for players, for example).
            wheelEnabled: true
            onWheel: wheel => modelData.scroll(wheel.angleDelta.y, false)

            onClicked: mouse => {
                const menuFirst = Config.trayMenuFirst && modelData.hasMenu
                if (mouse.button === Qt.MiddleButton) {
                    modelData.secondaryActivate()
                } else if (modelData.onlyMenu || mouse.button === (menuFirst ? Qt.LeftButton : Qt.RightButton)) {
                    if (modelData.hasMenu) Shell.openTray(modelData, root.window.screen, item.mapToItem(null, item.width / 2, 0).x)
                } else {
                    modelData.activate()
                }
            }

            // Loaded at the size it is shown at, also where the bar is
            // scaled (Voidline style), so it does not come out blurred.
            IconImage {
                readonly property real k: Style.voidline ? Style.voidScale * Screen.devicePixelRatio : Screen.devicePixelRatio
                anchors.centerIn: parent
                implicitSize: Math.round(18 * k)
                scale: 1 / k
                source: item.modelData.icon
            }
        }
    }
}
