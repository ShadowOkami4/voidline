import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// The start button of the Windows style: the Voidline mark (or the apps
// symbol, Settings > Styles) on a tile in the primary container, shaped
// like the app cells beside it. On an accent bar the container would
// vanish into the bar: there the tile takes the primary colour.
Pressable {
    id: tile
    required property var screen
    property int cell: Style.taskCell
    property int glyph: Style.taskIconSize
    readonly property bool strong: M3.Md.barTone === "accent"
    readonly property bool lit: selected !== strong
    width: cell
    height: cell
    restRadius: Math.round(cell * 0.32)
    pressedRadius: Theme.cornerS
    color: lit ? M3.Md.primary : M3.Md.primaryContainer
    tint: lit ? M3.Md.primaryInk : M3.Md.primaryContainerInk
    selected: Shell.panel === "launcher"
    label: Lang.t("Apps")
    onClicked: Shell.toggle("launcher", screen)
    Behavior on color { Tint {} }

    MIcon {
        anchors.centerIn: parent
        visible: Config.startIcon === "symbol"
        icon: "grid_view"
        filled: true
        size: tile.glyph
        color: tile.lit ? M3.Md.primaryInk : M3.Md.primaryContainerInk
    }
    LogoMark {
        anchors.centerIn: parent
        visible: Config.startIcon !== "symbol"
        mono: Config.startIcon === "mono"
        tint: tile.lit ? M3.Md.primaryInk : M3.Md.primaryContainerInk
        size: tile.glyph
    }
}
