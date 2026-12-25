import Quickshell.Widgets
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Running windows as icons (Windows taskbar and macOS dock).
// Click: focus, or minimise if already focused, or restore if minimised.
// Middle click: close. Minimised windows are dimmed with a hollow indicator.
// The focused window sits in a tonal cell; running ones carry a pill under
// the icon, wide and in the primary colour for the focused one.
Row {
    id: root

    property int iconSize: 28
    property int cell: 44
    // "bar": indicator line under the icon. "dot": small dot (dock).
    property string indicator: "bar"
    spacing: 4

    // Apps pinned in the launcher that have no window open come first, as
    // cells that start them.
    property bool pins: true
    readonly property var idle: pins ? Apps.pinned.map(id => Apps.all.find(e => e.id === id))
        .filter(e => !!e && !Compositor.taskWindows.some(w => Apps.forAppId(w.appId)?.id === e.id)) : []
    Repeater {
        model: root.idle
        Pressable {
            id: pin
            required property var modelData
            width: root.cell
            height: root.cell
            restRadius: Math.round(root.cell * 0.32)
            pressedRadius: Theme.cornerS
            tint: M3.Md.barPal.ink
            label: modelData.name
            onClicked: Apps.launch(modelData)
            AppIcon {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: root.indicator === "dot" ? 0 : -1
                size: root.iconSize
                icon: pin.modelData.icon || ""
                name: pin.modelData.name
                scale: pin.pressed ? 0.86 : 1
                Behavior on scale { Spring {} }
            }
        }
    }

    Repeater {
        model: Compositor.taskWindows

        Pressable {
            id: task
            required property var modelData
            width: root.cell
            height: root.cell
            restRadius: Math.round(root.cell * 0.32)
            pressedRadius: Theme.cornerS
            tint: M3.Md.barPal.ink
            color: modelData.focused ? M3.Md.alpha(M3.Md.barPal.ink, 0.10) : "transparent"
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            label: (modelData.title || modelData.appId || "") + (modelData.minimized ? ", " + Lang.t("minimised") : "")
            selected: modelData.focused
            Behavior on color { Tint {} }

            onClicked: mouse => {
                const live = Compositor.task(modelData?.id)
                if (!live) return
                if (mouse.button === Qt.MiddleButton) Compositor.closeWindow(live.id)
                else Compositor.activate(live)
            }

            AppIcon {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: root.indicator === "dot" ? 0 : -1
                size: root.iconSize
                icon: Apps.iconNameFor(task.modelData.appId)
                name: task.modelData.appId
                opacity: task.modelData.minimized ? 0.45 : 1
                scale: task.pressed ? 0.86 : 1
                Behavior on scale { Spring {} }
                Behavior on opacity { Fade {} }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: root.indicator === "dot" ? parent.height + 1 : parent.height - 3
                height: 4
                width: root.indicator === "dot" ? (task.modelData.focused ? 14 : 5) : (task.modelData.focused ? 18 : 6)
                radius: 2
                color: task.modelData.focused ? M3.Md.primary
                    : (task.modelData.minimized ? "transparent" : (root.indicator === "dot" ? M3.Md.barPal.ink : M3.Md.barPal.inkVar))
                border.width: task.modelData.minimized ? 1 : 0
                border.color: M3.Md.barPal.inkVar
                Behavior on width { Spring {} }
                Behavior on color { Tint {} }
            }
        }
    }
}
