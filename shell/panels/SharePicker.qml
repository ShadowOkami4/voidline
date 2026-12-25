import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import Quickshell.Hyprland
import Quickshell.Widgets
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// "What do you want to share?", as the prototype draws it (ShareMock). Shown
// when an app asks for the screen (a call, a recorder). The screens are
// drawn as they are arranged, each with its picture, so "which one is the
// left one?" never comes up; windows and a part of the screen are the other
// two tabs. share-picker.sh passes the choice on to the portal. Whether
// sound and the pointer go along is the asking app's choice, not the
// portal's; notifications can be kept out of every share here.
Scope {
    id: root

    readonly property var request: Shell.shareRequest
    property bool again: false
    // Hidden while a part of the screen is being drawn.
    property bool drawing: false
    onRequestChanged: { again = false; drawing = false }

    // The script waiting for the answer is gone (the portal restarted, the
    // app gave up): close the dialog instead of leaving it on screen.
    readonly property string waiter: request ? (String(request.answer).match(/-(\d+)$/) || ["", ""])[1] : ""
    Timer {
        interval: 1000
        running: root.waiter.length > 0 && !alive.running
        repeat: true
        onTriggered: alive.running = true
    }
    Process {
        id: alive
        command: ["test", "-d", "/proc/" + root.waiter]
        onExited: code => {
            if (code === 0 || !root.request) return
            if (area.running) area.signal(15)
            root.drawing = false
            Shell.shareRequest = null
        }
    }

    function choose(what) { Shell.shareAnswer(what.length > 0 ? "[SELECTION]" + (again ? "r" : "") + "/" + what : "") }

    Process {
        id: area
        // slurp reads ready-made boxes from its input when that is not a
        // terminal, and would wait there for ever; give it nothing to read.
        // slurp gives desktop coordinates; the portal wants them from the
        // screen's own top-left corner, so its position is taken off.
        command: ["sh", "-c", `
r=$(slurp -f '%o %x %y %w %h' < /dev/null) || exit 1
set -- $r
at=$(hyprctl monitors | awk -v o="$1" '$1 == "Monitor" { on = ($2 == o) } on && / at -?[0-9]+x-?[0-9]+/ { sub(/.* at /, ""); print; exit }')
ox=\${at%x*}; oy=\${at#*x}
echo "$1@$(( $2 - \${ox:-0} )),$(( $3 - \${oy:-0} )),$4,$5"`]
        stdout: StdioCollector { id: drawn }
        onExited: code => {
            root.drawing = false
            const spot = drawn.text.trim()
            if (code === 0 && /^[\w.-]+@\d+,\d+,\d+,\d+$/.test(spot)) root.choose("region:" + spot)
        }
    }

    LazyLoader {
        active: !!root.request && !root.drawing

        PanelWindow {
            id: win
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: M3.Md.alpha(M3.Md.scrim, 0.55)
            WlrLayershell.namespace: "voidline-share"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property var windows: root.request ? root.request.windows : []
            property string tab: "screen"
            // "screen:DP-1" or "window:1234"
            property string picked: {
                const here = Shell.here()
                return "screen:" + (here ? here.name : (Quickshell.screens[0]?.name ?? ""))
            }
            function share() {
                if (tab === "area") { root.drawing = true; area.running = true }
                else if (picked.length > 0 && (tab === "screen") === picked.startsWith("screen:")) root.choose(picked)
            }
            // Arrives one after the other, like the panels.
            property real enter: 0
            NumberAnimation on enter { from: 0; to: 1; duration: Math.max(1, 800 * Motion.scale) }
            function at(step) {
                const t = Math.max(0, Math.min(1, (enter - step * 0.08) / 0.45))
                return 1 - Math.pow(1 - t, 3)
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: root.choose("") }

            Rectangle {
                id: dlg
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(1180, parent.width - 48)
                height: Math.min(880, parent.height - 48)
                radius: 44
                color: M3.Md.surfaceContainerHigh
                scale: 0.94 + 0.06 * win.at(0)
                opacity: win.at(0)
                focus: true
                Keys.onEscapePressed: root.choose("")
                Keys.onReturnPressed: win.share()
                Keys.onEnterPressed: win.share()
                Component.onCompleted: forceActiveFocus()
                MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

                Row {
                    x: 40; y: 40
                    spacing: 18
                    Blob { size: 64; lobes: 8; fill: M3.Md.primaryContainer
                        scale: 0.5 + 0.5 * win.at(1)
                        M3.Icon { anchors.centerIn: parent; name: "screen_share"; size: 32; filled: true; color: M3.Md.primaryContainerInk } }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { role: "headlineSmall"; text: Lang.t("What do you want to share?") }
                        M3.Txt { role: "bodyLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("An app wants to record your screen.") }
                    }
                }
                M3.Segmented {
                    x: 40; y: 136
                    width: parent.width - 80; fill: true
                    opacity: win.at(1)
                    value: win.tab
                    options: [{ id: "screen", label: Lang.t("Screen"), icon: "desktop_windows" }]
                        .concat(win.windows.length > 0 ? [{ id: "window", label: Lang.t("Window"), icon: "select_window" }] : [])
                        .concat(Capture.canShoot ? [{ id: "area", label: Lang.t("Area"), icon: "crop_free" }] : [])
                    onPicked: id => {
                        win.tab = id
                        if (id === "window" && !win.picked.startsWith("window:") && win.windows.length > 0) win.picked = "window:" + win.windows[0].id
                        if (id === "screen" && !win.picked.startsWith("screen:")) { const h = Shell.here(); win.picked = "screen:" + (h ? h.name : Quickshell.screens[0].name) }
                    }
                }

                // ---- screens, as they are arranged ----
                Rectangle {
                    id: arr
                    visible: win.tab === "screen"
                    x: 40; y: 206
                    width: parent.width - 80; height: parent.height - 206 - 200
                    radius: M3.Md.cornerXL
                    color: M3.Md.surfaceContainer
                    opacity: win.at(2)
                    readonly property var mons: Quickshell.screens
                    readonly property var bounds: {
                        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
                        for (const m of mons) { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + m.width); y1 = Math.max(y1, m.y + m.height) }
                        return { x: x0, y: y0, w: Math.max(1, x1 - x0), h: Math.max(1, y1 - y0) }
                    }
                    readonly property real k: Math.min((width - 80) / bounds.w, (height - 60) / bounds.h)
                    readonly property real ox: (width - bounds.w * k) / 2
                    readonly property real oy: (height - bounds.h * k) / 2
                    Repeater {
                        model: arr.mons
                        Item {
                            id: sc
                            required property var modelData
                            readonly property bool on: win.picked === "screen:" + modelData.name
                            x: arr.ox + (modelData.x - arr.bounds.x) * arr.k + 6
                            y: arr.oy + (modelData.y - arr.bounds.y) * arr.k + 6
                            width: modelData.width * arr.k - 12; height: modelData.height * arr.k - 12
                            Rectangle {
                                anchors.fill: parent; anchors.margins: -8
                                radius: 26
                                color: "transparent"
                                border.width: sc.on ? 5 : 0; border.color: M3.Md.primary
                            }
                            ClippingRectangle {
                                anchors.fill: parent
                                radius: 18
                                color: M3.Md.surfaceContainerHighest
                                ScreencopyView {
                                    id: view
                                    anchors.fill: parent
                                    captureSource: sc.modelData
                                    live: false
                                }
                                M3.Icon { anchors.centerIn: parent; visible: !view.hasContent; name: "desktop_windows"; size: 44; color: M3.Md.surfaceVariantInk }
                                Rectangle { anchors.fill: parent; color: M3.Md.scrim; opacity: sc.on ? 0 : 0.35
                                    Behavior on opacity { NumberAnimation { duration: Motion.effects } } }
                            }
                            Rectangle {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom; anchors.bottomMargin: 12
                                width: Math.min(parent.width - 16, lbl.implicitWidth + 24); height: 34; radius: 17
                                color: sc.on ? M3.Md.primary : M3.Md.surfaceContainerHighest
                                M3.Txt { id: lbl; anchors.centerIn: parent; width: Math.min(implicitWidth, parent.width - 16); elide: Text.ElideRight; role: "labelLarge"; color: sc.on ? M3.Md.primaryInk : M3.Md.surfaceInk
                                    text: (/^(eDP|LVDS|DSI)/.test(sc.modelData.name) ? Lang.t("Laptop screen") : sc.modelData.name) + " · " + sc.modelData.width + " × " + sc.modelData.height
                                        + (sc.modelData.height > sc.modelData.width ? " · " + Lang.t("portrait") : "") }
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.picked = "screen:" + sc.modelData.name
                                onDoubleClicked: root.choose("screen:" + sc.modelData.name)
                            }
                        }
                    }
                }

                // ---- windows ----
                GridView {
                    id: grid
                    visible: win.tab === "window"
                    x: 40; y: 214
                    width: parent.width - 80; height: parent.height - 214 - 200
                    clip: true
                    cellWidth: Math.floor(width / 3); cellHeight: cellWidth * 9 / 16 + 56
                    boundsBehavior: Flickable.StopAtBounds
                    model: win.windows
                    delegate: Item {
                        id: wt
                        required property var modelData
                        readonly property bool on: win.picked === "window:" + modelData.id
                        // the live window, found by its address
                        readonly property var live: modelData.address ? (Hyprland.toplevels.values.find(t => "0x" + String(t.address).replace(/^0x/, "") === modelData.address) ?? null) : null
                        width: grid.cellWidth; height: grid.cellHeight
                        Item {
                            id: pic
                            x: 10; y: 10
                            width: parent.width - 20; height: width * 9 / 16
                            Rectangle { anchors.fill: parent; anchors.margins: -8; radius: 28; color: "transparent"
                                border.width: wt.on ? 5 : 0; border.color: M3.Md.primary }
                            ClippingRectangle {
                                anchors.fill: parent
                                radius: 20
                                color: M3.Md.surfaceContainerHighest
                                ScreencopyView {
                                    id: wv
                                    anchors.fill: parent
                                    captureSource: wt.live && wt.live.wayland ? wt.live.wayland : null
                                    live: false
                                }
                                AppIcon { anchors.centerIn: parent; visible: !wv.hasContent; size: 64; icon: Apps.iconNameFor(wt.modelData.app); name: wt.modelData.app }
                            }
                        }
                        Row {
                            x: 12; y: pic.y + pic.height + 12
                            spacing: 10
                            width: parent.width - 24
                            AppIcon { anchors.verticalCenter: parent.verticalCenter; size: 22; icon: Apps.iconNameFor(wt.modelData.app); name: wt.modelData.app }
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; width: parent.width - 32; elide: Text.ElideRight; role: "titleSmall"
                                text: wt.modelData.title || wt.modelData.app }
                        }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: win.picked = "window:" + wt.modelData.id
                            onDoubleClicked: root.choose("window:" + wt.modelData.id)
                        }
                    }
                    SettingsWheel { view: grid }
                }

                // ---- a part of the screen ----
                Rectangle {
                    visible: win.tab === "area"
                    x: 40; y: 206; width: parent.width - 80; height: parent.height - 206 - 200
                    radius: M3.Md.cornerXL
                    color: M3.Md.surfaceContainer
                    Column {
                        anchors.centerIn: parent; spacing: 14
                        Blob { anchors.horizontalCenter: parent.horizontalCenter; size: 88; lobes: 4; fill: M3.Md.secondaryContainer
                            M3.Icon { anchors.centerIn: parent; name: "crop_free"; size: 40; color: M3.Md.secondaryContainerInk } }
                        M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleLarge"; text: Lang.t("Draw an area") }
                        M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                            text: Lang.t("After “Share”, drag a frame on the screen.") }
                    }
                }

                // ---- options ----
                Row {
                    x: 40; y: parent.height - 164
                    spacing: 12
                    opacity: win.at(4)
                    Repeater {
                        model: [{ i: "notifications_off", t: Lang.t("Hide notifications"), on: Config.shareHidesNotes, key: "notes" },
                                { i: "history", t: Lang.t("Allow again without asking"), on: root.again, key: "again" }]
                        M3.Interactive {
                            required property var modelData
                            height: 64; restRadius: 20; pressedRadius: 14
                            width: orow.implicitWidth + 28
                            color: M3.Md.surfaceContainer
                            function flip() { if (modelData.key === "notes") Config.shareHidesNotes = !Config.shareHidesNotes; else root.again = !root.again }
                            onClicked: flip()
                            Row {
                                id: orow; x: 16; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                                M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: modelData.i; size: 22; color: M3.Md.surfaceVariantInk }
                                M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: modelData.t }
                                M3.Switch {
                                    id: sw
                                    anchors.verticalCenter: parent.verticalCenter
                                    interactive: false
                                    checked: modelData.on
                                }
                            }
                        }
                    }
                }
                Row {
                    anchors { right: parent.right; rightMargin: 40; bottom: parent.bottom; bottomMargin: 36 }
                    spacing: 10
                    opacity: win.at(5)
                    M3.Button { variant: "text"; size: "medium"; text: Lang.t("Cancel"); onClicked: root.choose("") }
                    M3.Button { variant: "filled"; size: "medium"; icon: "screen_share"; text: Lang.t("Share"); onClicked: win.share() }
                }
            }
        }
    }
}
