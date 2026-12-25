import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// On-screen indicator, as the prototype draws it (HintsMock): one pill at the
// bottom in the middle. A level for volume and brightness (a shape with the
// symbol, what and on which device, a thick track, the number); a short pill
// for the microphone, caps lock and num lock, in the error colours when the
// microphone goes off. It appears whenever one of
// them changes, whoever changed it (keyboard keys, another app, the shell).
Scope {
    id: root

    // "volume" | "brightness" | "screen" (a monitor on a cable) | "mic" | "caps" | "num"
    property string kind: "volume"
    property bool showing: false
    property bool armed: false      // ignore the values settling at startup
    property var where: null

    function flash(what) {
        if (!armed || Shell.locked) return
        if ((what === "volume" || what === "brightness" || what === "screen") && Shell.panel === "quick") return
        kind = what
        // On the screen you are working on.
        if (!showing) where = Shell.here()
        showing = true
        hide.restart()
    }

    Timer { interval: 2500; running: true; onTriggered: root.armed = true }
    Timer { id: hide; interval: 1600; onTriggered: { root.showing = false; linger.restart() } }
    // Keeps the window alive while it fades out.
    Timer { id: linger; interval: 400 }

    Connections {
        target: Audio
        function onVolumeChanged() { root.flash("volume") }
        function onMutedChanged() { root.flash("volume") }
        function onMicMutedChanged() { root.flash("mic") }
    }
    Connections {
        target: Brightness
        function onCurrentChanged() { root.flash("brightness") }
        function onExternalStepped() { root.flash("screen") }
    }
    Connections {
        target: LockKeys
        function onCapsChanged() { root.flash("caps") }
        function onNumChanged() { root.flash("num") }
    }

    readonly property bool isLevel: kind === "volume" || kind === "brightness" || kind === "screen"
    readonly property real level: kind === "volume" ? (Audio.muted ? 0 : Audio.volume)
        : kind === "screen" ? Brightness.levelOf(Brightness.stepped) : Brightness.value
    // For the on/off kinds.
    readonly property bool on: kind === "mic" ? !Audio.micMuted : (kind === "caps" ? LockKeys.caps : LockKeys.num)
    readonly property string icon: kind === "volume" ? Audio.icon
        : kind === "brightness" ? "brightness_medium"
        : kind === "screen" ? "desktop_windows"
        : kind === "mic" ? (on ? "mic" : "mic_off")
        : kind === "caps" ? "keyboard_capslock" : "pin"
    // What the level is of: "Volume · Headset", "Brightness · PD156".
    readonly property string caption: {
        if (kind === "volume") {
            const d = Audio.sink ? (Audio.sink.description || Audio.sink.nickname || "") : ""
            return Audio.muted ? Lang.t("Muted") : d ? Lang.t("Volume") + " · " + d : Lang.t("Volume")
        }
        if (kind === "screen") {
            const e = Brightness.externals.find(x => x.bus === Brightness.stepped)
            return e ? Lang.t("Brightness") + " · " + e.name : Lang.t("Brightness")
        }
        return Lang.t("Brightness")
    }
    // The microphone going off is a warning.
    readonly property bool warn: kind === "mic" && !on
    readonly property string words: kind === "mic" ? (on ? Lang.t("Microphone on") : Lang.t("Microphone muted"))
        : kind === "caps" ? (on ? Lang.t("Caps lock on") : Lang.t("Caps lock off"))
        : (on ? Lang.t("Num lock on") : Lang.t("Num lock off"))

    LazyLoader {
        active: root.showing || linger.running

        PanelWindow {
            screen: root.where
            anchors { bottom: true }
            margins { bottom: 52 }
            implicitWidth: 560
            implicitHeight: 104
            exclusiveZone: Shell.coverZone
            color: "transparent"
            mask: Region {}
            WlrLayershell.namespace: "voidline-osd"
            WlrLayershell.layer: WlrLayer.Overlay

            Rectangle {
                id: pill
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                height: root.isLevel ? 84 : 64
                width: root.isLevel ? 520 : Math.min(parent.width, stateRow.implicitWidth + 30)
                radius: height / 2
                color: root.warn ? M3.Md.errorContainer : M3.Md.surfaceContainerHigh
                border.width: 1
                border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)
                // rises a little and settles, like the shell's panels
                opacity: root.showing ? 1 : 0
                transform: Translate { y: root.showing ? 0 : 24 }
                Behavior on opacity { NumberAnimation { duration: Motion.effects } }
                Behavior on width { NumberAnimation { duration: Motion.spatialFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }
                Behavior on height { NumberAnimation { duration: Motion.spatialFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }
                Behavior on color { ColorAnimation { duration: Motion.effects } }

                // ---- a level: symbol, what, track, number ----
                Item {
                    anchors.fill: parent
                    visible: root.isLevel
                    Blob {
                        id: shape
                        x: 14; anchors.verticalCenter: parent.verticalCenter
                        size: 56; lobes: 9
                        fill: root.kind === "volume" ? M3.Md.primaryContainer : M3.Md.tertiaryContainer
                        scale: root.showing ? 1 : 0.6
                        Behavior on scale { NumberAnimation { duration: Motion.spatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }
                        M3.Icon { anchors.centerIn: parent; name: root.icon; filled: true; size: 28
                            color: root.kind === "volume" ? M3.Md.primaryContainerInk : M3.Md.tertiaryContainerInk }
                    }
                    Column {
                        x: 86; anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 86 - 84
                        spacing: 8
                        M3.Txt { width: parent.width; elide: Text.ElideRight; role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: root.caption }
                        Item {
                            id: track
                            width: parent.width; height: 28
                            readonly property real v: Math.max(0, Math.min(1, root.level))
                            readonly property color tone: root.kind === "volume" ? M3.Md.primary : M3.Md.tertiary
                            // active part, a gap, the stop, the rest
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(8, (parent.width - 10) * track.v); height: 16; radius: 8
                                color: track.tone
                                Behavior on width { NumberAnimation { duration: Motion.effects } }
                            }
                            Rectangle {
                                id: handle
                                x: Math.max(8, (parent.width - 10) * track.v) + 3
                                anchors.verticalCenter: parent.verticalCenter
                                width: 4; height: 28; radius: 2
                                color: track.tone
                                Behavior on x { NumberAnimation { duration: Motion.effects } }
                            }
                            Rectangle {
                                x: handle.x + 7
                                anchors.verticalCenter: parent.verticalCenter
                                width: Math.max(0, parent.width - x); height: 16; radius: 8
                                color: root.kind === "volume" ? M3.Md.secondaryContainer : M3.Md.tertiaryContainer
                            }
                        }
                    }
                    M3.Txt {
                        anchors.right: parent.right; anchors.rightMargin: 26
                        anchors.verticalCenter: parent.verticalCenter
                        role: "headlineSmall"
                        text: Math.round(root.level * 100)
                    }
                }

                // ---- on / off ----
                Row {
                    id: stateRow
                    visible: !root.isLevel
                    x: 8; anchors.verticalCenter: parent.verticalCenter
                    spacing: 12
                    rightPadding: 10
                    Blob {
                        size: 48; lobes: root.warn ? 4 : 7
                        fill: root.warn ? M3.Md.error : root.on ? M3.Md.primary : M3.Md.secondaryContainer
                        scale: root.showing ? 1 : 0.6
                        Behavior on scale { NumberAnimation { duration: Motion.spatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }
                        M3.Icon { anchors.centerIn: parent; name: root.icon; filled: true; size: 24
                            color: root.warn ? M3.Md.errorInk : root.on ? M3.Md.primaryInk : M3.Md.secondaryContainerInk }
                    }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: root.words
                        color: root.warn ? M3.Md.errorContainerInk : M3.Md.surfaceInk }
                }
            }
        }
    }
}
