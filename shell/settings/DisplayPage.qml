import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Displays. On top a picture of how the screens sit next to each other: click
// one to select it, drag it to where it really stands. Below, the selected
// screen's resolution, refresh rate and scale as dropdown menus.
// A new mode is applied first and saved only once confirmed, so a mode the
// screen cannot show never locks you out. Moving screens needs no confirmation.
ColumnLayout {
    id: page
    spacing: 24

    readonly property var outputs: Compositor.outputs
    property string selected: ""
    readonly property var current: outputs.find(o => o.name === selected) ?? (outputs[0] ?? null)
    readonly property bool several: outputs.length > 1

    Component.onCompleted: Compositor.refreshOutputs()

    // ---- mode changes: apply, then keep or revert ----------------------------------------
    // Pending confirmation: { name, mode, scale, oldMode, oldScale }
    property var pending: null
    property int secondsLeft: 0

    function resolutionOf(mode) { return mode.split("@")[0] }
    function rateOf(mode) { return parseFloat(mode.split("@")[1]) }
    // transform: 0-3 quarter turns; hdr: "hdr", "sdr" or "" (not chosen).
    function saveMode(name, mode, scale, transform, hdr) {
        const entry = [name, mode, scale, transform ?? 0, hdr ?? ""].join("|")
        Config.displays = Config.displays.filter(e => e.split("|")[0] !== name).concat([entry])
    }
    function savedOf(name) { return WmConfig.displays.find(d => d.name === name) ?? null }
    // Every screen needs its mode written down before it can be placed,
    // mirrored or switched off. A screen that is off reports no mode, so its
    // best one is used.
    function rememberModes() {
        for (const o of outputs) {
            if (Config.displays.some(e => e.split("|")[0] === o.name)) continue
            const mode = /^[1-9]\d*x[1-9]\d*@/.test(o.mode) ? o.mode : (o.modes[0] ?? "")
            if (mode) saveMode(o.name, mode, o.scale > 0 ? o.scale : 1, o.transform ?? 0, "")
        }
    }

    // ---- how the screens are used: extend, duplicate, or only one -----------------------
    function nice(o) { return o.name.startsWith("eDP") || o.name.startsWith("LVDS") ? Lang.t("Laptop screen") : o.name }
    function stateOf(o) { return o.disabled ? "off" : (o.mirror ? "mirror" : "on") }
    // "extend" | "duplicate" | "only:<name>" | "custom"
    readonly property string layout: {
        if (outputs.length < 2) return "extend"
        const on = outputs.filter(o => stateOf(o) === "on"), off = outputs.filter(o => stateOf(o) === "off")
        if (on.length === outputs.length) return "extend"
        if (on.length === 1 && off.length === outputs.length - 1) return "only:" + on[0].name
        if (on.length === 1 && off.length === 0) return "duplicate"
        return "custom"
    }
    readonly property var layouts: {
        const list = [
            { value: "extend", icon: "view_column_2", label: Lang.t("Extend"), hint: Lang.t("One big desktop across all screens") },
            { value: "duplicate", icon: "content_copy", label: Lang.t("Duplicate"), hint: Lang.t("The same picture on every screen") }
        ]
        for (const o of outputs)
            list.push({ value: "only:" + o.name, icon: nice(o) === o.name ? "desktop_windows" : "laptop_chromebook",
                label: Lang.t("Only %1", nice(o) === o.name ? o.name : Lang.t("laptop")), hint: Lang.t("Other screens are switched off") })
        return list
    }

    // The size a screen has on the desktop, also while it is off (from its
    // saved mode and scale).
    function sizeOf(o) {
        if (o.w > 1 && o.h > 1 && !o.disabled) return { w: o.w, h: o.h }
        const saved = WmConfig.displays.find(d => d.name === o.name)
        const m = (saved ? saved.mode : (o.modes[0] ?? "1920x1080@60")).match(/^(\d+)x(\d+)/)
        const s = saved ? saved.scale : (o.scale > 0 ? o.scale : 1)
        return m ? { w: Math.round(parseInt(m[1]) / s), h: Math.round(parseInt(m[2]) / s) } : { w: 1920, h: 1080 }
    }
    // Where a screen sits now or sat last: { x, y } or null.
    function spotOf(o) {
        const p = WmConfig.places[o.name]
        if (p && typeof p === "object") return p
        if (WmConfig.spots[o.name]) return WmConfig.spots[o.name]
        return stateOf(o) === "on" ? { x: o.x, y: o.y } : null
    }

    // Writes one state per screen: { name: "on" | "mirror" | "off" }. Every
    // screen that is on gets a fixed place: the one it has, or the one it had
    // before it went off; a screen that goes off keeps its place written down
    // for when it comes back. Asks to be confirmed, like a new mode.
    function useScreens(states) {
        if (!Object.values(states).includes("on")) return        // never all off
        rememberModes()
        const old = Config.displayPlaces.slice()
        const entries = [], taken = []
        const free = (x, y, sz) => !taken.some(t => x < t.x + t.w && x + sz.w > t.x && y < t.y + t.h && y + sz.h > t.y)
        // Screens that stay on first, then the ones that come back.
        const ordered = outputs.slice().sort((a, b) => (stateOf(a) === "on" ? 0 : 1) - (stateOf(b) === "on" ? 0 : 1))
        for (const o of ordered) {
            const want = states[o.name] ?? stateOf(o)
            const spot = spotOf(o)
            if (want === "mirror" || want === "off") {
                entries.push(o.name + "=" + want + (spot ? "@" + spot.x + "," + spot.y : ""))
                continue
            }
            const sz = sizeOf(o)
            let at = spot && free(spot.x, spot.y, sz) ? spot : null
            // No place, or it is taken now: right of everything else.
            if (!at) at = { x: taken.reduce((m, t) => Math.max(m, t.x + t.w), 0), y: 0 }
            taken.push({ x: at.x, y: at.y, w: sz.w, h: sz.h })
            entries.push(o.name + "=" + at.x + "," + at.y)
        }
        Config.displayPlaces = entries
        pending = { layout: true, old: old }
        secondsLeft = 15
        countdown.restart()
        reread.restart()
    }
    function setLayout(kind) {
        const states = {}
        const main = kind.startsWith("only:") ? kind.slice(5) : (outputs.find(o => nice(o) !== o.name) ?? outputs[0]).name
        for (const o of outputs)
            states[o.name] = kind === "extend" ? "on" : (o.name === main ? "on" : (kind === "duplicate" ? "mirror" : "off"))
        useScreens(states)
    }
    function setState(name, state) {
        const states = {}
        for (const o of outputs) states[o.name] = o.name === name ? state : stateOf(o)
        // The screen the others copy cannot disappear: they go back to normal.
        if (state !== "on" && !Object.values(states).includes("on")) return
        useScreens(states)
    }

    // hdr: "hdr", "sdr" or "" (leave the colours as they are).
    function apply(output, mode, scale, transform, hdr) {
        const saved = savedOf(output.name)
        pending = { name: output.name, mode: mode, scale: scale, transform: transform, hdr: hdr,
            oldMode: output.mode, oldScale: output.scale, oldTransform: output.transform ?? 0,
            oldHdr: saved ? saved.hdr : "", wasHdr: !!output.hdr }
        secondsLeft = 15
        Compositor.applyOutput(output.name, mode, scale, transform, hdr === "" ? undefined : hdr === "hdr")
        countdown.restart()
    }
    function keep() {
        countdown.stop()
        if (!pending.layout) saveMode(pending.name, pending.mode, pending.scale, pending.transform, pending.hdr)
        pending = null
    }
    function revert() {
        countdown.stop()
        if (pending && pending.layout) { Config.displayPlaces = pending.old; reread.restart() }
        else if (pending) Compositor.applyOutput(pending.name, pending.oldMode, pending.oldScale, pending.oldTransform,
            pending.hdr === pending.oldHdr ? undefined : pending.wasHdr)
        pending = null
    }
    Timer {
        id: countdown
        interval: 1000
        repeat: true
        onTriggered: { page.secondsLeft -= 1; if (page.secondsLeft <= 0) page.revert() }
    }

    // ---- arrangement ---------------------------------------------------------------------
    // Positions just set by dragging, shown until the compositor reports them back.
    property var draft: ({})
    onOutputsChanged: draft = ({})
    Timer { id: reread; interval: 1200; onTriggered: Compositor.refreshOutputs() }

    function rectOf(o) {
        const d = draft[o.name]
        return { x: d ? d.x : o.x, y: d ? d.y : o.y, w: Math.max(1, o.w), h: Math.max(1, o.h) }
    }
    readonly property var placed: outputs.filter(o => !o.mirror && !o.disabled)
    // The compositor's list is a new one after every look. The picture and
    // the lists below are built from names, which stay the same, so a look
    // does not tear down and rebuild what is on screen.
    readonly property string placedNames: placed.map(o => o.name).join("\n")
    readonly property string otherNames: outputs.filter(o => o.mirror || o.disabled).map(o => o.name).join("\n")
    readonly property var nobody: ({ name: "", description: "", mode: "0x0@0", scale: 1, modes: [], x: 0, y: 0, w: 1, h: 1, mirror: false, disabled: false })
    function byName(name) { return outputs.find(o => o.name === name) ?? nobody }
    readonly property bool mirrorable: Compositor.name === "hyprland" && several

    // Finds the nearest spot where screen `name` touches another one without
    // overlapping any, lining its edges up when they are close.
    function snap(name, x, y) {
        const me = rectOf(outputs.find(o => o.name === name))
        const others = placed.filter(o => o.name !== name).map(o => rectOf(o))
        if (others.length === 0) return { x: 0, y: 0 }
        const near = 90
        const overlaps = (cx, cy) => others.some(o => cx < o.x + o.w && cx + me.w > o.x && cy < o.y + o.h && cy + me.h > o.y)
        let best = null
        const consider = (cx, cy) => {
            if (overlaps(cx, cy)) return
            const d = Math.hypot(cx - x, cy - y)
            if (!best || d < best.d) best = { x: Math.round(cx), y: Math.round(cy), d: d }
        }
        for (const o of others) {
            let cy = Math.max(o.y - me.h + 60, Math.min(o.y + o.h - 60, y))
            for (const a of [o.y, o.y + o.h - me.h, o.y + (o.h - me.h) / 2]) if (Math.abs(a - cy) < near) cy = a
            consider(o.x - me.w, cy)
            consider(o.x + o.w, cy)
            let cx = Math.max(o.x - me.w + 60, Math.min(o.x + o.w - 60, x))
            for (const a of [o.x, o.x + o.w - me.w, o.x + (o.w - me.w) / 2]) if (Math.abs(a - cx) < near) cx = a
            consider(cx, o.y - me.h)
            consider(cx, o.y + o.h)
        }
        return best ?? { x: others[0].x + others[0].w, y: others[0].y }
    }

    // Saves where every screen sits (top-left screen at 0,0) and applies it.
    function place(name, x, y) {
        const spot = snap(name, x, y)
        const next = {}
        for (const o of placed) { const r = rectOf(o); next[o.name] = { x: r.x, y: r.y } }
        next[name] = { x: spot.x, y: spot.y }
        const minX = Math.min(...Object.values(next).map(p => p.x)), minY = Math.min(...Object.values(next).map(p => p.y))
        const entries = []
        for (const n of Object.keys(next)) {
            next[n] = { x: next[n].x - minX, y: next[n].y - minY }
            entries.push(n + "=" + next[n].x + "," + next[n].y)
        }
        // Screens that are off or mirrored keep their entry, with the place
        // they had before.
        for (const o of outputs) {
            if (!o.disabled && !o.mirror) continue
            const saved = Config.displayPlaces.find(e => e.startsWith(o.name + "=") && /=(off|mirror)/.test(e))
            entries.push(saved ?? (o.name + (o.disabled ? "=off" : "=mirror")))
        }
        rememberModes()
        draft = next
        Config.displayPlaces = entries
        reread.restart()
    }
    // ---- keep / revert banner ----------------------------------------------------------
    Rectangle {
        Layout.fillWidth: true
        visible: !!page.pending
        implicitHeight: 96
        radius: Theme.cornerXXL
        color: Theme.tertiaryContainer

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 18
            spacing: 12
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    text: page.pending && page.pending.layout ? Lang.t("Keep this screen setup?") : Lang.t("Keep these display settings?")
                    font.pixelSize: Theme.textTitle + 4
                    font.weight: Font.Black
                    color: Theme.inkOnTertiaryContainer
                }
                Label {
                    Layout.fillWidth: true
                    text: Lang.t("Reverting in ") + page.secondsLeft + Lang.t(" seconds.")
                    color: Theme.inkOnTertiaryContainer
                    opacity: 0.85
                }
            }
            Pressable {
                implicitWidth: 104
                implicitHeight: 52
                color: Theme.surfaceContainerHigh
                onClicked: page.revert()
                Label { anchors.centerIn: parent; text: Lang.t("Revert"); font.weight: Font.Bold }
            }
            Pressable {
                implicitWidth: 104
                implicitHeight: 52
                color: Theme.tertiary
                tint: Theme.surface
                onClicked: page.keep()
                Label { anchors.centerIn: parent; text: Lang.t("Keep"); font.weight: Font.Bold; color: Theme.surface }
            }
        }
    }

    // ---- the screens: a picture of the desk, and how they are used ----------------------
    readonly property string mainName: Config.mainScreen.length > 0 && Quickshell.screens.some(s => s.name === Config.mainScreen)
        ? Config.mainScreen : (Quickshell.screens.length > 0 ? Quickshell.screens[0].name : "")
    function isLaptop(o) { return /^(eDP|LVDS|DSI)/.test(o.name) }
    function modelOf(o) {
        const s = Quickshell.screens.find(x => x.name === o.name)
        return s && s.model ? s.model : (o.description || "")
    }
    function facts(o) {
        const rate = Math.round(rateOf(o.mode) || 0)
        return resolutionOf(o.mode).replace("x", " × ") + (rate > 0 ? "  ·  " + rate + " Hz" : "") + "  ·  " + Math.round((o.scale || 1) * 100) + " %"
    }

    Rectangle {
        id: stage
        Layout.fillWidth: true
        implicitHeight: page.several ? 400 : 330
        radius: Theme.cornerXXL
        color: Theme.surfaceContainer
        clip: true

        // The desk the screens stand on.
        Rectangle {
            id: desk
            anchors { left: parent.left; right: parent.right; top: parent.top; margins: 10 }
            height: parent.height - (page.several ? 96 : 54)
            radius: Theme.cornerXL
            color: Theme.surfaceContainerLow

            // Bounding box of all screens and the factor that fits it in here
            // (room is left under it for stands).
            readonly property var box: {
                let x0 = 0, y0 = 0, x1 = 1, y1 = 1, first = true
                for (const o of page.placed) {
                    const r = page.rectOf(o)
                    if (first) { x0 = r.x; y0 = r.y; x1 = r.x + r.w; y1 = r.y + r.h; first = false }
                    else { x0 = Math.min(x0, r.x); y0 = Math.min(y0, r.y); x1 = Math.max(x1, r.x + r.w); y1 = Math.max(y1, r.y + r.h) }
                }
                return { x: x0, y: y0, w: Math.max(1, x1 - x0), h: Math.max(1, y1 - y0) }
            }
            readonly property real k: Math.min((width - 120) / box.w, (height - 90) / box.h, 0.2)
            readonly property real ox: (width - box.w * k) / 2 - box.x * k
            readonly property real oy: (height - 26 - box.h * k) / 2 - box.y * k

            Label {
                visible: page.outputs.length === 0
                anchors.centerIn: parent
                text: Compositor.supported ? Lang.t("Looking for displays…") : Lang.t("No supported window manager is running.")
                color: Theme.inkMuted
            }

            Repeater {
                model: page.placedNames.length > 0 ? page.placedNames.split("\n") : []

                Item {
                    id: screen
                    required property int index
                    readonly property string name: page.placedNames.split("\n")[index] ?? ""
                    readonly property var modelData: page.byName(name)
                    readonly property var r: page.rectOf(modelData)
                    readonly property bool current: page.current && page.current.name === modelData.name
                    readonly property bool laptop: page.isLaptop(modelData)
                    // A screen with no other one under it stands on the desk.
                    readonly property bool standing: !page.placed.some(o => {
                        if (o.name === modelData.name) return false
                        const q = page.rectOf(o)
                        return q.y >= r.y + r.h - 2 && q.x < r.x + r.w && q.x + q.w > r.x
                    })
                    property real dx: 0
                    property real dy: 0

                    x: desk.ox + r.x * desk.k + dx
                    y: desk.oy + r.y * desk.k + dy
                    width: r.w * desk.k
                    height: r.h * desk.k
                    z: grip.pressed ? 10 : (current ? 2 : 1)
                    scale: grip.pressed ? 1.04 : 1
                    Behavior on scale { Spring {} }
                    Behavior on x { enabled: !grip.pressed; Spring {} }
                    Behavior on y { enabled: !grip.pressed; Spring {} }

                    // Stand (monitor) or keyboard half (laptop).
                    Rectangle {
                        visible: screen.standing && !screen.laptop
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height - 2
                        width: Math.max(10, parent.width * 0.09)
                        height: 16
                        color: Theme.outlineVariant
                    }
                    Rectangle {
                        visible: screen.standing && !screen.laptop
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 12
                        width: parent.width * 0.34
                        height: 6
                        radius: 3
                        color: Theme.outlineVariant
                    }
                    Rectangle {
                        visible: screen.standing && screen.laptop
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: parent.height + 2
                        width: parent.width * 1.12
                        height: 10
                        radius: 5
                        bottomLeftRadius: 8
                        bottomRightRadius: 8
                        color: Theme.outlineVariant
                        Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 0; width: parent.width * 0.16; height: 4; radius: 2; color: Theme.outline }
                    }

                    // The screen itself: a frame and the picture inside.
                    Rectangle {
                        id: frame
                        anchors.fill: parent
                        radius: Theme.cornerM
                        color: screen.current ? Theme.primary : Theme.surfaceContainerHighest
                        Behavior on color { Tint {} }

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: screen.current ? 4 : 3
                            radius: Theme.cornerS
                            gradient: Gradient {
                                GradientStop { position: 0; color: screen.current ? Theme.primaryContainer : Theme.surfaceContainerHigh }
                                GradientStop { position: 1; color: screen.current ? Qt.darker(Theme.primaryContainer, 1.25) : Theme.surfaceContainer }
                            }

                            Column {
                                anchors.centerIn: parent
                                width: parent.width - 16
                                spacing: 2
                                MIcon {
                                    visible: screen.height > 92
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    icon: screen.laptop ? "laptop_chromebook" : "desktop_windows"
                                    filled: screen.current
                                    size: 22
                                    color: screen.current ? Theme.inkOnPrimaryContainer : Theme.primary
                                }
                                Label {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: screen.laptop ? Lang.t("Laptop screen") : (page.modelOf(screen.modelData) || screen.modelData.name)
                                    font.weight: Font.Black
                                    font.pixelSize: Theme.textTitle
                                    color: screen.current ? Theme.inkOnPrimaryContainer : Theme.ink
                                }
                                Label {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: screen.modelData.name
                                    font.pixelSize: Theme.textLabelS
                                    font.weight: Font.DemiBold
                                    color: screen.current ? Theme.inkOnPrimaryContainer : Theme.inkMuted
                                }
                                Label {
                                    visible: screen.height > 72
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: page.facts(screen.modelData)
                                    font.pixelSize: Theme.textLabelS
                                    color: screen.current ? Theme.inkOnPrimaryContainer : Theme.inkMuted
                                    opacity: 0.85
                                }
                            }

                            // What this screen is for: main screen, the pen's screen, no bar.
                            Row {
                                anchors { top: parent.top; right: parent.right; margins: 6 }
                                spacing: 4
                                Repeater {
                                    model: [
                                        { on: page.several && page.mainName === screen.modelData.name, icon: "star" },
                                        { on: Config.tabletScreen === screen.modelData.name, icon: "stylus" },
                                        { on: Config.barHidden.includes(screen.modelData.name), icon: "toolbar" }
                                    ].filter(b => b.on)
                                    Rectangle {
                                        required property var modelData
                                        width: 24
                                        height: 24
                                        radius: 12
                                        color: screen.current ? Theme.primary : Theme.secondaryContainer
                                        MIcon {
                                            anchors.centerIn: parent
                                            icon: parent.modelData.icon
                                            filled: true
                                            size: 14
                                            color: screen.current ? Theme.inkOnPrimary : Theme.inkOnSecondaryContainer
                                            opacity: parent.modelData.icon === "toolbar" ? 0.5 : 1
                                        }
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: grip
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: page.several ? (pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.PointingHandCursor
                        property point start
                        onPressed: mouse => { page.selected = screen.modelData.name; start = mapToItem(desk, mouse.x, mouse.y) }
                        onPositionChanged: mouse => {
                            if (!pressed || !page.several) return
                            const now = mapToItem(desk, mouse.x, mouse.y)
                            screen.dx = now.x - start.x
                            screen.dy = now.y - start.y
                        }
                        onReleased: {
                            const moved = Math.abs(screen.dx) + Math.abs(screen.dy) > 6
                            const x = screen.r.x + screen.dx / desk.k, y = screen.r.y + screen.dy / desk.k
                            screen.dx = 0
                            screen.dy = 0
                            if (moved && page.several) page.place(screen.modelData.name, x, y)
                        }
                    }
                }
            }

            Label {
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 12 }
                horizontalAlignment: Text.AlignHCenter
                elide: Text.ElideRight
                visible: page.outputs.length > 0
                text: page.placed.length > 1 ? Lang.t("Drag a screen to where it stands on your desk. Click one to change its settings.")
                    : (page.several ? Lang.t("Only this screen carries the desktop. The others are listed below.") : Lang.t("One screen connected."))
                font.pixelSize: Theme.textLabelS
                color: Theme.inkMuted
            }
        }

        // Extend / duplicate / only one: one connected group under the desk.
        Rectangle {
            visible: page.several
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 14 }
            height: 64
            radius: Theme.cornerFull
            color: Theme.surfaceContainerHighest

            Row {
                anchors.fill: parent
                anchors.margins: 5
                spacing: 4
                Repeater {
                    model: page.layouts
                    Pressable {
                        id: tile
                        required property var modelData
                        required property int index
                        readonly property bool current: page.layout === modelData.value
                        width: (parent.width - 4 * (page.layouts.length - 1)) / page.layouts.length
                        height: parent.height
                        enabledInput: !page.pending
                        color: current ? Theme.primary : "transparent"
                        tint: current ? Theme.inkOnPrimary : Theme.ink
                        restRadius: current ? Theme.cornerFull : Theme.cornerM
                        pressedRadius: Theme.cornerS
                        Behavior on color { Tint {} }
                        onClicked: if (!current) page.setLayout(modelData.value)

                        Row {
                            anchors.centerIn: parent
                            spacing: 10
                            MIcon {
                                anchors.verticalCenter: parent.verticalCenter
                                icon: tile.modelData.icon
                                filled: tile.current
                                size: 22
                                color: tile.current ? Theme.inkOnPrimary : Theme.primary
                            }
                            Column {
                                anchors.verticalCenter: parent.verticalCenter
                                Label {
                                    width: Math.min(implicitWidth, tile.width - 60)
                                    text: tile.modelData.label
                                    font.weight: Font.Bold
                                    color: tile.current ? Theme.inkOnPrimary : Theme.ink
                                }
                                Label {
                                    width: Math.min(implicitWidth, tile.width - 60)
                                    text: tile.modelData.hint
                                    font.pixelSize: Theme.textLabelS
                                    color: tile.current ? Theme.inkOnPrimary : Theme.inkMuted
                                    opacity: 0.9
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- the selected screen -------------------------------------------------------------
    SegGroup {
        id: group
        visible: !!page.current
        title: page.current ? page.current.name + (page.current.description ? "  ·  " + page.current.description : "") : ""

        readonly property var output: page.current ?? ({ name: "", mode: "0x0@0", scale: 1, modes: [], mirror: false, transform: 0, hdr: false, hdrCapable: false })
        // What is selected in the menus; follows the screen until changed.
        property string resolution: page.resolutionOf(output.mode)
        property real rate: page.rateOf(output.mode)
        property real zoom: output.scale
        property int turn: output.transform ?? 0
        property bool hdr: !!output.hdr
        function reset() {
            resolution = Qt.binding(() => page.resolutionOf(output.mode))
            rate = Qt.binding(() => page.rateOf(output.mode))
            zoom = Qt.binding(() => output.scale)
            turn = Qt.binding(() => output.transform ?? 0)
            hdr = Qt.binding(() => !!output.hdr)
        }
        // Only a different screen, or a mode that really changed, resets the
        // menus. A mere new look at the screens leaves your choice alone.
        readonly property string shape: output.name + "|" + output.mode + "|" + output.scale + "|" + output.transform + "|" + output.hdr
        onShapeChanged: reset()

        readonly property var resolutions: {
            const seen = []
            for (const m of output.modes) {
                const r = page.resolutionOf(m)
                if (!seen.includes(r)) seen.push(r)
            }
            return seen.sort((a, b) => parseInt(b) - parseInt(a) || parseInt(b.split("x")[1]) - parseInt(a.split("x")[1])).slice(0, 12)
        }
        readonly property var rates: {
            const seen = [], out = []
            for (const m of output.modes.filter(m => page.resolutionOf(m) === resolution).sort((a, b) => page.rateOf(b) - page.rateOf(a))) {
                const hz = Math.round(page.rateOf(m))
                if (!seen.includes(hz)) { seen.push(hz); out.push(m) }
            }
            return out
        }
        readonly property string mode: {
            const exact = rates.find(m => Math.abs(page.rateOf(m) - rate) < 0.6)
            return exact ?? rates[0] ?? output.mode
        }
        // Scales that give a whole number of pixels at this resolution.
        readonly property var scales: {
            const w = parseInt(resolution), h = parseInt(resolution.split("x")[1])
            const ok = [1, 1.25, 4 / 3, 1.5, 1.6, 5 / 3, 1.75, 2, 2.5, 3].filter(s =>
                Math.abs(w / s - Math.round(w / s)) < 0.01 && Math.abs(h / s - Math.round(h / s)) < 0.01 && w / s >= 960)
            if (!ok.some(s => Math.abs(s - output.scale) < 0.01)) ok.push(output.scale)
            return ok.sort((a, b) => a - b)
        }
        readonly property bool hdrChanged: output.hdrCapable === true && hdr !== !!output.hdr
        readonly property bool dirty: mode !== output.mode || Math.abs(zoom - output.scale) > 0.01
            || turn !== (output.transform ?? 0) || hdrChanged

        SegItem {
            icon: "aspect_ratio"
            hue: 0
            lobes: 4
            title: Lang.t("Resolution")
            description: Lang.t("How many pixels the screen shows. The top entry is its sharpest.")
            Dropdown {
                width: 230
                value: group.resolution
                options: group.resolutions.map(r => ({ value: r, label: r.replace("x", " × ") }))
                onPicked: v => group.resolution = v
            }
        }
        SegItem {
            icon: "speed"
            hue: 1
            lobes: 8
            title: Lang.t("Refresh rate")
            description: Lang.t("Higher is smoother and uses a little more power.")
            Dropdown {
                width: 230
                value: page.rateOf(group.mode)
                options: group.rates.map(m => ({ value: page.rateOf(m), label: Math.round(page.rateOf(m)) + " Hz" }))
                onPicked: v => group.rate = v
            }
        }
        SegItem {
            icon: "zoom_in"
            hue: 2
            lobes: 0
            title: Lang.t("Scale")
            description: Lang.t("How large apps and text appear. Voidline's own size is under Interface.")
            Dropdown {
                width: 230
                value: group.zoom
                options: group.scales.map(s => ({ value: s, label: Math.round(s * 100) + "%" }))
                onPicked: v => group.zoom = v
            }
        }
        SegItem {
            icon: "screen_rotation"
            hue: 5
            lobes: 5
            title: Lang.t("Orientation")
            description: Lang.t("For a screen that stands upright or hangs upside down.")
            Dropdown {
                width: 230
                value: group.turn
                options: [
                    { value: 0, label: Lang.t("Landscape") },
                    { value: 1, label: Lang.t("Portrait (90°)") },
                    { value: 2, label: Lang.t("Upside down (180°)") },
                    { value: 3, label: Lang.t("Portrait, flipped (270°)") }
                ]
                onPicked: v => group.turn = v
            }
        }
        SegItem {
            visible: group.output.hdrCapable === true
            icon: "hdr_on"
            hue: 1
            lobes: 0
            title: Lang.t("HDR")
            description: Lang.t("Brighter highlights and deeper colours in HDR videos and games. Normal pictures may look a little paler.")
            Toggle {
                checked: group.hdr
                onToggled: v => group.hdr = v
            }
        }
        SegItem {
            visible: group.dirty || !!page.pending
            icon: "done_all"
            hue: 4
            lobes: 5
            title: Lang.t("Apply changes")
            description: Lang.t("You will be asked to confirm; otherwise it reverts after 15 seconds.")
            Row {
                spacing: 8
                Pressable {
                    width: 96
                    height: 46
                    enabledInput: !page.pending
                    color: Theme.surfaceContainerHighest
                    onClicked: group.reset()
                    Label { anchors.centerIn: parent; text: Lang.t("Reset"); font.weight: Font.DemiBold }
                }
                Pressable {
                    width: 110
                    height: 46
                    enabledInput: group.dirty && !page.pending
                    opacity: enabledInput ? 1 : 0.5
                    color: Theme.primary
                    tint: Theme.inkOnPrimary
                    onClicked: {
                        const saved = page.savedOf(group.output.name)
                        const colour = group.hdrChanged ? (group.hdr ? "hdr" : "sdr") : (saved ? saved.hdr : "")
                        page.apply(group.output, group.mode, Math.round(group.zoom * 1000000) / 1000000, group.turn, colour)
                    }
                    Label { anchors.centerIn: parent; text: Lang.t("Apply"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                }
            }
        }
        SegItem {
            visible: page.several
            icon: "tv_options_input_settings"
            hue: 3
            lobes: 5
            title: Lang.t("Use this screen")
            description: page.stateOf(group.output) === "off" ? Lang.t("Switched off.")
                : (page.stateOf(group.output) === "mirror" ? Lang.t("Shows a copy of the main screen.") : Lang.t("Part of the desktop."))
            Dropdown {
                width: 230
                enabledInput: !page.pending
                value: page.stateOf(group.output)
                options: [
                    { value: "on", label: Lang.t("On") },
                    { value: "mirror", label: Lang.t("Same picture") },
                    { value: "off", label: Lang.t("Off") }
                ]
                onPicked: v => page.setState(group.output.name, v)
            }
        }
    }

    // A mirrored screen is not in the picture above; this is how to select it.
    SegGroup {
        visible: page.outputs.some(o => o.mirror || o.disabled)
        title: Lang.t("Other screens")
        Repeater {
            model: page.otherNames.length > 0 ? page.otherNames.split("\n") : []
            SegItem {
                required property int index
                readonly property var modelData: page.byName(page.otherNames.split("\n")[index] ?? "")
                icon: modelData.disabled ? "desktop_access_disabled" : "content_copy"
                hue: 5
                lobes: 0
                title: modelData.name + (modelData.description ? "  ·  " + modelData.description : "")
                description: (modelData.disabled ? Lang.t("Switched off") : Lang.t("Shows the same picture")) + Lang.t(". Click to change its settings.")
                clickable: true
                onClicked: page.selected = modelData.name
            }
        }
    }

    // ---- several screens -------------------------------------------------------------
    SegGroup {
        visible: Quickshell.screens.length > 1
        title: Lang.t("Several screens")
        SegItem {
            icon: "star"
            hue: 1
            lobes: 8
            title: Lang.t("Main screen")
            description: Lang.t("Notifications appear here. Panels and the launcher open on the screen you are working on.")
            Dropdown {
                width: 260
                value: page.mainName
                options: Quickshell.screens.map(s => ({ value: s.name, label: s.name + (s.model ? "  ·  " + s.model : "") }))
                onPicked: v => Config.mainScreen = v
            }
        }
        Repeater {
            model: Quickshell.screens
            SegItem {
                required property var modelData
                icon: "toolbar"
                hue: 3
                lobes: 4
                title: Lang.t("Bar on %1", modelData.name)
                description: (modelData.model ? modelData.model + "  ·  " : "") + Lang.t("Turn off for a pen display or a screen for games and videos.")
                Toggle {
                    checked: !Config.barHidden.includes(modelData.name)
                    // At least one screen keeps its bar.
                    readonly property bool last: Quickshell.screens.filter(s => !Config.barHidden.includes(s.name)).length <= 1
                    opacity: checked && last ? 0.4 : 1
                    onToggled: v => {
                        if (!v && last) return
                        Config.barHidden = v ? Config.barHidden.filter(n => n !== modelData.name) : Config.barHidden.concat([modelData.name])
                    }
                }
            }
        }
    }

    // ---- brightness -----------------------------------------------------------------
    SegGroup {
        visible: Brightness.available || Brightness.externals.length > 0 || page.cabled
        title: Lang.t("Brightness")
        SliderItem {
            visible: Brightness.available
            icon: "brightness_medium"
            hue: 3
            lobes: 8
            title: Lang.t("Laptop screen")
            from: 2; to: 100; step: 1; suffix: "%"
            value: Math.round(Brightness.value * 100)
            onChanged: v => Brightness.set(v / 100)
        }
        Repeater {
            model: Brightness.externals
            SliderItem {
                required property var modelData
                required property int index
                icon: "desktop_windows"
                hue: 4 + index
                lobes: [0, 4, 5][index % 3]
                title: modelData.name
                description: modelData.connector
                from: 0; to: 100; step: 1; suffix: "%"
                value: Math.round(Brightness.levelOf(modelData.bus) * 100)
                onChanged: v => Brightness.setExternal(modelData.bus, v / 100)
            }
        }
        // A monitor on a cable, but no way to reach its brightness yet.
        SegItem {
            visible: page.cabled && Brightness.externals.length === 0
            icon: "desktop_windows"
            hue: 5
            lobes: 4
            title: Lang.t("Monitors on a cable")
            description: Brightness.looking ? Lang.t("Asking the monitors…")
                : (Brightness.ddcProblem === "missing" ? Lang.t("Install the package ddcutil to change their brightness from here.")
                    : (Brightness.ddcProblem === "blocked" ? Lang.t("ddcutil is installed, but the monitors cannot be reached yet. Restart the computer once.")
                        : Lang.t("This monitor does not let its brightness be changed over the cable (DDC/CI). Look for the setting in the monitor's own menu.")))
            Pressable {
                width: get.implicitWidth + 36
                height: 44
                color: Brightness.ddcProblem === "missing" ? Theme.primary : Theme.surfaceContainerHighest
                restRadius: Theme.cornerFull
                onClicked: Brightness.ddcProblem === "missing" ? Shell.findApp("ddcutil") : Brightness.rescan()
                Label {
                    id: get
                    anchors.centerIn: parent
                    text: Brightness.ddcProblem === "missing" ? Lang.t("Install") : Lang.t("Look again")
                    font.weight: Font.Bold
                    color: Brightness.ddcProblem === "missing" ? Theme.inkOnPrimary : Theme.ink
                }
            }
        }
    }
    // Screens other than the laptop's own panel.
    readonly property bool cabled: page.outputs.some(o => !/^(eDP|LVDS|DSI)/.test(o.name))
}
