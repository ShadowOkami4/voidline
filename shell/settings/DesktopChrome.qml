import Quickshell
import QtQuick
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// A passive miniature. Draw status and tasks without opening panels, registering
// tray items or instantiating a second set of interactive bar widgets.
Item {
    id: root
    property real factor: 1
    readonly property real barHeight: Math.max(19, Style.barHeight * factor)
    readonly property real dockHeight: Math.max(26, Style.dockHeight * factor)
    readonly property int glyph: Math.round(Math.min(17, barHeight * 0.62))
    readonly property var tasks: Compositor.taskWindows.slice(0, Math.min(7, Math.floor(width / 90)))
    enabled: false
    SystemClock { id: clock; precision: SystemClock.Minutes }

    component Symbols: Row {
        required property string zone
        spacing: 5
        Repeater {
            model: Widgets.inZone(parent.zone).slice(0, 3)
            MIcon {
                required property string modelData
                icon: Widgets.info(modelData)?.icon ?? "widgets"
                color: Theme.primary
                size: root.glyph
            }
        }
    }
    component Tasks: Row {
        property int extent: root.glyph
        spacing: 6
        LogoMark { size: parent.extent }
        Repeater {
            model: root.tasks
            AppIcon {
                required property var modelData
                size: parent.extent
                icon: Apps.iconNameFor(modelData.appId)
                name: modelData.appId || modelData.title
                opacity: modelData.minimized ? 0.55 : 1
                Rectangle {
                    visible: parent.modelData.focused
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height + 1
                    width: parent.width * 0.65; height: 2; radius: 1
                    color: Theme.primary
                }
            }
        }
    }
    Rectangle {
        visible: Style.framed
        anchors.fill: parent
        color: "transparent"
        border.width: Math.max(2, Style.frameWidth * root.factor)
        border.color: Style.barColor
        radius: Theme.cornerM
    }
    Rectangle {
        width: parent.width
        height: root.barHeight
        y: Style.windows ? parent.height - height : 0
        color: Style.barColor
        Row {
            id: left
            anchors.left: parent.left
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            LogoMark { visible: !Style.windows; size: root.glyph }
            Label {
                visible: !Style.windows
                text: Style.macos ? Lang.t("Settings") : Qt.formatTime(clock.date, Config.clock24h ? "HH:mm" : "h:mm AP")
                font.pixelSize: 10; font.weight: Font.Bold
            }
            Symbols { zone: "left"; visible: root.width > 500 }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: Style.windows && Config.winAlign === "left" ? left.x + left.width + 6 : (parent.width - width) / 2
            spacing: 8
            Tasks { visible: Style.windows }
            Row {
                visible: !Style.windows
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Repeater {
                    model: Compositor.workspaces.slice(0, 9)
                    Rectangle {
                        required property var modelData
                        width: modelData.active ? 13 : 5
                        height: 5; radius: 3
                        color: modelData.active ? Theme.primary : Theme.alpha(Theme.ink, modelData.occupied ? 0.7 : 0.28)
                    }
                }
            }
            Symbols { zone: "center"; visible: root.width > 500 }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Symbols { zone: "right"; visible: root.width > 500 }
            MIcon { icon: Network.icon; size: root.glyph }
            MIcon { icon: Audio.icon; size: root.glyph }
            MIcon { visible: Battery.available; icon: Battery.icon; size: root.glyph }
            Label {
                visible: !Style.voidline
                text: Qt.formatTime(clock.date, Config.clock24h ? "HH:mm" : "h:mm AP")
                font.pixelSize: 10; font.weight: Font.Bold
            }
        }
    }
    Rectangle {
        visible: Style.dock
        width: dock.width + 18
        height: root.dockHeight
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - height - 4
        radius: height * 0.42
        color: Theme.alpha(Theme.surfaceContainer, 0.9)
        border.color: Theme.outlineVariant
        Tasks { id: dock; anchors.centerIn: parent; extent: Math.round(root.dockHeight * 0.65) }
    }
}
