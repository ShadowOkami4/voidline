import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import QtQuick
import qs.core
import qs.bar
import qs.compositor
import qs.widgets
import qs.applets

ShellRoot {
    Bar {
        id: bar
    }
    Frame {
        screen: bar.screen
    }
    PanelWindow {
        anchors {
            left: true
            top: true
            right: true
            bottom: true
        }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "voidline-test"
        color: "#171421"
        Item {
            id: paper
            anchors.fill: parent
            Repeater {
                model: 600
                Rectangle {
                    x: index * 4
                    width: 2
                    height: parent.height
                    color: "#787878"
                }
            }
        }
        Column {
            x: 12
            y: 108
            spacing: 16
            Repeater {
                model: [0, 0.12, 0.18, 0.5, 1]
                ExpSlider {
                    required property real modelData
                    value: modelData
                    icon: value === 0 ? "volume_off" : "brightness_medium"
                    accent: Theme.tertiary
                }
            }
        }
        Item {
            id: host
            x: 270
            y: 102
            width: clock.implicitWidth + 36
            height: clock.implicitHeight + 32
            property int step: 0
            property var opts: ({
                    style: ["classic", "analog", "stacked", "split"][step % 4],
                    look: ["glass", "liquid", "solid", "bare"][Math.floor(step / 4) % 4],
                    liquidGlass: step % 3 !== 0,
                    seconds: step % 2 === 0
                })
            WidgetCard {
                anchors.fill: parent
                opts: host.opts
                kind: "clock"
                backdrop: paper
                area: Qt.rect(host.x, host.y, width, height)
            }
            ClockWidget {
                id: clock
                x: 18
                y: 16
                options: host.opts
                backdrop: paper
                sampleArea: Qt.rect(host.x + x, host.y + y, width, height)
            }
            Timer {
                id: cycle
                interval: 22
                repeat: true
                onTriggered: {
                    host.step++;
                    if (host.step === 63)
                        stop();
                }
            }
        }
    }
    IpcHandler {
        target: "test"
        function controls(): string {
            function find(item) {
                if (!item.visible) return null
                if (item instanceof WindowButtons) return item
                for (const child of item.children) {
                    const row = find(child)
                    if (row) return row
                }
                return null
            }
            const row = find(bar.contentItem)
            if (!row) return "[]"
            return JSON.stringify(row.children.map(dot => {
                const r = dot.mapToItem(bar.contentItem, 0, 0, dot.width, dot.height)
                return [r.x, r.y, r.width, r.height]
            }))
        }
        function info(): string {
            return JSON.stringify([bar.height, bar.exclusiveZone, Style.barHeight, Theme.iconFont, host.step, !!Compositor.focusedWindow]);
        }
        function change(size: string): void {
            Config.voidSize = size;
            host.step = 0;
            cycle.start();
        }
    }
}
