import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Recording: the screen (record.py: gpu-screen-recorder or wf-recorder) or
// OBS (through its WebSocket server: start/stop, scene, recording time).
// Red only while a recording runs. Three variants:
//  pill  – idle: a record button and the source; running: red, time, stop.
//  panel – source (screen, area, window, OBS), sound, where it is saved.
//  tile  – one big button with the time around it.
Item {
    id: w
    property var options: ({})
    property bool live: true
    // The widget's id, so the panel's chips can keep what you pick.
    property string widgetId: ""
    readonly property string variant: ["pill", "panel", "tile"].includes(options.style) ? options.style : "pill"
    function on(k, d) { return options[k] !== undefined ? options[k] !== false : d !== false }
    readonly property bool rec: Capture.recording
    readonly property string source: Capture.recSource
    property var now: new Date()
    Timer { interval: 1000; running: w.rec && w.live; repeat: true; triggeredOnStart: true; onTriggered: w.now = new Date() }
    readonly property int secs: rec ? Math.max(0, Math.floor((now - Capture.since) / 1000)) : 0
    readonly property string time: Math.floor(secs / 60).toString().padStart(2, "0") + ":" + (secs % 60).toString().padStart(2, "0")
    readonly property var sources: [{ id: "screen", i: "desktop_windows", l: Lang.t("Screen") }, { id: "area", i: "screenshot_region", l: Lang.t("Area") },
                                    { id: "window", i: "web_asset", l: Lang.t("Window") }, { id: "obs", i: "videocam", l: "OBS" }]
    readonly property var src: sources.find(s => s.id === source) || sources[0]
    // OBS is read while this shows it.
    readonly property bool watchesObs: live && source === "obs"
    property bool counted: false
    onWatchesObsChanged: count()
    Component.onCompleted: count()
    Component.onDestruction: if (counted) Capture.obsUsers -= 1
    function count() { if (watchesObs !== counted) { Capture.obsUsers += watchesObs ? 1 : -1; counted = watchesObs } }
    readonly property string obsLine: !Capture.obsInstalled ? Lang.t("OBS · not installed")
        : !Capture.obsReady ? Lang.t("OBS · turn on its WebSocket server")
        : rec ? Lang.t("OBS · scene %1").arg(Capture.obsScene) : Lang.t("OBS · through obs-websocket")
    function toggle() { Capture.toggleRecording(source, on("mic"), on("audio"), on("cursor", false)) }
    function pick(key, value) { if (widgetId) Widgets.setOption(widgetId, key, value) }
    implicitWidth: ({ pill: 380, panel: 400, tile: 220 })[variant] || 380
    // The panel as tall as its rows (a fixed 330 left an empty band under the button).
    implicitHeight: variant === "panel" ? panelCol.implicitHeight + 36 : ({ pill: 100, tile: 220 })[variant] || 100
    readonly property real cardRadius: variant === "pill" ? height / 2 : M3.Md.cornerXXL

    // Red under the pill while it records.
    Rectangle {
        visible: w.rec && w.variant === "pill"
        anchors.fill: parent; radius: w.cardRadius
        color: M3.Md.errorContainer
    }

    // ---- pill ----
    Item {
        visible: w.variant === "pill"
        anchors.fill: parent
        WRecButton { rec: w.rec; onClicked: w.toggle(); x: 14; anchors.verticalCenter: parent.verticalCenter }
        Column {
            x: 102; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 120
            spacing: 2
            Row { spacing: 10
                WRecDot { running: w.rec && w.live; visible: w.rec; anchors.verticalCenter: parent.verticalCenter }
                WNum { px: w.rec ? 44 : 26; text: w.rec ? w.time : Lang.t("Record"); color: w.rec ? M3.Md.errorContainerInk : M3.Md.surfaceInk } }
            Row { spacing: 6
                M3.Icon { name: w.src.i; size: 16; color: w.rec ? M3.Md.errorContainerInk : M3.Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                M3.Txt { role: "labelMedium"; color: w.rec ? M3.Md.errorContainerInk : M3.Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter
                    text: w.source === "obs" ? w.obsLine
                        : !Capture.canRecord ? Lang.t("Needs wf-recorder")
                        : w.rec ? w.src.l + (w.on("mic") || w.on("audio") ? Lang.t(" · with sound") : Lang.t(" · no sound"))
                        : w.src.l + (Capture.canHidePointer ? " · gpu-screen-recorder" : " · wf-recorder") } }
        }
    }
    // ---- panel ----
    Column {
        id: panelCol
        visible: w.variant === "panel"
        x: 20; y: 18; width: parent.width - 40
        spacing: 14
        Row { spacing: 10
            M3.Icon { name: "radio_button_checked"; filled: true; color: M3.Md.error; anchors.verticalCenter: parent.verticalCenter }
            M3.Txt { role: "titleMedium"; text: Lang.t("Screen recording"); anchors.verticalCenter: parent.verticalCenter } }
        Grid {
            columns: 4; spacing: 6; width: parent.width
            Repeater {
                model: w.sources
                M3.Interactive {
                    id: sb
                    required property var modelData
                    readonly property bool on: w.source === modelData.id
                    width: (parent.width - 18) / 4; height: 64
                    restRadius: on ? M3.Md.cornerL : height / 2
                    color: on ? M3.Md.primary : M3.Md.surfaceContainerHighest
                    ink: on ? M3.Md.primaryInk : M3.Md.surfaceInk
                    interactive: !w.rec
                    tip: modelData.l
                    onClicked: Capture.recSource = modelData.id
                    Behavior on restRadius { NumberAnimation { duration: M3.Md.medium2 } }
                    Column { anchors.centerIn: parent; spacing: 2
                        M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: sb.modelData.i; size: 20; filled: sb.on; color: sb.on ? M3.Md.primaryInk : M3.Md.surfaceVariantInk }
                        M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelSmall"; text: sb.modelData.l; color: sb.on ? M3.Md.primaryInk : M3.Md.surfaceVariantInk } }
                }
            }
        }
        Row {
            spacing: 6
            Repeater {
                model: w.source === "obs"
                    ? (Capture.obsReady ? Capture.obsScenes.slice(0, 3).map(n => ({ t: Lang.t("Scene: %1").arg(n), on: n === Capture.obsScene, scene: n }))
                        : [{ t: Capture.obsInstalled ? Lang.t("WebSocket server off") : Lang.t("OBS not installed"), on: false }])
                    : [{ t: Lang.t("Microphone"), on: w.on("mic"), key: "mic" }, { t: Lang.t("System sound"), on: w.on("audio"), key: "audio" },
                       { t: Lang.t("Mouse pointer"), on: w.on("cursor", false), key: "cursor" }]
                M3.Interactive {
                    id: ch
                    required property var modelData
                    width: ct.implicitWidth + 24; height: 32; restRadius: M3.Md.cornerS
                    color: modelData.on ? M3.Md.secondaryContainer : "transparent"
                    border.width: modelData.on ? 0 : 1; border.color: M3.Md.outlineVariant
                    interactive: !w.rec && (!!modelData.key || !!modelData.scene)
                    tip: modelData.key === "cursor" && !Capture.canHidePointer ? Lang.t("Leaving the pointer out needs gpu-screen-recorder") : ""
                    onClicked: modelData.scene ? Capture.setObsScene(modelData.scene) : w.pick(modelData.key, !modelData.on)
                    M3.Txt { id: ct; anchors.centerIn: parent; role: "labelLarge"; text: ch.modelData.t; color: ch.modelData.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk } }
            }
        }
        Item {
            width: parent.width; height: 80
            WRecButton { rec: w.rec; onClicked: w.toggle(); anchors.verticalCenter: parent.verticalCenter; size: 76 }
            Column { x: 94; anchors.verticalCenter: parent.verticalCenter
                Row { spacing: 8
                    WRecDot { running: w.rec && w.live; visible: w.rec; anchors.verticalCenter: parent.verticalCenter }
                    WNum { px: 40; text: w.rec ? w.time : "00:00"; color: w.rec ? M3.Md.error : M3.Md.surfaceInk } }
                M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk
                    text: w.source === "obs" ? Lang.t("OBS saves it itself") : Capture.canRecord ? Lang.t("In Videos/Recordings") : Lang.t("Needs wf-recorder") } }
        }
    }
    // ---- tile ----
    Item {
        visible: w.variant === "tile"
        anchors.fill: parent
        WArc { anchors.centerIn: parent; anchors.verticalCenterOffset: -10; width: 150; height: 150; thickness: 12
            value: w.rec ? (w.secs % 60) / 60 : 0; ink: M3.Md.error }
        WRecButton { rec: w.rec; onClicked: w.toggle(); anchors.centerIn: parent; anchors.verticalCenterOffset: -10; size: 96 }
        M3.Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 12 } role: "titleMedium"; emphasized: true
            color: w.rec ? M3.Md.error : M3.Md.surfaceInk; text: w.rec ? w.time : w.src.l }
    }
}
