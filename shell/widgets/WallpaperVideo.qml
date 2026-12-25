import QtQuick
import QtMultimedia

// A looping video wallpaper, silent unless its sound is on. Loaded on its own, so a system without
// Qt Multimedia only loses videos (the still picture stays).
Video {
    id: video
    property string fit: "fill"
    property bool running: true
    property bool audible: false
    property real level: 0.5
    property real speed: 1
    readonly property bool ready: hasVideo && playbackState !== MediaPlayer.StoppedState
    muted: !audible
    volume: level
    playbackRate: speed
    loops: MediaPlayer.Infinite
    fillMode: fit === "fit" ? VideoOutput.PreserveAspectFit : (fit === "stretch" ? VideoOutput.Stretch : VideoOutput.PreserveAspectCrop)
    onSourceChanged: if (running) play()
    onRunningChanged: running ? play() : pause()
    Component.onCompleted: if (running && source.toString().length > 0) play()
}
