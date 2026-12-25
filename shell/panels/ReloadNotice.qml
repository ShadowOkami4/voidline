import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// After the shell reloads, as the prototype draws it (HintsMock): a small
// bar bottom left – "Shell reloaded", or that it failed and the old version
// stays – with "Show log" and close. It never enters the notification
// history.
Scope {
    id: notice
    property bool failed: false
    property string detail: ""
    property var output: null
    function show(error) {
        Quickshell.inhibitReloadPopup()
        if (error) console.warn("Voidline reload:", error)
        if (Shell.locked || Quickshell.env("QS_NO_RELOAD_POPUP") === "1") return
        failed = !!error
        const firstLine = String(error || "").split(/\r?\n/).find(line => line.trim().length > 0) || ""
        detail = firstLine.trim().replace(/file:\/\/[^\s]*\//g, "").slice(0, 180)
        output = Shell.here()
        timeout.restart()
    }
    // The log of this shell, in the terminal.
    function showLog() {
        const t = String(Apps.terminal || "").trim()
        if (t.length === 0) return
        Quickshell.execDetached([...Apps.cleanEnv, t, "-e", "sh", "-c", "qs -p \"$1\" log; exec sh", "sh", Quickshell.shellDir])
        timeout.stop()
    }
    Connections {
        target: Quickshell
        function onReloadCompleted() { notice.show("") }
        function onReloadFailed(errorString) { notice.show(errorString || "Reload failed") }
    }
    Timer { id: timeout; interval: notice.failed ? 9000 : 3500 }
    LazyLoader {
        active: timeout.running && !Shell.locked
        PanelWindow {
            screen: notice.output
            anchors { bottom: true; left: true }
            margins { bottom: 32 + Style.barRoom; left: 32 }
            implicitWidth: Math.min(720, bar.width)
            implicitHeight: bar.height
            exclusiveZone: Shell.coverZone
            color: "transparent"
            WlrLayershell.namespace: "voidline-reload"
            WlrLayershell.layer: WlrLayer.Overlay

            Rectangle {
                id: bar
                width: Math.min(720, col.implicitWidth + 40)
                height: col.implicitHeight + 24
                radius: 20
                color: notice.failed ? M3.Md.errorContainer : M3.Md.inverseSurface
                readonly property color ink: notice.failed ? M3.Md.errorContainerInk : M3.Md.inverseSurfaceInk
                // slides in from the left edge
                property real t: 0
                Component.onCompleted: t = 1
                Behavior on t { NumberAnimation { duration: Motion.spatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }
                transform: Translate { x: (bar.t - 1) * 60 }
                opacity: Math.min(1, bar.t * 2)

                Column {
                    id: col
                    x: 20; y: 12
                    spacing: 2
                    Row {
                        spacing: 14
                        height: 36
                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: notice.failed ? "error" : "refresh"; size: 22; color: bar.ink }
                        M3.Txt {
                            anchors.verticalCenter: parent.verticalCenter
                            role: "bodyLarge"; color: bar.ink
                            text: notice.failed ? Lang.t("Reload failed · the previous version stays") : Lang.t("Shell reloaded")
                        }
                        M3.Interactive {
                            anchors.verticalCenter: parent.verticalCenter
                            width: logTxt.implicitWidth + 24; height: 36
                            restRadius: 18; pressedRadius: 10
                            color: "transparent"
                            ink: notice.failed ? M3.Md.error : M3.Md.inversePrimary
                            onClicked: notice.showLog()
                            M3.Txt { id: logTxt; anchors.centerIn: parent; role: "labelLarge"; text: Lang.t("Show log")
                                color: notice.failed ? M3.Md.error : M3.Md.inversePrimary }
                        }
                        M3.Interactive {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36; height: 36
                            restRadius: 18; pressedRadius: 10
                            color: "transparent"; ink: bar.ink
                            Accessible.name: Lang.t("Close")
                            onClicked: timeout.stop()
                            M3.Icon { anchors.centerIn: parent; name: "close"; size: 20; color: bar.ink }
                        }
                    }
                    M3.Txt {
                        visible: notice.failed && notice.detail.length > 0
                        width: Math.min(640, implicitWidth)
                        leftPadding: 36
                        role: "bodySmall"; color: bar.ink
                        text: notice.detail
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        bottomPadding: 6
                    }
                }
            }
        }
    }
}
