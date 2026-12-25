import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets
import qs.applets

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

    // The bar widgets: their symbols, or at full size (`chips`) the chips
    // the bar draws, every other one faded while one is `highlight`ed.
    property bool chips: false
    property bool live: true
    property string highlight: ""
    component Symbols: Row {
        id: sym
        required property string zone
        spacing: root.chips ? Widgets.barGap : 5
        Repeater {
            model: root.chips ? [] : Widgets.inZone(sym.zone).slice(0, 3)
            MIcon {
                required property string modelData
                icon: Widgets.info(modelData)?.icon ?? "widgets"
                color: M3.Md.primary
                size: root.glyph
            }
        }
        Repeater {
            model: root.chips ? Widgets.inZone(sym.zone) : []
            BarChip {
                required property string modelData
                anchors.verticalCenter: parent.verticalCenter
                kind: modelData
                live: root.live && root.visible
                ch: Math.min(30, root.barHeight - 12)
                opacity: root.highlight === "" || root.highlight === modelData || !Widgets.bar.includes(root.highlight) ? 1 : 0.3
                Behavior on opacity { NumberAnimation { duration: M3.Md.medium2 } }
            }
        }
    }
    component Tasks: Row {
        property int extent: root.glyph
        property bool start: true
        spacing: 6
        LogoMark { visible: parent.start; size: parent.extent }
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
                    color: M3.Md.primary
                }
            }
        }
    }
    Rectangle {
        visible: Style.framed
        anchors.fill: parent
        color: "transparent"
        border.width: Math.max(2, Style.frameWidth * root.factor)
        border.color: M3.Md.barColor
        radius: Theme.cornerM
    }
    // One part of a pill, drawn small.
    component Part: Row {
        id: part
        required property string kind
        spacing: 4
        LogoMark { visible: part.kind === "start"; size: root.glyph }
        Tasks { visible: part.kind === "tasks"; start: false }
        Row {
            visible: part.kind === "workspaces"
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3
            Repeater {
                model: Compositor.workspaces.slice(0, 6)
                Rectangle {
                    required property var modelData
                    width: modelData.active ? 12 : 5
                    height: 5; radius: 3
                    color: modelData.active ? M3.Md.primary : Theme.alpha(M3.Md.surfaceInk, modelData.occupied ? 0.7 : 0.28)
                }
            }
        }
        Label {
            visible: part.kind === "clock"
            anchors.verticalCenter: parent.verticalCenter
            text: Qt.formatTime(clock.date, Config.clock24h ? "HH:mm" : "h:mm AP")
            font.pixelSize: 10; font.weight: Font.Bold
        }
        MIcon { visible: part.kind === "tray"; icon: "keyboard_arrow_up"; size: root.glyph; color: M3.Md.surfaceVariantInk }
        MIcon { visible: part.kind === "status"; icon: Network.icon; size: root.glyph }
        MIcon { visible: part.kind === "status"; icon: Audio.icon; size: root.glyph }
        Repeater {
            model: part.kind === "windows" ? 3 : 0
            Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 7; height: 7; radius: 4; color: Theme.alpha(M3.Md.surfaceInk, 0.5) }
        }
    }
    component MiniPill: Rectangle {
        id: mp
        required property string side
        visible: Style.pills[side].length > 0
        y: parent.height - root.barHeight + (root.barHeight - height) / 2 - 3
        height: root.barHeight * 0.8
        width: mpRow.implicitWidth + height * 0.6
        radius: height / 2
        color: M3.Md.barColor
        Row {
            id: mpRow
            anchors.centerIn: parent
            spacing: Math.max(3, Style.pillGap * root.factor * 1.5)
            Repeater {
                model: Style.pills[mp.side]
                Part { required property string modelData; kind: modelData; anchors.verticalCenter: parent.verticalCenter }
            }
            Symbols { zone: mp.side; visible: root.chips || root.width > 500; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    MiniPill { visible: Style.winPills && Style.pills.left.length > 0; side: "left"; x: 6 }
    MiniPill { visible: Style.winPills && Style.pills.center.length > 0; side: "center"; x: (parent.width - width) / 2 }
    MiniPill { visible: Style.winPills && Style.pills.right.length > 0; side: "right"; x: parent.width - width - 6 }

    Rectangle {
        visible: !Style.winPills
        width: parent.width
        height: root.barHeight
        y: Style.windows ? parent.height - height : 0
        color: M3.Md.barColor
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
            Symbols { zone: "left"; visible: root.chips || root.width > 500 }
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
                        color: modelData.active ? M3.Md.primary : Theme.alpha(M3.Md.surfaceInk, modelData.occupied ? 0.7 : 0.28)
                    }
                }
            }
            Symbols { zone: "center"; visible: root.chips || root.width > 500 }
        }
        Row {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 5
            Symbols { zone: "right"; visible: root.chips || root.width > 500 }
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
        color: Theme.alpha(M3.Md.surfaceContainerLow, 0.9)
        border.color: M3.Md.outlineVariant
        Tasks { id: dock; anchors.centerIn: parent; extent: Math.round(root.dockHeight * 0.65) }
    }
}
