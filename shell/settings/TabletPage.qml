import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Drawing tablets and pen displays: which screen the pen works on (any
// tablet), a surface to try the pen, and through OpenTabletDriver what most
// people change: pressure, how hard to press, left hand, area, pen buttons.
// OpenTabletDriver's own window stays for everything else.
ColumnLayout {
    id: page
    spacing: 24

    Component.onCompleted: Tablet.refresh()
    // OTD can change its virtual bounds even when the connector stays the same.
    readonly property string layoutKey: Quickshell.screens.map(s =>
        [s.name, s.x, s.y, s.width, s.height].join(",")).join("|")
    onLayoutKeyChanged: layoutRefresh.restart()
    Timer {
        id: layoutRefresh
        interval: 800
        onTriggered: Tablet.refresh()
    }

    function screenLabel(s) { return s.name + (s.model ? "  ·  " + s.model : "") }
    readonly property bool ready: Tablet.running && Tablet.settings !== null

    Rectangle {
        visible: Tablet.problem.length > 0
        Layout.fillWidth: true
        implicitHeight: issue.implicitHeight + 32
        radius: Theme.cornerL
        color: M3.Md.errorContainer
        Label { id: issue; x: 20; y: 16; width: parent.width - 40; wrapMode: Text.Wrap; text: Tablet.problem; font.weight: Font.DemiBold; color: M3.Md.errorContainerInk }
    }

    // ---- getting OpenTabletDriver going ------------------------------------------------
    SegGroup {
        visible: (Tablet.scanned && !Tablet.installed) || (Tablet.installed && !Tablet.running)
            || (Tablet.running && Tablet.kernelDrivers.length > 0) || (Tablet.running && Tablet.tablets.length === 0)
        title: "OpenTabletDriver"

        SegItem {
            visible: Tablet.scanned && !Tablet.installed
            icon: "download"
            hue: 1
            lobes: 8
            title: Lang.t("OpenTabletDriver is not installed")
            description: Lang.t("The driver for Wacom, Huion, XP-Pen, Gaomon and many other tablets: pen pressure, tablet area and pen buttons. It comes from the AUR.")
            Pressable {
                width: 120
                height: 42
                color: M3.Md.primary
                tint: M3.Md.primaryInk
                // It lives in the AUR, so the search there is switched on.
                onClicked: { Config.aurSearch = true; Shell.findApp("opentabletdriver") }
                Label { anchors.centerIn: parent; text: Lang.t("Install"); font.weight: Font.Bold; color: M3.Md.primaryInk }
            }
        }
        SegItem {
            visible: Tablet.installed && !Tablet.running
            icon: "play_circle"
            hue: 2
            lobes: 5
            title: Lang.t("OpenTabletDriver is not running")
            description: Lang.t("Start its background service. It then starts by itself after every login.")
            Pressable {
                width: 120
                height: 42
                color: M3.Md.primary
                tint: M3.Md.primaryInk
                enabled: !Tablet.busy
                onClicked: Tablet.startDaemon()
                Label { anchors.centerIn: parent; text: Lang.t("Start"); font.weight: Font.Bold; color: M3.Md.primaryInk }
            }
        }
        SegItem {
            visible: Tablet.running && Tablet.kernelDrivers.length > 0
            icon: "warning"
            hue: 0
            lobes: 0
            title: Lang.t("The system's tablet driver is still loaded")
            description: Lang.t("%1 takes the tablet before OpenTabletDriver can. After the next restart it stays away by itself; free the tablet now with your password.", Tablet.kernelDrivers.split(" ").join(", "))
            Pressable {
                width: 120
                height: 42
                color: M3.Md.primary
                tint: M3.Md.primaryInk
                enabled: !Tablet.busy
                onClicked: Tablet.freeKernelDrivers()
                Label { anchors.centerIn: parent; text: Lang.t("Free it"); font.weight: Font.Bold; color: M3.Md.primaryInk }
            }
        }
        SegItem {
            visible: Tablet.running && Tablet.tablets.length === 0
            icon: "search"
            hue: 3
            lobes: 8
            title: Lang.t("No tablet found")
            description: Lang.t("Plug the tablet in. If it is plugged in, OpenTabletDriver may not know this model yet.")
            clickable: true
            onClicked: Tablet.refresh()
            MIcon { icon: "refresh"; size: 22; color: M3.Md.surfaceVariantInk }
        }
    }

    // ---- where the pen reaches ---------------------------------------------------------
    readonly property var tab: page.ready ? (Tablet.tablets[0] ?? null) : null
    readonly property string tname: tab ? tab.name : ""
    readonly property string mode: tname ? Tablet.modeOf(tname) : ""
    readonly property var screens: Quickshell.screens.map(s => ({ name: s.name, model: s.model || s.name, x: s.x, y: s.y, w: s.width, h: s.height }))
    readonly property var bounds: {
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        for (const s of screens) { x0 = Math.min(x0, s.x); y0 = Math.min(y0, s.y); x1 = Math.max(x1, s.x + s.w); y1 = Math.max(y1, s.y + s.h) }
        return screens.length ? { x: x0, y: y0, w: x1 - x0, h: y1 - y0 } : { x: 0, y: 0, w: 1, h: 1 }
    }
    readonly property var area: Config.tabletScreen ? (screens.find(s => s.name === Config.tabletScreen) ?? bounds) : bounds
    readonly property var penScreen: screens.find(s => s.name === Config.tabletScreen) ?? null
    function pickScreen(v) {
        const output = Compositor.outputs.find(o => o.name === v)
        Config.tabletIdentity = output?.identity || ""
        Tablet.moveScreen(Config.tabletScreen, v)
        Config.tabletScreen = v
    }
    function modeName(m) { return m === "artist" ? Lang.t("Drawing") : m === "relative" ? Lang.t("Touchpad") : m === "absolute" ? Lang.t("Mouse") : "" }
    readonly property int keyCount: tname ? Tablet.keyCount(tname) : 0
    readonly property int keysSet: { let n = 0; for (let i = 0; i < keyCount; i++) if (Tablet.keyKind(tname, i) !== "none") n++; return n }
    function labelOf(kind) {
        if (!kind || kind === "none") return ""
        const c = Tablet.buttonChoices().concat(Tablet.keyChoices).find(c => c.value === kind)
        return c ? c.label : kind === "none" || !kind ? "" : Lang.t("Something else")
    }

    M3.Hero {
        Layout.fillWidth: true
        icon: "stylus"
        label: page.tname || Lang.t("Drawing tablet")
        big: !page.tab ? Lang.t("No tablet yet")
            : page.penScreen ? Lang.t("On %1", page.penScreen.model) : Lang.t("On all screens")
        text: !Tablet.running ? Lang.t("OpenTabletDriver is not running.")
            : page.mode === "artist" ? Lang.t("OpenTabletDriver runs. Drawing mode: with pressure, the way drawing apps expect it.")
            : page.mode ? Lang.t("OpenTabletDriver runs. %1 mode: no pressure.", page.modeName(page.mode))
            : Lang.t("OpenTabletDriver runs.")
        sideWidth: 0.42
        slotHeight: 150
        Row {
            anchors.centerIn: parent
            spacing: 8
            Repeater {
                model: [
                    { i: Tablet.running ? "check_circle" : "error", t: Lang.t("Driver"), s: Tablet.running ? Lang.t("running") : Lang.t("off") },
                    { i: page.mode === "artist" ? "brush" : "mouse", t: page.modeName(page.mode) || Lang.t("Mode"), s: page.mode === "artist" ? Lang.t("with pressure") : page.mode ? Lang.t("no pressure") : "–" },
                    { i: "keyboard", t: Lang.t("%1 keys", page.keyCount), s: page.keyCount === 0 ? "–" : page.keysSet === 0 ? Lang.t("still free") : Lang.t("%1 set", page.keysSet) }
                ]
                Rectangle {
                    required property var modelData
                    width: 112; height: 120; radius: M3.Md.cornerXL
                    color: M3.Md.alpha(M3.Md.primaryContainerInk, 0.10)
                    Column {
                        anchors.centerIn: parent; spacing: 6
                        M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: parent.parent.modelData.i; size: 30; filled: true; color: M3.Md.primaryContainerInk }
                        M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleSmall"; text: parent.parent.modelData.t; color: M3.Md.primaryContainerInk }
                        M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelSmall"; text: parent.parent.modelData.s; color: M3.Md.primaryContainerInk; opacity: 0.8 }
                    }
                }
            }
        }
    }

    // ---- the pen spans all screens: say so first ----
    Rectangle {
        visible: !Config.tabletScreen && page.screens.length > 1 && !!page.tab
        Layout.fillWidth: true
        implicitHeight: 92
        radius: M3.Md.cornerXL
        color: M3.Md.tertiaryContainer
        Row {
            x: 16; anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            width: parent.width - 32
            Blob {
                size: 56; lobes: 9; fill: M3.Md.tertiary; anchors.verticalCenter: parent.verticalCenter
                M3.Icon { anchors.centerIn: parent; name: "screen_share"; filled: true; color: M3.Md.tertiaryInk }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 80
                M3.Txt { role: "titleMedium"; color: M3.Md.tertiaryContainerInk; text: Lang.t("The pen reaches across all screens") }
                M3.Txt { width: parent.width; wrapMode: Text.Wrap; role: "bodyMedium"; color: M3.Md.tertiaryContainerInk
                    text: Lang.t("On a pen display the line should sit right under the tip: click its screen below.") }
            }
        }
    }

    // ---- area ----
    ColumnLayout {
        visible: page.screens.length > 0
        Layout.fillWidth: true
        spacing: 8
        M3.Section { Layout.fillWidth: true; title: Lang.t("Where the pen reaches") }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: map.height + 150
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainer
            Item {
                id: map
                readonly property real k: Math.min((parent.width - 48) / page.bounds.w, 360 / page.bounds.h)
                x: (parent.width - width) / 2; y: 24
                width: page.bounds.w * k
                height: page.bounds.h * k
                Repeater {
                    model: page.screens
                    Rectangle {
                        required property var modelData
                        readonly property bool pen: modelData.name === Config.tabletScreen
                        x: (modelData.x - page.bounds.x) * map.k + 4; y: (modelData.y - page.bounds.y) * map.k + 4
                        width: modelData.w * map.k - 8; height: modelData.h * map.k - 8
                        radius: M3.Md.cornerM
                        color: M3.Md.surfaceContainerHighest
                        Column {
                            anchors.centerIn: parent; spacing: 4
                            width: parent.width - 16
                            M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: parent.parent.pen ? "draw" : "desktop_windows"; size: 28; color: M3.Md.surfaceVariantInk }
                            M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; role: "titleSmall"; text: parent.parent.modelData.model }
                            M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; role: "labelSmall"; color: M3.Md.surfaceVariantInk
                                text: parent.parent.modelData.name + " · " + parent.parent.modelData.w + " × " + parent.parent.modelData.h }
                        }
                        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; enabled: Compositor.supported; onClicked: page.pickScreen(parent.modelData.name) }
                    }
                }
                Rectangle {   // the pen area
                    x: (page.area.x - page.bounds.x) * map.k; y: (page.area.y - page.bounds.y) * map.k
                    width: page.area.w * map.k; height: page.area.h * map.k
                    radius: M3.Md.cornerL
                    color: M3.Md.alpha(M3.Md.primary, 0.16)
                    border.width: 3; border.color: M3.Md.primary
                    Behavior on x { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.OutCubic } }
                    Behavior on y { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.OutCubic } }
                    Rectangle {
                        anchors { left: parent.left; top: parent.top; margins: 8 }
                        width: al.implicitWidth + 20; height: 28; radius: 14; color: M3.Md.primary
                        Row {
                            id: al; anchors.centerIn: parent; spacing: 4
                            M3.Icon { name: "stylus"; size: 16; filled: true; color: M3.Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                            M3.Txt { role: "labelMedium"; color: M3.Md.primaryInk; text: Lang.t("Pen area"); anchors.verticalCenter: parent.verticalCenter }
                        }
                    }
                }
            }
            M3.Segmented {
                anchors.horizontalCenter: parent.horizontalCenter
                y: map.y + map.height + 20
                enabled: Compositor.supported
                options: page.screens.map(s => ({ id: s.name, label: s.model })).concat([{ id: "", label: Lang.t("All") }])
                value: Config.tabletScreen
                onPicked: id => page.pickScreen(id)
            }
            M3.Txt {
                x: 24; y: map.y + map.height + 80; width: parent.width - 48
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap
                role: "bodySmall"; color: M3.Md.surfaceVariantInk
                text: Compositor.supported
                    ? Lang.t("Click a screen. OpenTabletDriver hands on the whole area, %1 puts it on that screen.", Compositor.name === "niri" ? "Niri" : "Hyprland")
                    : Lang.t("Needs Hyprland or Niri.")
            }
        }
        M3.ListGroup {
            visible: !!Config.tabletScreen && page.screens.length > 1
            Layout.fillWidth: true
            M3.ListItem {
                icon: "toolbar"; accent: 3; lobes: 4
                headline: Lang.t("Bar on the pen screen")
                supporting: Lang.t("Without the bar the whole pen display is for drawing.")
                toggle: true; checked: !Config.barHidden.includes(Config.tabletScreen)
                onClicked: Config.barHidden = checked ? Config.barHidden.concat([Config.tabletScreen]) : Config.barHidden.filter(n => n !== Config.tabletScreen)
            }
            M3.ListItem {
                visible: !!page.tab && Compositor.supported && (page.mode === "absolute" || page.mode === "artist") && !!Tablet.destination(page.mode)
                icon: "center_focus_strong"; accent: 5; lobes: 8
                headline: Lang.t("Pen alignment")
                supporting: Tablet.aligned(page.tname, page.mode) ? Lang.t("Display mapping matches this mode. Check the corners with your pen.")
                    : Lang.t("Align replaces the custom display mapping. Your drawing area and buttons stay the same.")
                trailing: Component {
                    M3.Button { variant: "tonal"; text: Lang.t("Align pen"); enabled: !Tablet.busy && !Tablet.scanning; onClicked: Tablet.align(page.tname) }
                }
            }
        }
    }

    // ---- pressure, and trying it ----
    GridLayout {
        Layout.fillWidth: true
        columns: page.width >= 1000 ? 2 : 1
        columnSpacing: 16; rowSpacing: 16
        M3.Card {
            visible: !!page.tab
            Layout.fillWidth: true; Layout.preferredWidth: 1
            implicitHeight: 400
            variant: "low"
            Column {
                x: 24; y: 20; width: parent.width - 48
                spacing: 14
                M3.Txt { role: "titleLarge"; text: Lang.t("Pressure") }
                M3.Segmented {
                    width: parent.width; fill: true
                    options: [{ id: "artist", label: Lang.t("Drawing") }, { id: "absolute", label: Lang.t("Mouse") }, { id: "relative", label: Lang.t("Touchpad") }]
                        .filter(o => (o.id === "relative" ? Tablet.relativeMode : o.id === "artist" ? Tablet.artistMode : Tablet.absoluteMode).length > 0)
                    value: page.mode
                    onPicked: id => Tablet.setMode(page.tname, id)
                }
                // How the pressure arrives: nothing below the threshold, then rising.
                Canvas {
                    id: curveView
                    width: parent.width; height: 170
                    property real th: page.tname ? Tablet.tipThreshold(page.tname) / 100 : 0
                    property bool flat: page.mode !== "artist"
                    property color lineColor: M3.Md.primary
                    property color grid: M3.Md.outlineVariant
                    onThChanged: requestPaint(); onFlatChanged: requestPaint(); onLineColorChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        const W = width, H = height
                        c.strokeStyle = grid; c.lineWidth = 1
                        for (let i = 1; i < 4; i++) { c.beginPath(); c.moveTo(W * i / 4, 0); c.lineTo(W * i / 4, H); c.stroke(); c.beginPath(); c.moveTo(0, H * i / 4); c.lineTo(W, H * i / 4); c.stroke() }
                        const f = x => flat ? (x > th ? 1 : 0) : Math.max(0, (x - th) / (1 - th))
                        c.beginPath(); c.moveTo(0, H)
                        for (let i = 0; i <= 80; i++) { const x = i / 80; c.lineTo(x * W, H - f(x) * H) }
                        c.lineTo(W, H); c.closePath()
                        c.fillStyle = Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 0.18); c.fill()
                        c.beginPath()
                        for (let i = 0; i <= 80; i++) { const x = i / 80; c.lineTo(x * W, H - f(x) * H) }
                        c.strokeStyle = lineColor; c.lineWidth = 4; c.lineCap = "round"; c.stroke()
                    }
                    M3.Txt { anchors { left: parent.left; bottom: parent.bottom; margins: 6 } role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("light") }
                    M3.Txt { anchors { right: parent.right; bottom: parent.bottom; margins: 6 } role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("pressed hard") }
                }
                Row {
                    visible: page.mode !== "relative"
                    spacing: 12
                    M3.Txt { role: "labelLarge"; text: Lang.t("Draws from"); anchors.verticalCenter: parent.verticalCenter; width: 120 }
                    M3.Slider {
                        width: parent.parent.width - 132; anchors.verticalCenter: parent.verticalCenter
                        trackHeight: 32
                        value: page.tname ? Tablet.tipThreshold(page.tname) / 30 : 0
                        labelOf: v => Math.round(v * 30) + " %"
                        onMoved: v => Tablet.setTipThreshold(page.tname, Math.round(v * 30))
                    }
                }
                Row {
                    visible: page.mode === "relative"
                    spacing: 12
                    M3.Txt { role: "labelLarge"; text: Lang.t("Pointer speed"); anchors.verticalCenter: parent.verticalCenter; width: 120 }
                    M3.Slider {
                        width: parent.parent.width - 132; anchors.verticalCenter: parent.verticalCenter
                        trackHeight: 32
                        value: page.tname ? (Tablet.speed(page.tname) - 1) / 49 : 0
                        labelOf: v => String(Math.round(1 + v * 49))
                        onMoved: v => Tablet.setSpeed(page.tname, Math.round(1 + v * 49))
                    }
                }
            }
        }
        // Try it: a real pen gives real pressure here.
        M3.Card {
            Layout.fillWidth: true; Layout.preferredWidth: 1
            implicitHeight: 400
            variant: "low"
            M3.Txt { x: 24; y: 20; role: "titleLarge"; text: Lang.t("Try it") }
            M3.Txt {
                x: 24; y: 52; width: parent.width - 48; wrapMode: Text.Wrap
                role: "bodySmall"; color: M3.Md.surfaceVariantInk
                text: Lang.t("Lines get thicker the harder you press. If it says mouse, apps get no pressure: switch the mode to drawing.")
            }
            PenTest { x: 16; y: 100; width: parent.width - 32; height: parent.height - 116 }
        }
    }

    // ---- buttons ----
    GridLayout {
        visible: !!page.tab
        Layout.fillWidth: true
        columns: page.width >= 1000 ? 2 : 1
        columnSpacing: 16; rowSpacing: 16

        M3.Card {
            id: penCard
            visible: page.tname && Tablet.buttonCount(page.tname) > 0
            Layout.fillWidth: true; Layout.preferredWidth: 1
            implicitHeight: 440
            variant: "low"
            readonly property int count: page.tname ? Math.min(2, Tablet.buttonCount(page.tname)) : 0
            property int editing: 1      // which button's row is being set (1 = upper)
            // y (in the card) of the upper button, the lower button and the nib
            readonly property var anchorsY: [pen.y + 194, pen.y + 148, pen.y + pen.height - 4]
            readonly property var rowsY: [262, 120, 372]
            M3.Txt { x: 24; y: 20; role: "titleLarge"; text: Lang.t("Pen") }
            M3.Txt { x: 24; y: 52; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("Click a button on the pen or a row.") }

            // Lines from each part of the pen to its row.
            Canvas {
                id: wires
                anchors.fill: parent
                property int e: penCard.editing
                property color on: M3.Md.primary
                property color off: M3.Md.outlineVariant
                onEChanged: requestPaint(); onOnChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    c.lineWidth = 2; c.lineCap = "round"; c.lineJoin = "round"
                    const x0 = pen.x + pen.width / 2 + 20, x1 = 150, xr = 168
                    for (let i = 0; i < 3; i++) {
                        if (i < 2 && i >= penCard.count) continue
                        const y0 = penCard.anchorsY[i], y1 = penCard.rowsY[i] + 10
                        c.strokeStyle = (i < 2 && penCard.editing === i) ? on : off
                        c.beginPath(); c.moveTo(x0, y0); c.lineTo(x1 - 12, y0)
                        c.quadraticCurveTo(x1, y0, x1, y0 + Math.sign(y1 - y0) * Math.min(12, Math.abs(y1 - y0) / 2))
                        c.lineTo(x1, y1 - Math.sign(y1 - y0) * Math.min(12, Math.abs(y1 - y0) / 2))
                        c.quadraticCurveTo(x1, y1, x1 + 12, y1); c.lineTo(xr, y1); c.stroke()
                        c.fillStyle = c.strokeStyle; c.beginPath(); c.arc(x0, y0, 4, 0, Math.PI * 2); c.fill()
                    }
                }
            }
            // The pen: one rounded body, its buttons, a cone with the nib.
            Item {
                id: pen
                x: 52; y: 84; width: 36; height: 320
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 30; height: 276; radius: 15
                    color: M3.Md.surfaceContainerHighest
                }
                Repeater {
                    model: penCard.count
                    Rectangle {
                        required property int index            // 0 = upper on the drawing
                        readonly property int btn: 1 - index
                        readonly property bool on: penCard.editing === btn
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 130 + index * 46; width: 12; height: 36; radius: 6
                        color: on ? M3.Md.primary : M3.Md.outline
                        Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                        MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: penCard.editing = parent.btn }
                    }
                }
                Canvas {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 270; width: 30; height: 50
                    property color body: M3.Md.surfaceContainerHighest
                    property color nib: M3.Md.primary
                    onBodyChanged: requestPaint(); onNibChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        c.fillStyle = body
                        c.beginPath(); c.moveTo(0, 0); c.lineTo(30, 0); c.lineTo(19, 38); c.lineTo(11, 38); c.closePath(); c.fill()
                        c.fillStyle = nib
                        c.beginPath(); c.moveTo(11, 38); c.lineTo(19, 38); c.lineTo(15, 50); c.closePath(); c.fill()
                    }
                }
            }
            // Rows: the buttons (OTD counts the lower one first) and the tip.
            Repeater {
                model: [{ i: 1, t: Lang.t("Upper pen button") }, { i: 0, t: Lang.t("Lower pen button") }].filter(r => r.i < penCard.count)
                Column {
                    id: brow
                    required property var modelData
                    readonly property string kind: Tablet.buttonKind(page.tname, modelData.i)
                    x: 176; y: penCard.rowsY[modelData.i]; width: penCard.width - 200
                    spacing: 6
                    M3.Txt { role: "labelLarge"; text: brow.modelData.t; color: penCard.editing === brow.modelData.i ? M3.Md.primary : M3.Md.surfaceVariantInk }
                    Flow {
                        width: parent.width; spacing: 6
                        Repeater {
                            model: Tablet.clickChoices.concat([{ value: "eraser", label: Lang.t("Eraser") }, Tablet.keyChoices[0]], Tablet.noChoice)
                            M3.Chip {
                                required property var modelData
                                text: modelData.label
                                selected: brow.kind === modelData.value
                                onClicked: { penCard.editing = brow.modelData.i; if (brow.kind !== modelData.value) Tablet.setButton(page.tname, brow.modelData.i, modelData.value) }
                            }
                        }
                    }
                }
            }
            Column {
                x: 176; y: penCard.rowsY[2] - 2
                M3.Txt { role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("Tip") }
                M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk
                    text: page.mode === "artist" ? Lang.t("draws, with pressure · from %1 %", Tablet.tipThreshold(page.tname)) : Lang.t("clicks") }
            }
        }

        // The tablet's own keys beside the drawing area.
        M3.Card {
            id: keyCard
            visible: page.keyCount > 0
            Layout.fillWidth: true; Layout.preferredWidth: 1
            implicitHeight: 440
            variant: "low"
            property int picked: 0
            M3.Txt { x: 24; y: 20; role: "titleLarge"; text: Lang.t("Express keys") }
            Rectangle {   // the device: keys left, surface right
                id: dev
                x: 24; y: 64; width: parent.width - 48; height: 280
                radius: M3.Md.cornerXL; color: "#1b1b1f"
                Column {
                    x: 12; anchors.verticalCenter: parent.verticalCenter
                    spacing: 5
                    Repeater {
                        model: page.keyCount
                        Rectangle {
                            id: kcap
                            required property int index
                            readonly property string act: page.labelOf(Tablet.keyKind(page.tname, index))
                            readonly property bool on: keyCard.picked === index
                            width: 150; height: Math.min(36, (dev.height - 24 - 5 * (page.keyCount - 1)) / page.keyCount)
                            radius: height / 2
                            color: act ? M3.Md.accent(index % 6) : "#2a2a30"
                            border.width: on ? 2 : 0; border.color: "white"
                            Row {
                                x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                Rectangle {
                                    width: kcap.height - 6; height: width; radius: width / 2; color: Qt.rgba(0, 0, 0, 0.25)
                                    M3.Txt { anchors.centerIn: parent; role: "labelSmall"; font.pixelSize: 10; text: kcap.index + 1; color: "white" }
                                }
                                M3.Txt { anchors.verticalCenter: parent.verticalCenter; width: 104; elide: Text.ElideRight; role: "labelSmall"
                                    text: kcap.act || Lang.t("free"); color: kcap.act ? M3.Md.accentInk(kcap.index % 6) : "#8a8a90" }
                            }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: keyCard.picked = kcap.index }
                        }
                    }
                }
                Rectangle {
                    x: 176; y: 12; width: parent.width - 188; height: parent.height - 24
                    radius: M3.Md.cornerM; color: "#0c0c0e"
                    M3.Txt { anchors.centerIn: parent; role: "labelLarge"; color: "#6a6a70"; text: page.penScreen ? page.penScreen.model : page.tname }
                }
            }
            Row {
                x: 24; y: 364; spacing: 8
                M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: Lang.t("Key %1", keyCard.picked + 1) }
                Dropdown {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(260, keyCard.width - 140)
                    readonly property string kind: Tablet.keyKind(page.tname, keyCard.picked)
                    readonly property var choices: Tablet.keyChoicesFor(page.tname)
                    value: kind
                    options: choices.some(c => c.value === kind) ? choices : choices.concat([{ value: kind, label: Lang.t("Something else") }])
                    onPicked: v => { if (v !== kind) Tablet.setKey(page.tname, keyCard.picked, v) }
                }
            }
        }
    }

    M3.ListGroup {
        visible: Tablet.running
        Layout.fillWidth: true
        title: Lang.t("More")
        M3.ListItem {
            visible: !!page.tab
            icon: "swap_horiz"; accent: 2; lobes: 5
            headline: Lang.t("Left-handed")
            supporting: Lang.t("Turns the tablet around, so its buttons are on the right.")
            toggle: true; checked: page.tname ? Tablet.leftHanded(page.tname) : false
            onClicked: Tablet.setLeftHanded(page.tname, !checked)
        }
        M3.ListItem {
            visible: !!page.tab && page.mode !== "relative" && Tablet.fullSize(page.tname) !== null
            icon: "aspect_ratio"; accent: 1; lobes: 8
            headline: Lang.t("Drawing area")
            supporting: Lang.t("Shaped like the screen keeps circles round; the whole surface uses every bit of the tablet.")
            trailing: Component {
                M3.Segmented {
                    value: Tablet.areaKind(page.tname)
                    options: [{ id: "screen", label: Lang.t("Like the screen") }, { id: "whole", label: Lang.t("Whole surface") }]
                    onPicked: id => Tablet.setArea(page.tname, id)
                }
            }
        }
        M3.ListItem {
            visible: Tablet.hasGui
            icon: "open_in_new"; accent: 3; lobes: 6
            headline: Lang.t("Open OpenTabletDriver")
            supporting: Lang.t("For filters and fine settings")
            chevron: true
            onClicked: Tablet.openApp()
        }
        M3.ListItem {
            icon: "restart_alt"; accent: 0; lobes: 4
            headline: Lang.t("Restart the driver")
            supporting: Lang.t("Helps when the pen stops reacting.")
            onClicked: Tablet.restartDaemon()
        }
    }
}
