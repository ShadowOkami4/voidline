import QtQuick

// The Voidline bar as it is: one strip along the top that runs on as a thin
// frame around the screen (rounded inside), clock left, launcher and
// workspaces in the middle, tray and status right. Only the bar widgets in
// it are redesigned (BarKit). `zones` lists the parts per zone.
Item {
    id: bar
    property real h: 44
    property bool frame: true
    property real frameWidth: 8
    property var zones: ({ left: ["vclock"], center: ["launcher", "dots"], right: ["tray", "status"] })
    property string highlight: ""
    function has(k) { return ["left", "center", "right"].some(z => (zones[z] || []).includes(k)) }
    property var pal: null                       // Md.bar(...); null = neutral
    readonly property color barColor: pal ? pal.bg : Md.surfaceContainer
    // the frame: a thick rounded outline whose inner edge is the screen's
    // rounded corner; its outside is clipped away by the parent.
    // strip and frame drawn opaque, then faded together (no darker overlap)
    Item {
    anchors.fill: parent
    opacity: bar.pal ? bar.pal.a : 1
    layer.enabled: opacity < 1
    Rectangle {
        visible: bar.frame
        x: bar.frameWidth - 40; y: bar.h - 40
        width: bar.width - 2 * bar.frameWidth + 80; height: bar.height - bar.h - bar.frameWidth + 80
        radius: 40 + 24
        color: "transparent"
        border.width: 40; border.color: bar.barColor
    }
    Rectangle { width: parent.width; height: bar.h; color: bar.barColor }
    }
    Repeater {
        model: ["left", "center", "right"]
        Row {
            id: zone
            required property string modelData
            spacing: 10
            height: bar.h
            x: modelData === "left" ? 44 : modelData === "center" ? (bar.width - width) / 2 : bar.width - width - 40
            Repeater {
                model: bar.zones[zone.modelData]
                BarKit {
                    required property string modelData
                    kind: modelData; h: bar.h; pal: bar.pal
                    width: implicitWidth
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: bar.highlight === "" || bar.highlight === modelData || !bar.has(bar.highlight) ? 1 : 0.3
                    Behavior on opacity { NumberAnimation { duration: Md.medium2 } }
                }
            }
        }
    }
}
