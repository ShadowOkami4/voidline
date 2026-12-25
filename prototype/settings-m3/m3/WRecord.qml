import QtQuick
import qs.widgets

// Recording: screen recording (wf-recorder, the shell's Capture service) or
// OBS (through obs-websocket: start/stop, scene, recording time). Red only
// while a recording runs. Three variants:
//  pill  – idle: a record button and the source; running: red, time, stop.
//  panel – source (screen, area, window, OBS), sound, where it is saved.
//  tile  – one big button with the time around it.
// Prototype: nothing is recorded; `demo` shows the running state.
WSurface {
    id: w
    property string variant: "pill"
    property var opts: ({})
    function on(k, d) { return opts[k] !== undefined ? opts[k] : (d === undefined ? true : d) }
    property bool demo: false
    readonly property bool rec: demo || Proto.recording
    readonly property string source: Proto.recSource
    property var now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: w.now = new Date() }
    readonly property int secs: demo ? 767 + now.getSeconds() % 60 : Proto.recording ? Math.floor((now - Proto.recSince) / 1000) : 0
    readonly property string time: Math.floor(secs / 60).toString().padStart(2, "0") + ":" + (secs % 60).toString().padStart(2, "0")
    readonly property var sources: [{ id: "screen", i: "desktop_windows", l: "Bildschirm" }, { id: "area", i: "screenshot_region", l: "Bereich" },
                                    { id: "window", i: "web_asset", l: "Fenster" }, { id: "obs", i: "videocam", l: "OBS" }]
    readonly property var src: sources.find(s => s.id === source) || sources[0]
    function toggle() {
        if (demo) return
        Proto.recording = !Proto.recording
        if (Proto.recording) Proto.recSince = Date.now()
    }
    implicitWidth: ({ pill: 380, panel: 400, tile: 220 })[variant] || 380
    implicitHeight: ({ pill: 100, panel: 330, tile: 220 })[variant] || 100
    radius: variant === "pill" ? height / 2 : Md.cornerXXL
    tone: rec && variant === "pill" ? Md.errorContainer : Md.surfaceContainer

    component Dot: Rectangle {
        width: 12; height: 12; radius: 6; color: Md.error
        SequentialAnimation on opacity { running: w.rec; loops: Animation.Infinite
            NumberAnimation { to: 0.25; duration: 650 } NumberAnimation { to: 1; duration: 650 } }
    }
    // The record button: a red cookie that turns into a rounded stop square.
    component RecButton: Item {
        id: rb
        property real size: 72
        width: size; height: size
        Blob { anchors.centerIn: parent; size: rb.size; lobes: w.rec ? 0 : 9; depth: 0.06; fill: w.rec ? Md.error : Md.errorContainer
            Behavior on fill { ColorAnimation { duration: Md.medium2 } } }
        Rectangle { anchors.centerIn: parent; width: rb.size * (w.rec ? 0.32 : 0.36); height: width; radius: w.rec ? rb.size * 0.07 : width / 2
            color: w.rec ? Md.errorInk : Md.error
            Behavior on radius { NumberAnimation { duration: Md.medium2; easing.type: Easing.OutBack } } }
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: w.toggle() }
    }

    // ---- pill ----
    Item {
        visible: w.variant === "pill"
        anchors.fill: parent
        RecButton { x: 14; anchors.verticalCenter: parent.verticalCenter }
        Column {
            x: 102; anchors.verticalCenter: parent.verticalCenter
            spacing: 2
            Row { spacing: 10
                Dot { visible: w.rec; anchors.verticalCenter: parent.verticalCenter }
                Num { px: w.rec ? 44 : 26; text: w.rec ? w.time : "Aufnehmen"; color: w.rec ? Md.errorContainerInk : Md.surfaceInk } }
            Row { spacing: 6
                Icon { name: w.src.i; size: 16; color: w.rec ? Md.errorContainerInk : Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                Txt { role: "labelMedium"; color: w.rec ? Md.errorContainerInk : Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter
                    text: w.source === "obs" ? (w.rec ? "OBS · Szene Spiel" : "OBS · über obs-websocket") : (w.rec ? w.src.l + (w.on("mic") || w.on("audio") ? " · mit Ton" : " · ohne Ton") : w.src.l + " · wf-recorder") } }
        }
    }
    // ---- panel ----
    Column {
        visible: w.variant === "panel"
        x: 20; y: 18; width: parent.width - 40
        spacing: 14
        Row { spacing: 10
            Icon { name: "radio_button_checked"; filled: true; color: Md.error; anchors.verticalCenter: parent.verticalCenter }
            Txt { role: "titleMedium"; text: "Aufnahme"; anchors.verticalCenter: parent.verticalCenter } }
        Grid {
            columns: 4; spacing: 6; width: parent.width
            Repeater {
                model: w.sources
                Rectangle {
                    required property var modelData
                    readonly property bool on: w.source === modelData.id
                    width: (parent.width - 18) / 4; height: 64; radius: on ? Md.cornerL : height / 2
                    color: on ? Md.primary : Md.surfaceContainerHighest
                    Behavior on radius { NumberAnimation { duration: Md.medium2 } }
                    Column { anchors.centerIn: parent; spacing: 2
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: parent.parent.modelData.i; size: 20; filled: parent.parent.on; color: parent.parent.on ? Md.primaryInk : Md.surfaceVariantInk }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelSmall"; text: parent.parent.modelData.l; color: parent.parent.on ? Md.primaryInk : Md.surfaceVariantInk } }
                    MouseArea { anchors.fill: parent; onClicked: if (!w.demo) Proto.recSource = parent.modelData.id }
                }
            }
        }
        Row {
            spacing: 6
            Repeater {
                model: w.source === "obs" ? [{ t: "Szene: Spiel", on: true }, { t: "Szene: Desktop", on: false }] : [{ t: "Mikrofon", on: w.on("mic") }, { t: "Systemton", on: w.on("audio") }, { t: "Mauszeiger", on: w.on("cursor", false) }]
                Rectangle { required property var modelData
                    width: ct.implicitWidth + 24; height: 32; radius: Md.cornerS
                    color: modelData.on ? Md.secondaryContainer : "transparent"; border.width: modelData.on ? 0 : 1; border.color: Md.outlineVariant
                    Txt { id: ct; anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData.t; color: parent.modelData.on ? Md.secondaryContainerInk : Md.surfaceVariantInk } }
            }
        }
        Item {
            width: parent.width; height: 80
            RecButton { anchors.verticalCenter: parent.verticalCenter; size: 76 }
            Column { x: 94; anchors.verticalCenter: parent.verticalCenter
                Row { spacing: 8
                    Dot { visible: w.rec; anchors.verticalCenter: parent.verticalCenter }
                    Num { px: 40; text: w.rec ? w.time : "00:00"; color: w.rec ? Md.error : Md.surfaceInk } }
                Txt { role: "bodySmall"; color: Md.surfaceVariantInk
                    text: w.source === "obs" ? "Speichert OBS selbst" : "In Videos/Aufnahmen" } }
        }
    }
    // ---- tile ----
    Item {
        visible: w.variant === "tile"
        anchors.fill: parent
        Arc { anchors.centerIn: parent; anchors.verticalCenterOffset: -10; width: 150; height: 150; thickness: 12
            value: w.rec ? (w.secs % 60) / 60 : 0; ink: Md.error }
        RecButton { anchors.centerIn: parent; anchors.verticalCenterOffset: -10; size: 96 }
        Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 } role: "titleMedium"; emphasized: true
            color: w.rec ? Md.error : Md.surfaceInk; text: w.rec ? w.time : w.src.l }
    }
}
