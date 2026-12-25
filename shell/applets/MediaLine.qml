import QtQuick
import qs.m3 as M3

// The line of the Playback widget: the progress wave, live audio bars or
// nothing (its `line` option).
Item {
    id: ln
    required property Item host
    property color ink: host.pal.accent
    property color track: M3.Md.surfaceContainerHighest
    property real amp: 3
    property bool mirror: true
    implicitHeight: host.line === "bars" ? 22 : 14
    WWave {
        visible: ln.host.line === "wave"
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width; height: Math.min(14, parent.height); amp: ln.amp
        value: ln.host.timed ? ln.host.progress : 0; running: ln.host.moving && visible; ink: ln.ink; track: ln.track
    }
    WBars {
        visible: ln.host.line === "bars"
        anchors.fill: parent
        count: Math.max(10, Math.min(32, Math.round(width / 11)))
        gap: 3; mirror: ln.mirror; ink: ln.ink
        live: ln.host.live && ln.host.line === "bars"
    }
}
