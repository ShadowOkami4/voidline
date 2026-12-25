import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.widgets

// Snap layouts (Super + Z), as the prototype draws them (MenusMock): put the
// active window into a half, a third or a corner of the screen, or move it
// to the next screen. The window leaves the tiling for that and floats in
// the chosen place; "Back into the tiling" undoes it.
PanelSurface {
    id: root

    open: Shell.panel === "snap"
    anchor: "center"
    panelWidth: 720
    panelHeight: body.implicitHeight + 56

    // Each layout is a list of zones as shares of the screen: x, y, w, h.
    readonly property var layouts: [
        [{ x: 0, y: 0, w: 0.5, h: 1 }, { x: 0.5, y: 0, w: 0.5, h: 1 }],
        [{ x: 0, y: 0, w: 2 / 3, h: 1 }, { x: 2 / 3, y: 0, w: 1 / 3, h: 1 }],
        [{ x: 0, y: 0, w: 1 / 3, h: 1 }, { x: 1 / 3, y: 0, w: 1 / 3, h: 1 }, { x: 2 / 3, y: 0, w: 1 / 3, h: 1 }],
        [{ x: 0, y: 0, w: 0.5, h: 1 }, { x: 0.5, y: 0, w: 0.5, h: 0.5 }, { x: 0.5, y: 0.5, w: 0.5, h: 0.5 }],
        [{ x: 0, y: 0, w: 0.5, h: 0.5 }, { x: 0.5, y: 0, w: 0.5, h: 0.5 }, { x: 0, y: 0.5, w: 0.5, h: 0.5 }, { x: 0.5, y: 0.5, w: 0.5, h: 0.5 }],
        [{ x: 0.15, y: 0.1, w: 0.7, h: 0.8 }]
    ]

    // The window that was active when the panel opened.
    property var target: null
    // The screen after this one, to move the window to.
    property var nextScreen: null
    onOpenChanged: {
        if (!open) return
        target = Compositor.focusedWindow
        const all = Quickshell.screens
        const here = Shell.here()
        const i = all.findIndex(s => here && s.name === here.name)
        nextScreen = all.length > 1 ? all[(i + 1) % all.length] : null
    }

    function place(zone) {
        const win = target
        Shell.close()
        if (win) Compositor.snap(win.id, zone)
    }

    Column {
        id: body
        x: 28
        y: 28
        width: parent.width - 56
        spacing: 18

        Item {
            width: parent.width; height: 56
            opacity: root.shown(0)
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - keyCap.width - 16
                M3.Txt { role: "titleLarge"; text: Lang.t("Arrange window") }
                M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                    text: root.target ? (root.target.title || root.target.appId) : Lang.t("No window is active.") }
            }
            Rectangle {
                id: keyCap
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: kz.implicitWidth + 22; height: 34; radius: 10
                color: M3.Md.surfaceContainerHighest; border.width: 1; border.color: M3.Md.outlineVariant
                M3.Txt { id: kz; anchors.centerIn: parent; role: "labelLarge"; text: "Super + Z" }
            }
        }

        Grid {
            columns: 3
            spacing: 14
            opacity: root.target ? 1 : 0.4
            enabled: !!root.target

            Repeater {
                model: root.layouts
                // A small picture of the screen with its zones; a zone is a target.
                Rectangle {
                    id: mini
                    required property var modelData
                    required property int index
                    readonly property bool hot: hover.hovered
                    width: (body.width - 28) / 3
                    height: width * 9 / 16
                    radius: 18
                    color: hot ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                    opacity: root.shown(1 + index * 0.3)
                    Behavior on color { ColorAnimation { duration: Motion.effects } }
                    HoverHandler { id: hover }

                    Repeater {
                        model: mini.modelData
                        M3.Interactive {
                            required property var modelData
                            x: 10 + modelData.x * (mini.width - 20) + 3
                            y: 10 + modelData.y * (mini.height - 20) + 3
                            width: modelData.w * (mini.width - 20) - 6
                            height: modelData.h * (mini.height - 20) - 6
                            restRadius: 8; pressedRadius: 4
                            showLayer: false
                            color: hovered ? M3.Md.primary : mini.hot ? M3.Md.alpha(M3.Md.secondaryContainerInk, 0.25) : M3.Md.surfaceContainerHighest
                            Behavior on color { ColorAnimation { duration: Motion.effectsFast } }
                            onClicked: root.place(modelData)
                        }
                    }
                }
            }
        }

        Row {
            spacing: 10
            enabled: !!root.target
            opacity: (enabled ? 1 : 0.4) * root.shown(3)
            M3.Button { variant: "tonal"; icon: "grid_view"; text: Lang.t("Back into the tiling")
                onClicked: { const w = root.target; Shell.close(); if (w) Compositor.tile(w.id) } }
            M3.Button { variant: "text"; icon: "fullscreen"; text: Lang.t("Fill the screen")
                onClicked: { const w = root.target; Shell.close(); if (w) Compositor.toggleMaximize(w.id) } }
            M3.Button {
                visible: !!root.nextScreen && Compositor.canMoveToScreen
                variant: "text"; icon: "open_in_new"
                text: root.nextScreen ? Lang.t("Move to %1", root.nextScreen.name) : ""
                onClicked: { const w = root.target, o = root.nextScreen; Shell.close(); if (w && o) Compositor.moveToScreen(w.id, o.name) }
            }
        }
    }
}
