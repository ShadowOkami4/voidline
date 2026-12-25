import QtQuick

// Plain tooltip: inverse surface, Body Small, extra-small corners; shown
// after a short hover, below the element.
Rectangle {
    id: tip
    property string text: ""
    property bool shown: false
    visible: opacity > 0
    opacity: shown && delay.done ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Md.short3 } }
    z: 200
    anchors.top: parent.bottom
    anchors.topMargin: 6
    anchors.horizontalCenter: parent.horizontalCenter
    width: label.implicitWidth + 16
    height: 24
    radius: Md.cornerXS
    color: Md.inverseSurface
    Timer { id: delay; property bool done: false; interval: 500; running: tip.shown; onRunningChanged: if (!running) done = false; onTriggered: done = true }
    Txt { id: label; anchors.centerIn: parent; role: "bodySmall"; text: tip.text; color: Md.inverseSurfaceInk }
}
