import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// The macOS dock itself: the launcher tile, the apps, a divider and the
// trash on a floating rounded plate. Dock.qml shows it at the screen's
// bottom edge; Settings shows it in the desktop preview.
Rectangle {
    id: plate
    property var screen: null
    readonly property bool hovered: plateHover.hovered
    signal hover(bool on)
    width: row.implicitWidth + 24
    height: Style.dockHeight
    radius: 26
    // The bar's tone (Settings > Styles > Desktop); a neutral dock sits
    // a step lower than the menu bar, at its own opacity.
    color: M3.Md.alpha(M3.Md.barTone === "neutral" && !M3.Md.barOwnColour ? M3.Md.surfaceContainerLow : M3.Md.barPal.bg,
        Math.max(0, Math.min(100, Config.dockOpacity)) / 100)
    border.width: 1
    border.color: M3.Md.alpha(M3.Md.barPal.line, 0.7)
    Behavior on width { Spring {} }
    HoverHandler { id: plateHover; onHoveredChanged: plate.hover(hovered) }

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 10

        // The launcher: the mark on a tile in the primary colour.
        Pressable {
            id: apps
            anchors.verticalCenter: parent.verticalCenter
            width: 52; height: 52
            restRadius: 17; pressedRadius: 12
            color: selected ? M3.Md.primaryContainer : M3.Md.primary
            tint: selected ? M3.Md.primaryContainerInk : M3.Md.primaryInk
            selected: Shell.panel === "launcher"
            label: Lang.t("Apps")
            onClicked: Shell.toggle("launcher", plate.screen)
            Behavior on color { Tint {} }
            MIcon {
                anchors.centerIn: parent
                visible: Config.startIcon === "symbol"
                icon: "apps"; size: 28
                color: apps.selected ? M3.Md.primaryContainerInk : M3.Md.primaryInk
            }
            LogoMark {
                anchors.centerIn: parent
                visible: Config.startIcon !== "symbol"
                mono: Config.startIcon === "mono"
                tint: apps.selected ? M3.Md.primaryContainerInk : M3.Md.primaryInk
                size: 30
            }
        }

        TaskList {
            anchors.verticalCenter: parent.verticalCenter
            iconSize: 44
            cell: 52
            indicator: "dot"
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: 1
            height: 44
            color: M3.Md.barPal.line
        }

        // The trash, opened in the file manager.
        Pressable {
            anchors.verticalCenter: parent.verticalCenter
            width: 52; height: 52
            restRadius: 17; pressedRadius: 12
            color: M3.Md.barPal.chip
            tint: M3.Md.barPal.ink
            label: Lang.t("Trash")
            onClicked: Quickshell.execDetached(["gio", "open", "trash:///"])
            MIcon { anchors.centerIn: parent; icon: "delete"; size: 28; color: M3.Md.barPal.inkVar }
        }
    }
}
