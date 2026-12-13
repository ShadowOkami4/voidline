import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets

// Keep developer feedback out of the user's notification history.
Scope {
    id: notice
    property bool failed: false
    property var output: null
    function show(error) {
        Quickshell.inhibitReloadPopup()
        if (error) console.warn("Voidline reload:", error)
        if (Shell.locked || Quickshell.env("QS_NO_RELOAD_POPUP") === "1") return
        failed = !!error
        output = Shell.here()
        timeout.restart()
    }
    Connections {
        target: Quickshell
        function onReloadCompleted() { notice.show("") }
        function onReloadFailed(errorString) { notice.show(errorString || "Reload failed") }
    }
    Timer { id: timeout; interval: notice.failed ? 5500 : 1900 }
    LazyLoader {
        active: timeout.running && !Shell.locked
        PanelWindow {
            screen: notice.output
            anchors { top: true; right: true }
            margins { top: 64; right: 24 }
            implicitWidth: row.implicitWidth + 36
            implicitHeight: 68
            exclusiveZone: Shell.coverZone
            mask: Region {}
            color: "transparent"
            WlrLayershell.namespace: "voidline-reload"
            WlrLayershell.layer: WlrLayer.Overlay
            Rectangle {
                anchors.fill: parent
                radius: Theme.cornerXL
                color: Theme.surfaceContainerHigh
                border.color: Theme.outlineVariant
                RowLayout {
                    id: row
                    anchors.centerIn: parent
                    spacing: 12
                    Blob {
                        size: 40
                        lobes: notice.failed ? 4 : 8
                        fill: notice.failed ? Theme.alpha(Theme.error, 0.16) : Theme.primaryContainer
                        MIcon {
                            anchors.centerIn: parent
                            icon: notice.failed ? "error" : "check"
                            size: 22
                            color: notice.failed ? Theme.error : Theme.inkOnPrimaryContainer
                        }
                    }
                    ColumnLayout {
                        spacing: 1
                        Label {
                            text: notice.failed ? Lang.t("Voidline reload failed") : Lang.t("Voidline reloaded")
                            font.weight: Font.Bold
                        }
                        Label {
                            visible: notice.failed
                            text: Lang.t("Previous version kept. Check the log.")
                            color: Theme.inkMuted
                            font.pixelSize: Theme.textLabel
                        }
                    }
                }
            }
        }
    }
}
