import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.core

// The change from one style to another, on one screen.
//
// When the style changes, this takes a picture of the screen in the old
// style and lays it over everything. Style then switches underneath, and the
// new look opens up through the picture in a shape that grows from the
// middle of the bar, turning and squaring off as it goes, while the old look
// shrinks back a little and fades.
Scope {
    id: root
    required property var screen

    Component.onCompleted: Style.shifters++
    Component.onDestruction: Style.shifters--

    property bool running: false

    Connections {
        target: Style
        function onShiftAsked() {
            reveal.stop()
            win.visible = true
            root.running = true
            shot.captureFrame()
            waitShot.restart()
        }
        function onShiftDone() {
            if (!root.running) return
            // One frame for the new style to draw before it shows through.
            startReveal.restart()
        }
    }

    // The picture is in once it has content and the overlay has been on
    // screen for a frame or two.
    Timer {
        id: waitShot
        interval: 16
        repeat: true
        property int frames: 0
        onTriggered: {
            if (!shot.hasContent) return
            if (++frames < 3) return
            frames = 0
            stop()
            Style.shotReady()
        }
    }
    Timer { id: startReveal; interval: 48; onTriggered: reveal.restart() }

    PanelWindow {
        id: win
        screen: root.screen
        visible: false
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "voidline-style-shift"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        // Clicks go through to whatever is underneath.
        mask: Region {}

        // Where the new style starts: the middle of the bar.
        readonly property point origin: Qt.point(width / 2, Style.barEdge === "bottom" ? height - Style.barHeight / 2 : Style.barHeight / 2)
        // Big enough to cover the far corners from there.
        readonly property real reach: 2.3 * Math.hypot(Math.max(origin.x, width - origin.x), Math.max(origin.y, height - origin.y))

        property real progress: 0

        ScreencopyView {
            id: shot
            anchors.fill: parent
            captureSource: root.running ? win.screen : null
            live: false
            visible: false
        }

        // The hole the new style shows through.
        Item {
            id: hole
            anchors.fill: parent
            visible: false
            layer.enabled: true

            Rectangle {
                readonly property real size: Math.max(1, win.reach * win.progress)
                width: size
                height: size
                x: win.origin.x - size / 2
                y: win.origin.y - size / 2
                // A circle that squares off as it grows, turning a quarter.
                radius: size / 2 * (1 - 0.55 * win.progress)
                rotation: 90 * win.progress - 90
                antialiasing: true
                color: "white"
            }
        }

        MultiEffect {
            id: old
            anchors.fill: parent
            source: shot
            visible: root.running && shot.hasContent
            maskEnabled: true
            maskInverted: true
            maskSource: hole
            maskThresholdMin: 0.4
            maskSpreadAtMin: 0.25
            // The old look sinks back a little as it goes.
            brightness: -0.18 * win.progress
            scale: 1 - 0.04 * win.progress
            opacity: 1 - Math.max(0, win.progress - 0.75) * 4
        }

        NumberAnimation {
            id: reveal
            target: win
            property: "progress"
            from: 0
            to: 1
            duration: Math.max(1, 1050 * Motion.scale)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.05, 0.7, 0.1, 1.0, 1, 1]
            onFinished: {
                root.running = false
                win.visible = false
                win.progress = 0
            }
        }
    }
}
