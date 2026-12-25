import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Effects
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Picking part of the screen for a screenshot (Shift + Print, Super + Shift + A).
// Each screen shows its frozen picture (Capture.freezeNow), so open panels,
// menus and notifications stay in it. Hovering marks what lies under the
// pointer, with its name: a panel of the shell, the bar, a notification, a
// window; a click takes exactly that, which makes reporting a problem with
// one panel quick. Dragging takes an area, a click on nothing the screen.
// The toolbar: the whole screen, edit afterwards, details (a strip under the
// picture with what it shows, the screen, the time and Voidline's version),
// cancel. Esc cancels, Enter takes the screen, a right click cancels.
Scope {
    id: root

    // The screen the pointer is on: only there the toolbar shows.
    property string pointerOn: ""
    // Picking what to record (Capture.toggleRecording), not a screenshot:
    // the same picker, drawn in the recording colour.
    readonly property bool recording: Capture.pickingRecording
    readonly property color accent: recording ? M3.Md.error : M3.Md.primary

    Variants {
        model: Capture.shot ? Capture.shot.screens : []

        PanelWindow {
            id: win
            required property var modelData
            screen: Quickshell.screens.find(q => q.name === modelData.name) ?? null
            // The whole screen, over the bar and the frame: the frozen picture
            // must lie exactly on what it shows. (ExclusionMode.Ignore turns
            // into 0 at an interface scale below 1, and the window then sat
            // inside the bar, with the picture shrunk into it: two bars.)
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: "black"
            WlrLayershell.namespace: "voidline-screenshot"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: here ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

            readonly property bool here: (root.pointerOn || Shell.focusedOutput || Capture.shot.screens[0].name) === modelData.name
            // Units of this window per layout pixel, and picture pixels per unit.
            readonly property real k: width / Math.max(1, modelData.w)
            readonly property real px: frozen.implicitWidth / Math.max(1, width)

            // What can be picked on this screen, in this window's units.
            readonly property var regions: (Capture.shot ? Capture.shot.regions : []).map(g => {
                const x0 = Math.max(0, (g.x - modelData.x) * k), y0 = Math.max(0, (g.y - modelData.y) * k)
                const x1 = Math.min(width, (g.x + g.w - modelData.x) * k), y1 = Math.min(height, (g.y + g.h - modelData.y) * k)
                return { kind: g.kind, name: g.kind === "layer" ? Lang.t(g.name) : g.name, detail: g.detail || "", x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
            }).filter(g => g.w > 6 && g.h > 6)
            // The smallest one under the point: a menu over a panel, a panel over a window.
            function regionAt(x, y) {
                let best = null
                for (const g of regions)
                    if (x >= g.x && x < g.x + g.w && y >= g.y && y < g.y + g.h && (!best || g.w * g.h < best.w * best.h)) best = g
                return best
            }

            property var hover: null
            property bool dragging: false
            property bool moved: false
            property point from: Qt.point(0, 0)
            property point to: Qt.point(0, 0)
            readonly property var area: ({ kind: "area", name: Lang.t("Area"), detail: "",
                x: Math.min(from.x, to.x), y: Math.min(from.y, to.y), w: Math.abs(to.x - from.x), h: Math.abs(to.y - from.y) })
            readonly property var sel: dragging && moved ? area : hover
            property bool taking: false

            function pixels(r) { return Math.round(r.w * px) + " × " + Math.round(r.h * px) }
            function iconOf(kind) { return ({ panel: "dock_to_left", layer: "web_asset", window: "select_window", area: "crop", screen: "monitor" })[kind] ?? "crop" }

            // Cut the picture out (at its own pixels), with the details strip if wanted.
            function take(r) {
                if (taking || !r) return
                taking = true
                // Picking what to record: hand it over in layout pixels.
                if (root.recording) {
                    if (r.kind === "screen") Capture.recordPicked(modelData.name, null)
                    else Capture.recordPicked("", { x: modelData.x + r.x / k, y: modelData.y + r.y / k, w: r.w / k, h: r.h / k })
                    return
                }
                const sx = Math.max(0, Math.round(r.x * px)), sy = Math.max(0, Math.round(r.y * px))
                const sw = Math.max(1, Math.min(frozen.implicitWidth - sx, Math.round(r.w * px)))
                const sh = Math.max(1, Math.min(frozen.implicitHeight - sy, Math.round(r.h * px)))
                cropper.what = r.kind === "area" || r.kind === "screen" ? "" : r.name
                cropper.kind = r.kind
                cropper.size = sw + "\u202f×\u202f" + sh
                cropper.clip_ = Qt.rect(sx, sy, sw, sh)
                cropper.width = sw / px
                Qt.callLater(() => {
                    cropper.grabToImage(result => {
                        const file = Capture.shotDir + "/cut-" + Date.now() + ".png"
                        if (result.saveToFile(file)) Capture.deliver(file, cropper.what)
                        else { taking = false; Capture.cancelShot() }
                    }, Qt.size(sw, Math.round(cropper.height * px)))
                })
            }
            function takeScreen() { take({ kind: "screen", name: modelData.name, detail: "", x: 0, y: 0, w: width, h: height }) }

            // ---- what is grabbed: under the picture, out of sight ----
            Item {
                id: cropper
                z: -1
                property string what: ""
                property string kind: ""
                property string size: ""
                property rect clip_: Qt.rect(0, 0, 1, 1)
                height: part.height + (strip.visible ? strip.height : 0)
                Image {
                    id: part
                    width: cropper.width
                    height: cropper.clip_.height / win.px
                    source: frozen.source
                    sourceClipRect: cropper.clip_
                    cache: false
                    smooth: true
                }
                // Sized in picture pixels (14 px text), whatever the screen's scale.
                Rectangle {
                    id: strip
                    visible: Config.screenshotDetails
                    readonly property real u: 1 / win.px
                    y: part.height
                    width: cropper.width
                    height: stripText.implicitHeight + 20 * u
                    color: M3.Md.surfaceContainerHigh
                    M3.Txt {
                        id: stripText
                        x: 14 * strip.u; y: 10 * strip.u
                        width: parent.width - 28 * strip.u
                        role: "labelMedium"
                        font.pixelSize: 14 * strip.u
                        wrapMode: Text.Wrap
                        color: M3.Md.surfaceInk
                        text: ["Voidline " + Shell.version, cropper.what || (cropper.kind === "screen" ? Lang.t("Whole screen") : Lang.t("Area")),
                            win.modelData.name, Qt.formatDateTime(new Date(), "yyyy-MM-dd HH:mm"), cropper.size].join("  ·  ")
                    }
                }
            }

            // ---- the frozen screen and the veil around the pick ----
            Image {
                id: frozen
                anchors.fill: parent
                source: "file://" + win.modelData.file
                cache: false
                smooth: true
            }
            property real veil: 0
            NumberAnimation on veil { from: 0; to: 1; duration: Math.max(1, 220 * Motion.scale); easing.type: Easing.OutCubic }
            readonly property color scrim: M3.Md.alpha(M3.Md.scrim, 0.5 * veil)
            readonly property var cut: sel ?? { x: 0, y: 0, w: 0, h: 0 }
            Rectangle { x: 0; y: 0; width: parent.width; height: win.cut.y; color: win.scrim }
            Rectangle { x: 0; y: win.cut.y + win.cut.h; width: parent.width; height: parent.height - y; color: win.scrim }
            Rectangle { x: 0; y: win.cut.y; width: win.cut.x; height: win.cut.h; color: win.scrim }
            Rectangle { x: win.cut.x + win.cut.w; y: win.cut.y; width: parent.width - x; height: win.cut.h; color: win.scrim }

            // The pick: an outline in the accent, handles while dragging.
            Rectangle {
                visible: !!win.sel
                x: win.cut.x - 2; y: win.cut.y - 2
                width: win.cut.w + 4; height: win.cut.h + 4
                color: "transparent"
                radius: 4
                border.width: 2
                border.color: root.accent
                Behavior on x { enabled: !win.dragging; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on y { enabled: !win.dragging; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on width { enabled: !win.dragging; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Behavior on height { enabled: !win.dragging; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                Repeater {
                    model: win.dragging && win.moved ? 4 : 0
                    Rectangle {
                        required property int index
                        x: (index % 2 ? parent.width : 0) - 7
                        y: (index > 1 ? parent.height : 0) - 7
                        width: 14; height: 14; radius: 7
                        color: root.accent
                        border.width: 2
                        border.color: M3.Md.primaryInk
                    }
                }
            }

            // What it is, and its size in pixels.
            Rectangle {
                id: tag
                visible: !!win.sel && win.veil > 0.5
                readonly property real wantY: win.cut.y - height - 10
                // Above the pick, else inside its top; never under the toolbar.
                readonly property bool clearAbove: wantY >= 12 && (!bar.visible || wantY + height < bar.y - 8 || wantY > bar.y + bar.height + 8)
                x: Math.max(12, Math.min(win.width - width - 12, win.cut.x))
                y: clearAbove ? wantY : Math.min(win.height - height - 12, Math.max(win.cut.y + 10, bar.visible && bar.y < win.height / 2 ? bar.y + bar.height + 10 : 0))
                width: tagRow.implicitWidth + 28
                height: 36
                radius: 18
                color: M3.Md.surfaceContainerHigh
                border.width: 1
                border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)
                Row {
                    id: tagRow
                    anchors.centerIn: parent
                    spacing: 8
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: win.sel ? win.iconOf(win.sel.kind) : ""; size: 18; filled: true; color: root.accent }
                    M3.Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleSmall"
                        text: win.sel ? win.sel.name : ""
                    }
                    M3.Txt {
                        visible: !!win.sel && win.sel.kind === "window" && win.sel.detail !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, 320)
                        elide: Text.ElideRight
                        role: "bodyMedium"
                        color: M3.Md.surfaceVariantInk
                        text: win.sel ? win.sel.detail : ""
                    }
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: dims.implicitWidth + 14; height: 22; radius: 11
                        color: M3.Md.secondaryContainer
                        M3.Txt { id: dims; anchors.centerIn: parent; role: "labelMedium"; color: M3.Md.secondaryContainerInk; text: win.sel ? win.pixels(win.sel) : "" }
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.CrossCursor
                onEntered: root.pointerOn = win.modelData.name
                onPositionChanged: mouse => {
                    root.pointerOn = win.modelData.name
                    if (win.dragging) {
                        win.to = Qt.point(Math.max(0, Math.min(win.width, mouse.x)), Math.max(0, Math.min(win.height, mouse.y)))
                        if (Math.abs(win.to.x - win.from.x) > 5 || Math.abs(win.to.y - win.from.y) > 5) win.moved = true
                    } else {
                        win.hover = win.regionAt(mouse.x, mouse.y)
                    }
                }
                onExited: if (!win.dragging) win.hover = null
                onPressed: mouse => {
                    if (mouse.button === Qt.RightButton) { Capture.cancelShot(); return }
                    win.from = Qt.point(mouse.x, mouse.y)
                    win.to = win.from
                    win.moved = false
                    win.dragging = true
                }
                onReleased: mouse => {
                    if (mouse.button !== Qt.LeftButton || !win.dragging) return
                    win.dragging = false
                    if (win.moved && win.area.w > 4 && win.area.h > 4) win.take(win.area)
                    else if (win.hover) win.take(win.hover)
                    else win.takeScreen()
                }
            }

            // ---- the toolbar: a floating M3 toolbar ----
            // It comes first: the pointer over it picks nothing, and it moves
            // to the other edge rather than cover the pick. It keeps clear of
            // the frozen bar, so the bar can be picked too.
            Rectangle {
                id: bar
                visible: win.here && !win.dragging && !win.taking
                // Where it may sit: under the bar's picture at the top, above
                // the bottom edge (the bar's or the dock's picture there).
                readonly property real topY: (Style.barEdge === "top" ? Style.barHeight : 0) + Style.frameWidth + 20
                readonly property real lowY: win.height - height - 20 - Style.frameWidth
                    - (Style.barEdge === "bottom" ? Style.barHeight : 0) - (Style.dock ? Style.dockHeight + 6 : 0)
                function covers(y) { return !!win.sel && win.cut.y < y + height + 12 && win.cut.y + win.cut.h > y - 12
                    && win.cut.x < x + width + 12 && win.cut.x + win.cut.w > x - 12 }
                // Bottom unless the pick is there and the top is free.
                readonly property bool low: !covers(lowY) || covers(topY)
                anchors.horizontalCenter: parent.horizontalCenter
                y: (low ? lowY : topY) + (low ? 1 : -1) * 24 * (1 - win.veil)
                Behavior on y { enabled: win.veil >= 1; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                width: barRow.implicitWidth + 16
                height: 64
                radius: 32
                color: M3.Md.surfaceContainerHigh
                border.width: 1
                border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)
                opacity: win.veil
                // A shadow: it floats over a busy picture.
                layer.enabled: true
                layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Qt.rgba(0, 0, 0, 0.5); shadowBlur: 0.7; shadowVerticalOffset: 3 }
                // Takes the pointer before the picker: a click on it never
                // shoots, and what lies beneath stops being marked.
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.AllButtons
                    cursorShape: Qt.ArrowCursor
                    onEntered: { root.pointerOn = win.modelData.name; win.hover = null }
                    onWheel: wheel => wheel.accepted = true
                }
                Row {
                    id: barRow
                    anchors.centerIn: parent
                    spacing: 8
                    Item { width: 8; height: 1 }
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: root.recording ? "radio_button_checked" : "screenshot_region"; size: 22; filled: root.recording; color: root.accent }
                    M3.Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyMedium"
                        color: M3.Md.surfaceVariantInk
                        text: root.recording ? Lang.t("Record: click a screen or window, or drag an area")
                            : Lang.t("Click a panel or window, or drag an area")
                    }
                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: 1; height: 28; color: M3.Md.outlineVariant }
                    M3.Button {
                        anchors.verticalCenter: parent.verticalCenter
                        variant: root.recording ? "filled" : "tonal"
                        color: root.recording ? M3.Md.error : M3.Md.secondaryContainer
                        content: root.recording ? M3.Md.errorInk : M3.Md.secondaryContainerInk
                        icon: root.recording ? "radio_button_checked" : "fullscreen"
                        text: root.recording ? Lang.t("Record this screen") : Lang.t("Whole screen")
                        onClicked: win.takeScreen()
                    }
                    // Recording: what you hear and the microphone.
                    M3.Chip {
                        visible: root.recording
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "volume_up"
                        text: Lang.t("Sound")
                        selected: Capture.recAudio
                        onClicked: Capture.recAudio = !Capture.recAudio
                    }
                    M3.Chip {
                        visible: root.recording
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "mic"
                        text: Lang.t("Microphone")
                        selected: Capture.recMic
                        onClicked: Capture.recMic = !Capture.recMic
                    }
                    M3.Chip {
                        visible: !root.recording
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "edit"
                        text: Lang.t("Edit")
                        selected: Config.screenshotEdit
                        onClicked: Config.screenshotEdit = !Config.screenshotEdit
                    }
                    M3.Chip {
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.recording
                        icon: "info"
                        text: Lang.t("Details")
                        selected: Config.screenshotDetails
                        onClicked: Config.screenshotDetails = !Config.screenshotDetails
                    }
                    M3.IconButton {
                        anchors.verticalCenter: parent.verticalCenter
                        icon: "close"
                        tip: Lang.t("Cancel")
                        onClicked: Capture.cancelShot()
                    }
                }
            }

            Item {
                anchors.fill: parent
                focus: true
                Keys.onEscapePressed: Capture.cancelShot()
                Keys.onReturnPressed: win.takeScreen()
                Keys.onEnterPressed: win.takeScreen()
            }
        }
    }
}
