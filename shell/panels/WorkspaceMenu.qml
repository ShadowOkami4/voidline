import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Right click on a workspace dot, as the prototype draws it (MenusMock):
// the number and its name (typed in place), bring the active window over,
// or jump to one of the windows that live there.
PanelSurface {
    id: root

    open: Shell.panel === "workspace" && !!Shell.workspaceTarget
    anchor: Style.workspaceAnchor
    panelWidth: 380
    panelHeight: column.implicitHeight + 28
    Behavior on panelHeight { Spring { duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }

    // The workspace as the compositor lists it now (the one that was clicked
    // may be an old copy by the time a button is pressed).
    readonly property var target: Shell.workspaceTarget
    readonly property var spaces: Compositor.name === "niri" && target?.output && Compositor.backend
        ? Compositor.backend.workspacesFor(target.output) : Compositor.workspaces
    readonly property var space: target ? (spaces.find(w => w.id === target.id) ?? null) : null
    readonly property var windows: space ? Compositor.windows.filter(w => w.workspace === space.id && !w.minimized) : []
    readonly property var active: Compositor.focusedWindow
    readonly property bool canBring: !!active && !!space && active.workspace !== space.id

    onOpenChanged: if (open && space) name.text = Config.workspaceName(space.index)

    Column {
        id: column
        x: 12
        y: 12
        width: parent.width - 24
        spacing: 2

        // the number, and the name (saved as you type)
        Item {
            width: parent.width; height: 72
            opacity: root.shown(0)
            Rectangle {
                x: 8; anchors.verticalCenter: parent.verticalCenter
                width: 44; height: 44; radius: 22
                color: root.space && root.space.active ? M3.Md.primary : M3.Md.surfaceContainerHighest
                M3.Txt { anchors.centerIn: parent; role: "titleMedium"; text: root.space ? String(root.space.index) : ""
                    color: root.space && root.space.active ? M3.Md.primaryInk : M3.Md.surfaceInk }
            }
            Rectangle {
                x: 64; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 72; height: 52; radius: 14
                color: "transparent"
                border.width: name.activeFocus ? 2 : 1
                border.color: name.activeFocus ? M3.Md.primary : M3.Md.outline
                TextInput {
                    id: name
                    x: 16
                    width: parent.width - 16 - 44
                    height: parent.height
                    verticalAlignment: TextInput.AlignVCenter
                    maximumLength: 24
                    color: M3.Md.surfaceInk
                    selectionColor: M3.Md.primaryContainer
                    font.family: M3.Md.font
                    font.features: ({ "liga": 0, "clig": 0 })
                    font.pixelSize: 16
                    clip: true
                    onTextEdited: if (root.space) Config.setWorkspaceName(root.space.index, text)
                    Keys.onReturnPressed: Shell.close()
                    Keys.onEnterPressed: Shell.close()
                    Keys.onEscapePressed: Shell.close()
                    M3.Txt {
                        visible: name.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                        text: Lang.t("Give it a name")
                    }
                }
                M3.Icon { anchors.right: parent.right; anchors.rightMargin: 14; anchors.verticalCenter: parent.verticalCenter
                    name: "edit"; size: 20; color: name.activeFocus ? M3.Md.primary : M3.Md.surfaceVariantInk }
                MouseArea { anchors.fill: parent; cursorShape: Qt.IBeamCursor; onPressed: mouse => { name.forceActiveFocus(); mouse.accepted = false } }
            }
        }

        MenuRow {
            icon: "move_down"
            text: Lang.t("Move the active window here")
            on: root.canBring
            enabled: root.canBring
            opacity: (root.canBring ? 1 : 0.38) * root.shown(1)
            onClicked: { Compositor.moveToWorkspace(root.active.id, root.space); Shell.close() }
        }
        MenuSep { opacity: root.shown(1.5) }
        MenuHead {
            text: root.windows.length > 0 ? Lang.t("Windows here") : Lang.t("No windows here")
            color: root.windows.length > 0 ? M3.Md.primary : M3.Md.surfaceVariantInk
            opacity: root.shown(2)
        }
        Repeater {
            model: root.windows.slice(0, 8)
            MenuRow {
                id: row
                required property var modelData
                required property int index
                readonly property real arrived: root.shown(2.5 + index * 0.5)
                image: Quickshell.iconPath(Apps.iconNameFor(modelData.appId), true)
                text: modelData.title || modelData.appId
                trail: modelData.focused ? Lang.t("active") : ""
                opacity: arrived
                transform: Translate { y: (1 - row.arrived) * 14 }
                onClicked: { Shell.close(); Compositor.activate(modelData) }
            }
        }
    }
}
