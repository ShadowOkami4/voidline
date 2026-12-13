import QtQuick
import QtQuick.Controls as QQC
import qs.core

// Keep the handle visible even with styles that fade inactive scrollbars.
QQC.ScrollBar {
    id: bar
    policy: size < 1 ? QQC.ScrollBar.AlwaysOn : QQC.ScrollBar.AlwaysOff
    interactive: true
    hoverEnabled: true
    z: 5
    padding: 2
    minimumSize: Math.min(1, 28 / Math.max(1, horizontal ? width : height))
    contentItem: Rectangle {
        implicitWidth: 10
        implicitHeight: 10
        radius: 5
        color: bar.pressed || bar.hovered ? Theme.primary : Theme.inkMuted
        opacity: bar.pressed || bar.hovered ? 1 : 0.72
    }
    background: Rectangle {
        radius: 7
        color: Theme.surfaceContainerLow
    }
}
