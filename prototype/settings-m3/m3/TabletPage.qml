import Quickshell
import QtQuick
import qs.widgets

// Zeichentablett (OpenTabletDriver). Read from this machine: a Gaomon
// PD1561 pen display on PD156 (DP-2), Artist mode, two pen buttons
// (middle and right click), ten express keys not set yet. In Artist mode
// OTD hands the whole range to the compositor and Hyprland puts the pen on
// one screen (input:tablet:output, Config.tabletScreen) – that screen is
// what the map shows. A warning only when no screen is set (pen spans all).
// Prototype: nothing is sent to OTD or the compositor.
Scroller {
    id: page
    maxWidth: 1400
    readonly property bool wide: bodyWidth >= 1000

    // ---- where the pen reaches ----
    readonly property var screens: Quickshell.screens.map(s => ({ name: s.name, model: s.model || s.name, x: s.x, y: s.y, w: s.width, h: s.height }))
    readonly property var bounds: {
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        for (const s of screens) { x0 = Math.min(x0, s.x); y0 = Math.min(y0, s.y); x1 = Math.max(x1, s.x + s.w); y1 = Math.max(y1, s.y + s.h) }
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }
    property string target: "DP-2"         // Config.tabletScreen, as set here now
    readonly property string penScreen: "DP-2"
    readonly property var area: target === "all" ? bounds : (screens.find(s => s.name === target) || bounds)
    property int rotation: 0

    // ---- pressure ----
    property string curve: "normal"         // soft | normal | hard
    readonly property real gamma: ({ soft: 0.55, normal: 1, hard: 1.8 })[curve]
    property real threshold: 0.01

    // ---- buttons ----
    property var penButtons: ["Mittelklick", "Rechtsklick"]
    property var keys: Array(10).fill("")
    readonly property var preset: ["Rückgängig", "Wiederholen", "Radierer", "Pinsel +", "Pinsel −", "Verschieben", "Zoom +", "Zoom −", "Pipette", "Speichern"]

    Column {
        width: parent.width
        spacing: 28

        Hero {
            width: parent.width
            icon: "stylus"; label: "Gaomon PD1561"
            big: "Stiftdisplay an PD156"
            text: "OpenTabletDriver läuft. Modus „Künstler“: mit Druck, so wie Zeichenprogramme ihn erwarten."
            sideWidth: 0.42; slotHeight: 150
            Row {
                anchors.centerIn: parent
                spacing: 10
                Repeater {
                    model: [{ i: "check_circle", t: "Treiber", s: "läuft" }, { i: "brush", t: "Künstler", s: "mit Druck" }, { i: "keyboard", t: "10 Tasten", s: "noch frei" }]
                    Rectangle {
                        required property var modelData
                        width: 128; height: 128; radius: Md.cornerXL
                        color: Md.alpha(Md.primaryContainerInk, 0.10)
                        Column { anchors.centerIn: parent; spacing: 6
                            Icon { anchors.horizontalCenter: parent.horizontalCenter; name: parent.parent.modelData.i; size: 30; filled: true; color: Md.primaryContainerInk }
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleSmall"; text: parent.parent.modelData.t; color: Md.primaryContainerInk }
                            Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelSmall"; text: parent.parent.modelData.s; color: Md.primaryContainerInk; opacity: 0.8 } }
                    }
                }
            }
        }

        // ---- the fix first ----
        Rectangle {
            visible: page.target === "all"
            width: parent.width; height: 92
            radius: Md.cornerXL
            color: Md.tertiaryContainer
            Row {
                x: 16; anchors.verticalCenter: parent.verticalCenter
                spacing: 14
                Blob { size: 56; lobes: 9; fill: Md.tertiary; anchors.verticalCenter: parent.verticalCenter
                    Icon { anchors.centerIn: parent; name: "screen_share"; filled: true; color: Md.tertiaryInk } }
                Column { anchors.verticalCenter: parent.verticalCenter
                    Txt { role: "titleMedium"; color: Md.tertiaryContainerInk; text: "Der Stift reicht über alle Bildschirme" }
                    Txt { role: "bodyMedium"; color: Md.tertiaryContainerInk; text: "Auf einem Stiftdisplay soll der Strich genau unter der Spitze liegen – also nur auf PD156." } }
            }
            Button { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } variant: "filled"; icon: "ads_click"; text: "Auf PD156 legen"
                onClicked: page.target = page.penScreen }
        }

        // ---- area ----
        Column {
            width: parent.width
            spacing: 8
            Section { title: "Wohin der Stift reicht" }
            Rectangle {
                width: parent.width; height: map.height + 140
                radius: Md.cornerXL; color: Md.surfaceContainer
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
                            readonly property bool pen: modelData.name === page.penScreen
                            x: (modelData.x - page.bounds.x) * map.k + 4; y: (modelData.y - page.bounds.y) * map.k + 4
                            width: modelData.w * map.k - 8; height: modelData.h * map.k - 8
                            radius: Md.cornerM
                            color: Md.surfaceContainerHighest
                            Column { anchors.centerIn: parent; spacing: 4
                                Icon { anchors.horizontalCenter: parent.horizontalCenter; name: parent.parent.pen ? "draw" : "desktop_windows"; size: 28; color: Md.surfaceVariantInk }
                                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "titleSmall"; text: parent.parent.modelData.model }
                                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelSmall"; color: Md.surfaceVariantInk
                                    text: parent.parent.modelData.w + " × " + parent.parent.modelData.h + (parent.parent.pen ? " · das Stiftdisplay" : "") } }
                            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.target = parent.modelData.name }
                        }
                    }
                    Rectangle {   // the pen area
                        x: (page.area.x - page.bounds.x) * map.k; y: (page.area.y - page.bounds.y) * map.k
                        width: page.area.w * map.k; height: page.area.h * map.k
                        radius: Md.cornerL
                        color: Md.alpha(Md.primary, 0.16)
                        border.width: 3; border.color: Md.primary
                        Behavior on x { NumberAnimation { duration: Md.medium4; easing.type: Easing.OutCubic } }
                        Behavior on y { NumberAnimation { duration: Md.medium4; easing.type: Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: Md.medium4; easing.type: Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: Md.medium4; easing.type: Easing.OutCubic } }
                        Rectangle { anchors { left: parent.left; top: parent.top; margins: 8 } width: al.implicitWidth + 20; height: 28; radius: 14; color: Md.primary
                            Row { id: al; anchors.centerIn: parent; spacing: 4
                                Icon { name: "stylus"; size: 16; filled: true; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                                Txt { role: "labelMedium"; color: Md.primaryInk; text: "Stiftbereich"; anchors.verticalCenter: parent.verticalCenter } } }
                    }
                }
                Row {
                    anchors.horizontalCenter: parent.horizontalCenter; y: map.y + map.height + 20
                    spacing: 16
                    Segmented {
                        anchors.verticalCenter: parent.verticalCenter
                        options: page.screens.map(s => ({ id: s.name, label: s.model })).concat([{ id: "all", label: "Alle" }])
                        value: page.target; onPicked: id => page.target = id
                    }
                    Segmented {
                        anchors.verticalCenter: parent.verticalCenter
                        options: [{ id: 0, label: "0°" }, { id: 90, label: "90°" }, { id: 180, label: "180°" }, { id: 270, label: "270°" }]
                        value: page.rotation; onPicked: id => page.rotation = id
                    }
                }
                Txt { x: 24; y: map.y + map.height + 80; width: parent.width - 48; horizontalAlignment: Text.AlignHCenter; role: "bodySmall"; color: Md.surfaceVariantInk; wrapMode: Text.WordWrap
                    text: "Klick einen Bildschirm an. OpenTabletDriver gibt den ganzen Bereich weiter, Hyprland legt ihn auf diesen Bildschirm. 180° ist für Linkshänder." }
            }
        }

        // ---- pressure ----
        Grid {
            id: pr
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 16; rowSpacing: 16
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width
            Card {
                width: pr.colW; height: 400
                variant: "low"
                Column {
                    x: 24; y: 20; width: parent.width - 48
                    spacing: 14
                    Txt { role: "titleLarge"; text: "Druck" }
                    Segmented { width: parent.width; fill: true
                        options: [{ id: "soft", label: "Weich" }, { id: "normal", label: "Normal" }, { id: "hard", label: "Fest" }]
                        value: page.curve; onPicked: id => page.curve = id }
                    Canvas {
                        id: curveView
                        width: parent.width; height: 170
                        property real g: page.gamma
                        property color lineColor: Md.primary
                        property color grid: Md.outlineVariant
                        onGChanged: requestPaint(); onLineColorChanged: requestPaint()
                        onPaint: {
                            const c = getContext("2d"); c.reset()
                            const W = width, H = height
                            c.strokeStyle = grid; c.lineWidth = 1
                            for (let i = 1; i < 4; i++) { c.beginPath(); c.moveTo(W * i / 4, 0); c.lineTo(W * i / 4, H); c.stroke(); c.beginPath(); c.moveTo(0, H * i / 4); c.lineTo(W, H * i / 4); c.stroke() }
                            c.beginPath(); c.moveTo(0, H)
                            for (let i = 0; i <= 60; i++) { const x = i / 60; c.lineTo(x * W, H - Math.pow(x, g) * H) }
                            c.lineTo(W, H); c.closePath()
                            c.fillStyle = Qt.rgba(lineColor.r, lineColor.g, lineColor.b, 0.18); c.fill()
                            c.beginPath()
                            for (let i = 0; i <= 60; i++) { const x = i / 60; c.lineTo(x * W, H - Math.pow(x, g) * H) }
                            c.strokeStyle = lineColor; c.lineWidth = 4; c.lineCap = "round"; c.stroke()
                        }
                        Txt { anchors { left: parent.left; bottom: parent.bottom; margins: 6 } role: "labelSmall"; color: Md.surfaceVariantInk; text: "leicht" }
                        Txt { anchors { right: parent.right; bottom: parent.bottom; margins: 6 } role: "labelSmall"; color: Md.surfaceVariantInk; text: "fest gedrückt" }
                    }
                    Row { spacing: 12
                        Txt { role: "labelLarge"; text: "Ab wann es zeichnet"; anchors.verticalCenter: parent.verticalCenter; width: 150 }
                        Slider { width: pr.colW - 48 - 162; anchors.verticalCenter: parent.verticalCenter; value: page.threshold * 10; labelOf: v => Math.round(v * 10) + " %"; onMoved: v => page.threshold = v / 10 } }
                }
            }
            // try it: a real pen gives real pressure here
            Card {
                width: pr.colW; height: 400
                variant: "low"
                Txt { x: 24; y: 20; role: "titleLarge"; text: "Probier's aus" }
                Txt { x: 24; y: 52; width: parent.width - 48; role: "bodySmall"; color: Md.surfaceVariantInk; wrapMode: Text.WordWrap
                    text: "Mit dem Stift auf PD156 hier zeichnen: die Linie folgt deinem Druck und der Kurve links." }
                Rectangle {
                    id: pad
                    x: 16; y: 96; width: parent.width - 32; height: parent.height - 112
                    radius: Md.cornerL
                    color: Md.surfaceContainerLowest
                    layer.enabled: true; layer.effect: RoundMask { radius: Md.cornerL }
                    property var strokes: []
                    property var cur: []
                    Canvas {
                        id: ink
                        anchors.fill: parent
                        property color c: Md.primary
                        onPaint: {
                            const g = getContext("2d"); g.reset()
                            g.fillStyle = c
                            const all = pad.strokes.concat([pad.cur])
                            for (const s of all) for (const p of s) {
                                const r = 1 + 9 * Math.pow(Math.max(0, p.p - page.threshold), page.gamma)
                                g.beginPath(); g.arc(p.x, p.y, r, 0, Math.PI * 2); g.fill()
                            }
                        }
                        // a sample stroke so the effect of the curve shows without a pen
                        Component.onCompleted: {
                            const s = []
                            for (let i = 0; i <= 120; i++) { const t = i / 120; s.push({ x: 30 + t * (pad.width - 60), y: pad.height / 2 + Math.sin(t * Math.PI * 2) * pad.height * 0.22, p: Math.sin(t * Math.PI) }) }
                            pad.strokes = [s]; requestPaint()
                        }
                    }
                    Connections { target: page; function onGammaChanged() { ink.requestPaint() } function onThresholdChanged() { ink.requestPaint() } }
                    PointHandler {
                        id: ph
                        acceptedDevices: PointerDevice.Stylus | PointerDevice.Mouse
                        onActiveChanged: if (!active && pad.cur.length) { pad.strokes = pad.strokes.concat([pad.cur]); pad.cur = [] }
                        onPointChanged: if (active) {
                            const pr = point.device && point.device.type === PointerDevice.Stylus ? point.pressure : 0.6
                            pad.cur = pad.cur.concat([{ x: point.position.x, y: point.position.y, p: pr }]); ink.requestPaint()
                        }
                    }
                    IconButton { anchors { right: parent.right; top: parent.top; margins: 6 } icon: "delete_sweep"; tip: "Leeren"; onClicked: { pad.strokes = []; pad.cur = []; ink.requestPaint() } }
                }
            }
        }

        // ---- buttons ----
        Grid {
            id: bt
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 16; rowSpacing: 16
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width
            Card {
                id: penCard
                width: bt.colW; height: 440
                variant: "low"
                property int editing: 1      // which button's row is being set
                // y (in the card) of the top button, the bottom button and the nib
                readonly property var anchorsY: [pen.y + 194, pen.y + 148, pen.y + pen.height - 4]
                readonly property var rowsY: [262, 150, 372]
                Txt { x: 24; y: 20; role: "titleLarge"; text: "Stift" }
                Txt { x: 24; y: 52; role: "bodySmall"; color: Md.surfaceVariantInk; text: "Klick einen Knopf am Stift oder eine Zeile." }

                // lines from each part of the pen to its row
                Canvas {
                    id: wires
                    anchors.fill: parent
                    property int e: penCard.editing
                    property color on: Md.primary
                    property color off: Md.outlineVariant
                    onEChanged: requestPaint(); onOnChanged: requestPaint()
                    onPaint: {
                        const c = getContext("2d"); c.reset()
                        c.lineWidth = 2; c.lineCap = "round"; c.lineJoin = "round"
                        const x0 = pen.x + pen.width / 2 + 20, x1 = 150, xr = 168
                        for (let i = 0; i < 3; i++) {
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

                // the pen: one rounded body, two buttons, a cone with the nib
                Item {
                    id: pen
                    x: 52; y: 84; width: 36; height: 320
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 30; height: 276; radius: 15
                        color: Md.surfaceContainerHighest
                    }
                    Repeater {
                        model: 2
                        Rectangle {
                            required property int index           // 0 = top button
                            readonly property int btn: 1 - index
                            readonly property bool on: penCard.editing === btn
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 130 + index * 46; width: 12; height: 36; radius: 6
                            color: on ? Md.primary : Md.outline
                            Behavior on color { ColorAnimation { duration: Md.short4 } }
                            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: penCard.editing = parent.btn }
                        }
                    }
                    Canvas {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: 270; width: 30; height: 50
                        property color body: Md.surfaceContainerHighest
                        property color nib: Md.primary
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

                // rows: the two buttons and the tip
                Repeater {
                    model: [{ i: 1, t: "Oberer Knopf" }, { i: 0, t: "Unterer Knopf" }]
                    Column {
                        required property var modelData
                        x: 176; y: penCard.rowsY[modelData.i]; width: penCard.width - 200
                        spacing: 6
                        Txt { role: "labelLarge"; text: modelData.t; color: penCard.editing === modelData.i ? Md.primary : Md.surfaceVariantInk }
                        Flow { width: parent.width; spacing: 6
                            Repeater { model: ["Rechtsklick", "Mittelklick", "Radierer", "Rückgängig", "Nichts"]
                                Chip { required property string modelData; text: modelData
                                    selected: page.penButtons[parent.parent.modelData.i] === modelData
                                    onClicked: { const i = parent.parent.modelData.i; const b = page.penButtons.slice(); b[i] = modelData; page.penButtons = b; penCard.editing = i } } } }
                    }
                }
                Column {
                    x: 176; y: penCard.rowsY[2] - 2
                    Txt { role: "labelLarge"; color: Md.surfaceVariantInk; text: "Spitze" }
                    Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: "zeichnet, mit Druck · ab " + Math.round(page.threshold * 100) + " %" }
                }
            }
            // the ten express keys beside the screen
            Card {
                width: bt.colW; height: 440
                variant: "low"
                Txt { x: 24; y: 20; role: "titleLarge"; text: "Express-Tasten" }
                Rectangle {   // the device: keys left, screen right
                    id: dev
                    x: 24; y: 64; width: parent.width - 48; height: 280
                    radius: Md.cornerXL; color: "#1b1b1f"
                    Column {
                        x: 12; anchors.verticalCenter: parent.verticalCenter
                        spacing: 5
                        Repeater {
                            model: 10
                            Rectangle {
                                required property int index
                                readonly property string act: page.keys[index]
                                width: 150; height: (dev.height - 24 - 45) / 10
                                radius: height / 2
                                color: act ? Md.accent(index % 6) : "#2a2a30"
                                Row { x: 6; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                                    Rectangle { width: parent.parent.height - 6; height: width; radius: width / 2; color: Md.alpha("#000000", 0.25)
                                        Txt { anchors.centerIn: parent; role: "labelSmall"; font.pixelSize: 10; text: index + 1; color: "white" } }
                                    Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelSmall"; text: parent.parent.act || "frei"
                                        color: parent.parent.act ? Md.accentInk(index % 6) : "#8a8a90" } }
                            }
                        }
                    }
                    Rectangle {
                        x: 176; y: 12; width: parent.width - 188; height: parent.height - 24
                        radius: Md.cornerM; color: "#0c0c0e"
                        Txt { anchors.centerIn: parent; role: "labelLarge"; color: "#6a6a70"; text: "PD156" }
                    }
                }
                Row {
                    x: 24; y: 372; spacing: 8
                    Button { variant: page.keys[0] ? "tonal" : "filled"; icon: "auto_fix_high"; text: "Zum Zeichnen belegen"; onClicked: page.keys = page.preset.slice() }
                    Button { variant: "text"; text: "Alle frei"; onClicked: page.keys = Array(10).fill("") }
                }
            }
        }

        ListGroup {
            width: parent.width
            title: "Mehr"
            ListItem { icon: "swap_horiz"; accent: 2; lobes: 5; headline: "Linkshänder"; supporting: "Dreht das Tablett um 180°, die Tasten sind dann rechts"; toggle: true; checked: page.rotation === 180; onClicked: page.rotation = page.rotation === 180 ? 0 : 180 }
            ListItem { icon: "apps"; accent: 4; lobes: 8; headline: "Tasten pro App"; supporting: "Andere Belegung, sobald ein Zeichenprogramm vorne ist"; toggle: true; checked: false }
            ListItem { icon: "mouse"; accent: 0; lobes: 4; headline: "Modus"; supporting: "Künstler zeichnet mit Druck; Absolut und Relativ sind wie eine Maus"; value: "Künstler"; chevron: true }
            ListItem { icon: "open_in_new"; accent: 3; lobes: 6; headline: "OpenTabletDriver öffnen"; supporting: "Für Filter und Feineinstellungen"; chevron: true }
        }
    }
}
