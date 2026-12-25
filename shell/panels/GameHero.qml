import QtQuick
import qs.core

// One of the game screen's two hero pictures (GameBoard): the one `on`
// fades in on top once it has loaded; the other stays until it is covered,
// then lets go. So moving between games crossfades, without a dark flash.
Image {
    id: pic
    property bool on: false
    signal ready()
    anchors.fill: parent
    fillMode: Image.PreserveAspectCrop
    sourceSize.width: 1920
    asynchronous: true
    readonly property bool shown: on && status === Image.Ready && String(source) !== ""
    z: on ? 1 : 0
    opacity: shown ? 1 : 0
    Behavior on opacity {
        id: fade
        SequentialAnimation {
            // going: wait until the new one is in front and opaque
            PauseAnimation { duration: fade.targetValue < 0.5 ? 440 * Motion.scale : 0 }
            NumberAnimation { duration: (fade.targetValue < 0.5 ? 1 : 420) * Motion.scale; easing.type: Easing.OutCubic }
        }
    }
    onStatusChanged: if (status === Image.Ready) ready()
}
