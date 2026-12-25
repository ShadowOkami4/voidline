import QtQuick
import qs.core

// A wallpaper as it fills one screen: a picture, or a video over its still
// picture, placed by `fit` and `align` (see Config.fitFor). Drawn at the
// screen's own size and scaled to the item, so a small preview shows exactly
// what the screen shows, "center" and "tile" included.
Item {
    id: root
    property string still: ""
    property string video: ""
    property string fit: "fill"
    property string align: "center"
    // The screen in logical pixels; the item may be smaller (a preview).
    property real screenWidth: width
    property real screenHeight: height
    property bool playing: true
    // Sound of a video (one screen plays it), volume 0-1 and speed.
    property bool audible: false
    property real volume: 0.5
    property real speed: 1
    readonly property bool videoReady: videoLayer.status === Loader.Ready && !!videoLayer.item && videoLayer.item.ready
    clip: true

    Item {
        id: canvas
        width: root.screenWidth
        height: root.screenHeight
        scale: root.screenWidth > 0 ? root.width / root.screenWidth : 1
        transformOrigin: Item.TopLeft
        readonly property bool natural: root.fit === "center" || root.fit === "tile"

        Image {
            anchors.fill: parent
            visible: !root.videoReady
            source: root.still.length > 0 ? "file://" + root.still : ""
            asynchronous: true
            cache: false
            fillMode: ({ fill: Image.PreserveAspectCrop, fit: Image.PreserveAspectFit, stretch: Image.Stretch,
                center: Image.Pad, tile: Image.Tile })[root.fit] ?? Image.PreserveAspectCrop
            horizontalAlignment: root.align === "left" ? Image.AlignLeft : (root.align === "right" ? Image.AlignRight : Image.AlignHCenter)
            verticalAlignment: root.align === "top" ? Image.AlignTop : (root.align === "bottom" ? Image.AlignBottom : Image.AlignVCenter)
            // Natural size for centre and tile; otherwise no more pixels than shown.
            sourceSize: canvas.natural ? undefined : Qt.size(Math.ceil(root.width * Math.max(1, Screen.devicePixelRatio)), Math.ceil(root.height * Math.max(1, Screen.devicePixelRatio)))
        }

        Loader {
            id: videoLayer
            anchors.fill: parent
            active: root.video.length > 0
            source: "WallpaperVideo.qml"
            onLoaded: {
                item.source = Qt.binding(() => "file://" + root.video)
                item.fit = Qt.binding(() => root.fit)
                item.running = Qt.binding(() => root.playing)
                item.audible = Qt.binding(() => root.audible)
                item.level = Qt.binding(() => root.volume)
                item.speed = Qt.binding(() => root.speed)
            }
        }
    }
}
