import QtQuick
import qs.m3 as M3

// The blinking red dot of a running recording.
Rectangle {
    id: dot
    property bool running: false
    width: 12; height: 12; radius: 6; color: M3.Md.error
    SequentialAnimation on opacity { running: dot.running; loops: Animation.Infinite
        NumberAnimation { to: 0.25; duration: 650 } NumberAnimation { to: 1; duration: 650 } }
}
