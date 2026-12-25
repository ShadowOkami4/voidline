import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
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

    // A window that is not floating on this screen's workspace in view hides
    // the wallpaper; floating ones leave most of it in sight.
    readonly property bool covered: Compositor.covered(name)
    // Locked: the lock screen plays the wallpaper itself, so this copy
    // (video, live) rests. A scene is rendered by another program, which
    // the lock screen takes its frames from: that one keeps going.
    readonly property bool lockShown: Shell.locked || Shell.previewLock
    readonly property bool paused: GamingMode.active || (Config.livePauseOnBattery && Battery.onBattery)
        || (Config.livePauseWhenCovered && covered) || (lockShown && !engine)

    readonly property string name: paper.screen ? paper.screen.name : ""
    readonly property string entry: Config.entryFor(name)
    readonly property bool main: !!paper.screen && !!Shell.mainScreen && paper.screen.name === Shell.mainScreen.name
    // A Wallpaper Engine scene drawn by rl-wallpaper-engine beneath this
    // window: move up a layer and let it show through once it draws.
    readonly property bool engine: EngineRenderer.meant(name)
    Component.onCompleted: EngineRenderer.enabled = true
    readonly property bool engineDrawing: EngineRenderer.shows(name)
    // The wallpaper picker tries a picture here (its still only).
    readonly property bool previewing: Shell.wallPreviewOn(name)
    // A video's sound comes from the first screen that shows it.
    readonly property string videoKey: Config.videoOf(entry)
    readonly property bool audible: videoKey.length > 0 && Config.wpGet(videoKey, "sound", false) && !paper.paused
        && (Quickshell.screens.find(s => Config.videoOf(Config.entryFor(s.name)) === videoKey)?.name ?? "") === name

    anchors { top: true; bottom: true; left: true; right: true }
    exclusiveZone: Shell.coverZone
    // Always see-through: a window made opaque is taken as opaque by the
    // compositor, which then skips what lies beneath (a scene stays black).
    color: "transparent"
    Rectangle {
        anchors.fill: parent
        color: Theme.surface
        opacity: paper.engineDrawing && !paper.previewing ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 500 } }
    }
    WlrLayershell.namespace: "voidline-wallpaper"
    WlrLayershell.layer: engine ? WlrLayer.Bottom : WlrLayer.Background

    // The picture (or live wallpaper): also what frosted widgets blur.
    // While a scene draws beneath, all of it is out of sight; glass widgets
    // still see it, since what they sample ignores this item's own opacity
    // (not that of its children).
    Item {
        id: paperBack
        objectName: "voidlineDesktopBack"
        anchors.fill: parent
        opacity: paper.engineDrawing && !paper.previewing ? 0 : 1
        Behavior on opacity { NumberAnimation { duration: 500 } }

        // A picture, or a video over its still picture.
        WallpaperView {
            readonly property var place: Config.fitFor(paper.screen ? paper.screen.name : "")
            anchors.fill: parent
            still: paper.previewing ? Shell.wallPreview.still : Config.wallpaperFor(paper.screen)
            video: paper.previewing ? "" : Config.videoFor(paper.screen)
            fit: paper.previewing ? "fill" : place.fit
            align: paper.previewing ? "center" : place.align
            playing: !paper.paused
            audible: paper.audible
            volume: Config.wpGet(paper.videoKey, "volume", 50) / 100
            speed: Config.wpGet(paper.videoKey, "speed", 1)
            visible: paper.previewing || live.status !== Loader.Ready
        }

        // While a scene starts: soft light in the theme's colours, its
        // preview as a card (whole, not blown up to the screen), the M3
        // loading indicator, its name and how far it is. Fades away once
        // the scene draws.
        Item {
            id: loading
            anchors.fill: parent
            readonly property bool wanted: paper.engine && !paper.engineDrawing && !paper.previewing
            opacity: wanted ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: 700; easing.type: Easing.InOutCubic } }
            readonly property string still: Config.stillOf(paper.entry)
            readonly property var item: Wallpapers.engineItem(Config.engineOf(paper.entry))
            readonly property int stage: EngineRenderer.stageOf(paper.name)
            readonly property bool failed: EngineRenderer.problem.length > 0 && !EngineRenderer.installed

            ScenePlaceholder {
                anchors.fill: parent
                moving: loading.visible
            }

            Column {
                anchors.centerIn: parent
                spacing: 28

                // The preview, whole, with the loading indicator on its corner.
                Item {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 248
                    height: 248
                    Rectangle {
                        id: card
                        anchors.fill: parent
                        radius: Theme.cornerXL + 8
                        color: Theme.surfaceContainerHigh
                        border.width: 1
                        border.color: Theme.alpha(Theme.outlineVariant, 0.6)
                        ClippingRectangle {
                            anchors.fill: parent
                            anchors.margins: 6
                            radius: card.radius - 6
                            color: Theme.surfaceContainerHighest
                            Image {
                                id: thumb
                                anchors.fill: parent
                                source: loading.still ? "file://" + loading.still : ""
                                sourceSize: Qt.size(472, 472)
                                fillMode: Image.PreserveAspectFit
                                asynchronous: true
                                opacity: status === Image.Ready ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: 300 } }
                            }
                            MIcon {
                                anchors.centerIn: parent
                                visible: thumb.status !== Image.Ready
                                icon: "wallpaper"
                                size: 48
                                color: Theme.inkMuted
                            }
                        }
                    }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: -18
                        width: 76
                        height: 76
                        radius: width / 2
                        color: Theme.primaryContainer
                        border.width: 4
                        border.color: Theme.surface
                        visible: !loading.failed
                        Blob {
                            id: shape
                            anchors.centerIn: parent
                            size: 44
                            fill: Theme.primary
                            property int step: 0
                            lobes: [4, 9, 5, 8, 0][step % 5]
                            RotationAnimator on rotation {
                                running: loading.visible && !Config.reduceMotion
                                from: 0; to: 360
                                duration: 2400
                                loops: Animation.Infinite
                            }
                            Timer {
                                interval: 650
                                running: loading.visible
                                repeat: true
                                onTriggered: shape.step += 1
                            }
                        }
                    }
                }

                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(implicitWidth, 560)
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: loading.item ? loading.item.title : Lang.t("Wallpaper Engine scene")
                        font.pixelSize: Theme.textTitle + 4
                        font.weight: Font.Bold
                        color: Theme.ink
                    }
                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: loading.failed ? Lang.t("rl-wallpaper-engine was not found")
                            : loading.stage >= 3 ? Lang.t("Almost there…") : Lang.t("Starting the renderer…")
                        font.pixelSize: Theme.textLabel + 2
                        color: Theme.inkMuted
                    }
                }

                // Progress: one pill per stage, the current one long.
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 6
                    visible: !loading.failed
                    Repeater {
                        model: 3
                        Rectangle {
                            required property int index
                            readonly property bool now: index === Math.min(loading.stage, 2)
                            width: now ? 28 : 8
                            height: 8
                            radius: 4
                            color: index <= loading.stage ? Theme.primary : Theme.alpha(Theme.ink, 0.18)
                            Behavior on width { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 250 } }
                        }
                    }
                }
            }
        }

        // A scene is drawn by rl-wallpaper-engine, another program. The
        // glass of cards it draws itself (EngineGlass); for the clock's glass
        // digits it writes a small copy of the screen about ten times a
        // second. Until it draws, glass sees the scene's preview picture above.
        Image {
            id: sceneCopy
            anchors.fill: parent
            readonly property bool wanted: paper.engineDrawing && !paper.paused
                && EngineRenderer.framesOn && Widgets.copyOn(paper.name, paper.main)
            onWantedChanged: EngineGlass.setCopy(paper.name, wanted)
            Component.onCompleted: EngineGlass.setCopy(paper.name, wanted)
            property int tick: 0
            // The previous copy stays while the next one loads.
            visible: wanted && !paper.previewing && (status === Image.Ready || (status === Image.Loading && implicitWidth > 0))
            source: wanted ? "file://" + EngineRenderer.framePath(paper.name) + "?" + tick : ""
            cache: false
            asynchronous: true
            retainWhileLoading: true
            Timer {
                interval: 100
                running: sceneCopy.wanted
                repeat: true
                onTriggered: sceneCopy.tick += 1
            }
        }

        WallpaperScene {
            id: live
            outputName: paper.screen ? paper.screen.name : ""
            paused: paper.paused
            visible: !paper.previewing
        }

        // A scene rl-wallpaper-engine cannot show: its preview stays, with
        // the code on a small chip (the reason is in Settings > Wallpaper).
        Rectangle {
            id: engineError
            readonly property var err: EngineRenderer.errorOf(paper.name)
            visible: !!err && !paper.previewing && !paper.engineDrawing
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 24
            width: errRow.implicitWidth + 20
            height: 28
            radius: 14
            color: Theme.alpha(Theme.surfaceContainerHigh, 0.82)
            border.width: 1
            border.color: Theme.alpha(Theme.error, 0.45)
            Row {
                id: errRow
                anchors.centerIn: parent
                spacing: 6
                MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "error"; size: 16; color: Theme.error }
                Label {
                    anchors.verticalCenter: parent.verticalCenter
                    text: engineError.err ? EngineRenderer.errorLabel(engineError.err.code) : ""
                    font.pixelSize: Theme.textLabel
                    font.weight: Font.Bold
                    color: Theme.ink
                }
            }
        }
    }

    // Desktop icons (main screen only), widgets and the right-click menu.
    onWidthChanged: EngineGlass.setSize(name, width, height)
    onHeightChanged: EngineGlass.setSize(name, width, height)
    onNameChanged: EngineGlass.setSize(name, width, height)

    Desktop {
        backdrop: paperBack
        main: paper.main
        screenName: paper.screen ? paper.screen.name : ""
        covered: paper.covered
    }
}
