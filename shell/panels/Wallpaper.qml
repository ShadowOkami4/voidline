import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.widgets
import qs.compositor
import qs.services

// Drawn only when a wallpaper is set in the config. Otherwise the
// compositor's own background (or another wallpaper tool) stays in charge.
//
// Still wallpapers are an image. Live wallpapers are a QML package
// (wallpaper.qml) loaded on top of their preview image. The shell hands them
// `theme` and `options` and drives their animation by calling advance(dt) at a
// capped frame rate, and not at all while paused (see docs/live-wallpapers.md).
PanelWindow {
    id: paper

    // Windows on the workspace in view hide the wallpaper on a tiling desktop.
    readonly property var activeWorkspace: Compositor.workspaces.find(w => w.active) ?? null
    readonly property bool covered: !!activeWorkspace
        && Compositor.windows.some(w => !w.minimized && w.workspace === activeWorkspace.id)
    readonly property bool paused: Config.gameMode || (Config.livePauseOnBattery && Battery.onBattery)
        || (Config.livePauseWhenCovered && covered)

    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: Shell.coverZone
    color: Theme.surface
    WlrLayershell.namespace: "voidline-wallpaper"
    WlrLayershell.layer: WlrLayer.Background

    // The picture (or live wallpaper): also what frosted widgets blur.
    Item {
        id: paperBack
        anchors.fill: parent

        Image {
            anchors.fill: parent
            source: "file://" + Config.wallpaperFor(paper.screen)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: parent.width
            sourceSize.height: parent.height
            visible: live.status !== Loader.Ready
        }

        WallpaperScene {
            id: live
            outputName: paper.screen ? paper.screen.name : ""
            paused: paper.paused
        }
    }

    // Desktop icons (main screen only), widgets and the right-click menu.
    Desktop {
        backdrop: paperBack
        main: !!paper.screen && !!Shell.mainScreen && paper.screen.name === Shell.mainScreen.name
        screenName: paper.screen ? paper.screen.name : ""
        covered: paper.covered
    }
}
