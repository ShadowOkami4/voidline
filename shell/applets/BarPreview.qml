import Quickshell
import Quickshell.Services.SystemTray
import QtQuick
import qs.core
import qs.compositor
import qs.m3 as M3
import qs.services
import qs.widgets

// The Voidline bar drawn at full size for the Settings previews (scale it
// down from outside): one strip along the top that runs on as a thin frame
// around the screen, the clock left, launcher and workspaces in the middle,
// the bar widgets (as their chips), tray and status right. A picture: it
// takes no clicks. `highlight` fades every other widget.
Item {
    id: bar
    property real h: 52
    property bool frame: true
    property real frameWidth: 8
    property string highlight: ""
    property bool live: true
    readonly property color barColor: M3.Md.surfaceContainer
    readonly property real ch: h - 12
    enabled: false
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: bar.live }
    function has(k) { return Widgets.bar.includes(k) }
    // The narrowest width at which the three groups still fit side by side
    // (the middle one centred): a preview can draw the bar this narrow and
    // so larger.
    readonly property real need: midRow.width + 2 * Math.max(44 + leftRow.width, rightRow.width + 40) + 48

    Rectangle {
        visible: bar.frame
        x: bar.frameWidth - 40; y: bar.h - 40
        width: bar.width - 2 * bar.frameWidth + 80; height: bar.height - bar.h - bar.frameWidth + 80
        radius: 40 + 24
        color: "transparent"
        border.width: 40; border.color: bar.barColor
    }
    Rectangle { width: parent.width; height: bar.h; color: bar.barColor }

    // left: the clock, then the widgets placed left
    Row {
        id: leftRow
        x: 44; height: bar.h; spacing: 10
        Row { spacing: 8; anchors.verticalCenter: parent.verticalCenter
            M3.Txt { role: "titleSmall"; emphasized: true; text: Qt.formatTime(clock.date, Config.clock24h === false ? "h:mm AP" : "HH:mm"); anchors.verticalCenter: parent.verticalCenter }
            Rectangle { width: 1.5; height: 16; color: M3.Md.outlineVariant; anchors.verticalCenter: parent.verticalCenter }
            M3.Txt { role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: clock.date.toLocaleDateString(Qt.locale(), "ddd dd.MM."); anchors.verticalCenter: parent.verticalCenter } }
        Repeater { model: Widgets.inZone("left")
            BarChip { required property string modelData; kind: modelData; ch: bar.ch; live: bar.live; anchors.verticalCenter: parent.verticalCenter
                opacity: bar.highlight === "" || bar.highlight === modelData || !bar.has(bar.highlight) ? 1 : 0.3
                Behavior on opacity { NumberAnimation { duration: M3.Md.medium2 } } } }
    }
    // middle: launcher and workspaces, the widgets placed in the middle
    Row {
        id: midRow
        x: (bar.width - width) / 2; height: bar.h; spacing: 10
        Rectangle { width: 44; height: 30; radius: 15; color: M3.Md.primary; anchors.verticalCenter: parent.verticalCenter
            M3.Icon { anchors.centerIn: parent; name: "apps"; size: 20; color: M3.Md.primaryInk } }
        Row { spacing: 6; anchors.verticalCenter: parent.verticalCenter
            Repeater { model: Math.max(1, Math.min(9, Compositor.workspaces.filter(w => w.id > 0).length))
                Rectangle { required property int index
                    readonly property var ws: Compositor.workspaces.filter(w => w.id > 0)[index]
                    readonly property bool on: !!ws && ws.active === true
                    width: on ? 22 : 8; height: 8; radius: 4; color: on ? M3.Md.primary : M3.Md.alpha(M3.Md.surfaceVariantInk, 0.5); anchors.verticalCenter: parent.verticalCenter } } }
        Repeater { model: Widgets.inZone("center")
            BarChip { required property string modelData; kind: modelData; ch: bar.ch; live: bar.live; anchors.verticalCenter: parent.verticalCenter
                opacity: bar.highlight === "" || bar.highlight === modelData || !bar.has(bar.highlight) ? 1 : 0.3
                Behavior on opacity { NumberAnimation { duration: M3.Md.medium2 } } } }
    }
    // right: the widgets placed right, tray, status
    Row {
        id: rightRow
        x: bar.width - width - 40; height: bar.h; spacing: 10
        Repeater { model: Widgets.inZone("right")
            BarChip { required property string modelData; kind: modelData; ch: bar.ch; live: bar.live; anchors.verticalCenter: parent.verticalCenter
                opacity: bar.highlight === "" || bar.highlight === modelData || !bar.has(bar.highlight) ? 1 : 0.3
                Behavior on opacity { NumberAnimation { duration: M3.Md.medium2 } } } }
        Row { spacing: 10; anchors.verticalCenter: parent.verticalCenter
            Repeater { model: SystemTray.items.values.slice(0, 4)
                Image { required property var modelData; width: 18; height: 18; sourceSize.width: 36; source: modelData.icon; anchors.verticalCenter: parent.verticalCenter } } }
        Row { spacing: 10; anchors.verticalCenter: parent.verticalCenter
            M3.Icon { name: Network.type === "wifi" ? "wifi" : Network.connected ? "lan" : "signal_disconnected"; size: 19 }
            M3.Icon { visible: Bt.on; name: "bluetooth"; size: 19 }
            M3.Icon { name: Audio.muted ? "volume_off" : "volume_up"; size: 19 } }
    }
}
