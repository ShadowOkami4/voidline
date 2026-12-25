import QtQuick
import qs.services
import qs.widgets

// The small pill widgets: network, phone, power mode, sound, timer. One
// file, `kind` picks. Each: a pill, a shaped icon at the start, a big value.
WSurface {
    id: w
    property string kind: "network"
    property string variant: ""
    property var opts: ({})
    property string mode: "balanced"
    property int timer: 0
    readonly property bool tile: variant === "tile"
    implicitWidth: tile ? 200 : (kind === "power" ? 360 : 340)
    implicitHeight: tile ? 200 : 100
    radius: tile ? Md.cornerXXL : height / 2
    readonly property real vol: Audio.available ? Audio.volume : 0.6
    readonly property var modes: [{ id: "saver", i: "eco", l: "Sparen" }, { id: "balanced", i: "balance", l: "Ausgewogen" }, { id: "performance", i: "speed", l: "Leistung" }]
    // ---- tile: one square, a big shape, the value, the label ----
    Item {
        visible: w.tile
        anchors.fill: parent
        Arc { visible: w.kind === "sound" || w.kind === "timer"; anchors.centerIn: parent; anchors.verticalCenterOffset: -12; width: 136; height: 136; thickness: 14
            value: w.kind === "sound" ? w.vol : 0.62; ink: w.kind === "timer" ? Md.secondary : Md.primary }
        Blob {
            visible: w.kind !== "sound" && w.kind !== "timer"
            anchors.horizontalCenter: parent.horizontalCenter; y: 22
            size: 104; lobes: ({ network: 9, phone: 5, power: 12 })[w.kind] || 0
            fill: w.kind === "phone" ? Md.tertiaryContainer : Md.primaryContainer
            Icon { anchors.centerIn: parent; size: 44; filled: true; color: w.kind === "phone" ? Md.tertiaryContainerInk : Md.primaryContainerInk
                name: ({ network: Network.type === "wifi" ? "wifi" : "lan", phone: "smartphone", power: (w.modes.find(m => m.id === w.mode) || w.modes[1]).i })[w.kind] || "circle" }
        }
        Num { visible: w.kind === "sound" || w.kind === "timer"; anchors.centerIn: parent; anchors.verticalCenterOffset: -12; px: w.kind === "timer" ? 34 : 40
            text: w.kind === "timer" ? "25:00" : Math.round(w.vol * 100) }
        Column {
            anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 16 }
            Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleMedium"; emphasized: true
                text: ({ network: Network.type === "ethernet" ? "Kabel" : (Network.name || "Netz"), phone: "Handy", sound: "Lautstärke", power: (w.modes.find(m => m.id === w.mode) || w.modes[1]).l, timer: "Timer" })[w.kind] || "" }
            Txt { visible: w.kind === "network" || w.kind === "phone"; anchors.horizontalCenter: parent.horizontalCenter; role: "labelSmall"; color: Md.surfaceVariantInk
                text: w.kind === "network" ? "1 Gbit/s" : "nicht gekoppelt" }
        }
    }
    // network / phone / sound: icon cookie + value + label
    Row {
        visible: !w.tile && w.kind !== "power" && w.kind !== "timer"
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 16
        Blob {
            size: 80; lobes: ({ network: 9, phone: 5, sound: 4 })[w.kind] || 0
            fill: w.kind === "phone" ? Md.tertiaryContainer : Md.primaryContainer
            anchors.verticalCenter: parent.verticalCenter
            Icon { anchors.centerIn: parent; size: 30; filled: true; color: w.kind === "phone" ? Md.tertiaryContainerInk : Md.primaryContainerInk
                name: ({ network: Network.type === "wifi" ? "wifi" : "lan", phone: "smartphone", sound: Audio.muted ? "volume_off" : "volume_up" })[w.kind] || "circle" }
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            visible: w.kind !== "sound"
            Txt { role: "titleLarge"; text: ({ network: Network.connected ? (Network.type === "ethernet" ? "Kabel" : Network.name) : "Offline", phone: "Handy" })[w.kind] || "" }
            Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: ({ network: Network.connected ? "Verbunden · 1 Gbit/s" : "Nicht verbunden", phone: "Nicht gekoppelt · tippen zum Koppeln" })[w.kind] || "" }
        }
        // sound: an expressive slider pill with the value inside
        Rectangle {
            visible: w.kind === "sound"
            anchors.verticalCenter: parent.verticalCenter
            width: w.width - 120; height: 52; radius: 26
            color: Md.surfaceContainerHighest
            Rectangle { width: Math.max(52, parent.width * w.vol); height: 52; radius: 26; color: Md.primary
                Num { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } px: 24; text: Math.round(w.vol * 100); color: Md.primaryInk } }
        }
    }
    // power: connected button group, the chosen one grows
    Row {
        visible: !w.tile && w.kind === "power"
        anchors.fill: parent; anchors.margins: 10
        spacing: 4
        Repeater {
            model: w.modes
            Interactive {
                id: pm
                required property var modelData
                required property int index
                readonly property bool on: w.mode === modelData.id
                width: on ? (parent.width - 8) * 0.5 : (parent.width - 8) * 0.25
                height: parent.height
                restRadius: on ? height / 2 : Md.cornerM
                topLeftRadius: index === 0 || on ? height / 2 : Md.cornerS
                bottomLeftRadius: topLeftRadius
                topRightRadius: index === 2 || on ? height / 2 : Md.cornerS
                bottomRightRadius: topRightRadius
                color: on ? Md.primary : Md.surfaceContainerHighest
                ink: on ? Md.primaryInk : Md.surfaceInk
                onClicked: w.mode = modelData.id
                Behavior on width { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                Row { anchors.centerIn: parent; spacing: 8
                    Icon { name: pm.modelData.i; filled: pm.on; color: pm.on ? Md.primaryInk : Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                    Txt { visible: pm.on; role: "titleMedium"; emphasized: true; text: pm.modelData.l; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter } }
            }
        }
    }
    // timer: big remaining time and preset chips
    Row {
        visible: !w.tile && w.kind === "timer"
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 14
        Blob { size: 80; lobes: 4; fill: Md.secondaryContainer; anchors.verticalCenter: parent.verticalCenter
            Icon { anchors.centerIn: parent; size: 30; name: "timer"; filled: true; color: Md.secondaryContainerInk } }
        Num { px: 44; text: "25:00"; anchors.verticalCenter: parent.verticalCenter }
        Column { anchors.verticalCenter: parent.verticalCenter; spacing: 4
            Repeater { model: ["5", "10"]
                Rectangle { required property string modelData; width: 52; height: 28; radius: 14; color: Md.surfaceContainerHighest
                    Txt { anchors.centerIn: parent; role: "labelMedium"; text: parent.modelData + " Min" } } } }
    }
}
