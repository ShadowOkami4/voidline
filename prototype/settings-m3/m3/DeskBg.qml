import QtQuick

// The desktop behind the shell's own screens: wallpaper and bar, with an
// optional shade (dialogs, overviews) over it.
Item {
    width: 1920; height: 1200
    property real dim: 0
    property bool bar: true
    Rectangle { anchors.fill: parent; color: Md.surfaceContainerLowest }
    Image {
        anchors.fill: parent
        source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1920
        asynchronous: true
    }
    NewBar { visible: parent.bar; anchors.fill: parent; h: 52 }
    Rectangle { anchors.fill: parent; color: Md.scrim; opacity: parent.dim }
}
