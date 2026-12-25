import QtQuick
import QtQuick.Shapes
import qs.core

// The logo intro (showcase/quellen/intro.html), played by the welcome
// screen. Drawn at 1920 x 1200; scale it from outside.
//
// Everything is a pure function of `t` (seconds), with the CSS curves of the
// original, so any moment can be shown and grabbed exactly. `settle` (0..1)
// is the welcome screen's ending instead of the fade to black: the lockup
// shrinks into the top and the shapes step back.
Item {
    id: s
    width: 1920; height: 1200
    property real t: 0
    property real settle: 0
    property string version: Shell.version
    property string codename: Shell.codename
    property string tagline: Lang.t("A desktop for Hyprland and Niri")
    property bool showLockup: true      // false: only the void and the shapes (login)
    property bool showGhost: true

    // ---- motion: the page's cubic-bezier curves, solved in JS ----
    function bezier(x1, y1, x2, y2) {
        const bx = u => 3 * x1 * u * (1 - u) * (1 - u) + 3 * x2 * u * u * (1 - u) + u * u * u
        const by = u => 3 * y1 * u * (1 - u) * (1 - u) + 3 * y2 * u * u * (1 - u) + u * u * u
        return x => {
            if (x <= 0) return 0
            if (x >= 1) return 1
            let lo = 0, hi = 1, u = x
            for (let i = 0; i < 30; i++) { u = (lo + hi) / 2; if (bx(u) < x) lo = u; else hi = u }
            return by(u)
        }
    }
    readonly property var spring: bezier(.34, 1.56, .64, 1)
    readonly property var out: bezier(.2, .8, .2, 1)
    readonly property var gentle: bezier(.65, 0, .35, 1)   // not `smooth`, which is Item's own
    readonly property var soft: bezier(.25, 1.25, .4, 1)
    readonly property var easeOut: bezier(0, 0, .58, 1)
    // raw progress of a step: 0 before `delay`, 1 after `delay + dur`
    function raw(delay, dur) { return Math.max(0, Math.min(1, (t - delay) / dur)) }
    function ease(curve, delay, dur) { return curve(raw(delay, dur)) }

    readonly property color violet: "#8e6bff"
    readonly property color lilac: "#c3b1ff"
    readonly property color voidColour: "#08070c"
    readonly property color ink: "#ece6f6"
    readonly property color softInk: "#b8b0c8"

    // The showcase used Roboto Flex (wdth 62); Qt cannot read its woff2, so
    // Noto Sans ExtraCondensed (wdth 62.5) stands in until a TTF ships.
    readonly property string face: "Noto Sans"

    // ---- background: the void, a violet glow, a faint grid ----
    Rectangle {
        anchors.fill: parent
        color: s.voidColour
        opacity: s.ease(s.easeOut, 0, .6)
        Canvas {   // violet glow from the right, a hint of teal top left
            anchors.fill: parent
            onPaint: {
                const g = getContext("2d"); g.reset()
                function blob(cx, cy, rx, ry, col) {
                    g.save(); g.translate(cx, cy); g.scale(rx / ry, 1)
                    const gr = g.createRadialGradient(0, 0, 0, 0, 0, ry)
                    gr.addColorStop(0, col); gr.addColorStop(1, "rgba(0,0,0,0)")
                    g.fillStyle = gr; g.fillRect(-ry, -ry, 2 * ry, 2 * ry); g.restore()
                }
                blob(width, height * .6, width * .7 * .6, height * .9 * .6, "rgba(142,107,255,0.26)")
                blob(0, 0, width * .4 * .7, height * .5 * .7, "rgba(94,211,220,0.08)")
            }
        }
        Canvas {   // 48 px grid, fading out at the edges
            anchors.fill: parent
            opacity: s.ease(s.easeOut, .2, 1) * (1 - .6 * s.settle)
            onPaint: {
                const g = getContext("2d"); g.reset()
                g.strokeStyle = "rgba(255,255,255,0.035)"; g.lineWidth = 1
                for (let x = .5; x < width; x += 48) { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, height); g.stroke() }
                for (let y = .5; y < height; y += 48) { g.beginPath(); g.moveTo(0, y); g.lineTo(width, y); g.stroke() }
            }
        }
    }

    // ---- the shape field: same seed and rules as scene.js ----
    readonly property var field: {
        let seed = 11
        const r = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296 }
        const cols = [s.violet, s.lilac, "#e8a0bf", "#5ed3dc", "#f2c46d"]
        // cookie9 cookie4 clover sunny cookie6 gem circle burst diamond
        const shapes = [{ l: 9, d: .07 }, { l: 4, d: .1 }, { l: 4, d: .2 }, { l: 8, d: .045 }, { l: 6, d: .07 },
                        { l: 5, d: .06 }, { l: 0, d: 0 }, { l: 12, d: .1 }, { l: -1, d: 0 }]
        const out = [], w = 1920, h = 1200, pitch = 80
        for (let y = pitch / 2; y < h; y += pitch)
            for (let x = pitch / 2; x < w; x += pitch) {
                const u = x / w
                const p = Math.pow(u, 1.6) * .9
                if (r() > p) continue
                const sz = 14 + 32 * (.35 + .65 * u) * r()
                const c = cols[Math.floor(r() * cols.length)]
                const sh = shapes[Math.floor(r() * shapes.length)]
                const o = .35 + .55 * r() * (.4 + .6 * u)
                const dx = x / w - .5, dy = y / h - .5
                const d = Math.min(1, Math.hypot(dx, dy) / 1.2)
                const rot = Math.floor(r() * 4) * 90 + 45
                r()
                out.push({ x, y, sz: Math.round(sz), c, sh, o, d, rot })
            }
        return out
    }
    Item {
        anchors.fill: parent
        x: -36 * Math.min(1, s.t / 6)
        opacity: 1 - .55 * s.settle
        Repeater {
            model: s.field
            Item {
                required property var modelData
                readonly property real p: s.ease(s.spring, .15 + modelData.d * 1.1, .7)
                x: modelData.x - modelData.sz / 2; y: modelData.y - modelData.sz / 2
                width: modelData.sz; height: modelData.sz
                scale: p
                rotation: modelData.rot * (1 - p)
                opacity: modelData.o * Math.min(1, Math.max(0, p))
                Blob { visible: modelData.sh.l >= 0; anchors.fill: parent; size: modelData.sz; lobes: modelData.sh.l; depth: modelData.sh.d; fill: modelData.c }
                Rectangle { visible: modelData.sh.l < 0; anchors.centerIn: parent; width: parent.width * .72; height: width; radius: width * .22; rotation: 45; color: modelData.c }
            }
        }
    }

    // ---- the ghost word at the bottom ----
    Text {
        visible: s.showGhost
        readonly property real p: s.ease(s.out, .4, 1.4)
        anchors.horizontalCenter: parent.horizontalCenter
        y: parent.height - 340 + 120 * (1 - p) + 60 * s.settle
        opacity: p * (1 - .5 * s.settle)
        text: "VOIDLINE"
        font.family: s.face; font.pixelSize: 420; font.weight: Font.Black
        font.styleName: "ExtraCondensed Black"
        color: "transparent"
        style: Text.Outline; styleColor: Qt.rgba(195 / 255, 177 / 255, 1, .1)
    }

    // ---- the lockup: logo + word, then version and line ----
    Item {
        id: stage
        visible: s.showLockup
        anchors.centerIn: parent
        width: lockup.width; height: lockup.height + 40 + sub.height
        // welcome: shrink into the top
        readonly property real k: 1 - .68 * s.settle
        scale: k
        anchors.verticalCenterOffset: -(parent.height / 2 - 150) * s.settle

        Canvas {   // the dark halo that keeps the word readable over the shapes
            anchors.centerIn: parent
            width: parent.width + 520; height: parent.height + 400
            opacity: 1 - s.settle
            onPaint: {
                const g = getContext("2d"); g.reset()
                const ry = height / 2
                g.translate(width / 2, height / 2); g.scale(width / height, 1)
                const gr = g.createRadialGradient(0, 0, 0, 0, 0, ry)
                gr.addColorStop(0, "rgba(8,7,12,0.9)"); gr.addColorStop(.45, "rgba(8,7,12,0.9)"); gr.addColorStop(1, "rgba(8,7,12,0)")
                g.fillStyle = gr; g.fillRect(-ry, -ry, 2 * ry, 2 * ry)
            }
            onWidthChanged: requestPaint()
        }

        Row {
            id: lockup
            spacing: 44
            // the logo starts centred alone and slides left as the word comes
            Item {
                id: logo
                width: 330; height: 330
                anchors.verticalCenter: parent.verticalCenter
                readonly property real slide: s.ease(s.gentle, 2.5, 1.1)
                transform: Translate { x: (word.implicitWidth + 44) / 2 * (1 - logo.slide) }
                readonly property real u: width / 1024

                // orbit: one ellipse, tilted; the back half under the planet,
                // the front half over it (the planet picture has the gap cut)
                readonly property real draw: s.ease(s.gentle, .75, 1.6)
                component Orbit: Shape {
                    property real sweep
                    anchors.fill: parent
                    rotation: -22
                    preferredRendererType: Shape.CurveRenderer
                    visible: sweep > 0.5
                    ShapePath {
                        strokeColor: "#E6DDFF"; strokeWidth: 40 * logo.u
                        fillColor: "transparent"; capStyle: ShapePath.FlatCap
                        PathAngleArc { centerX: 512 * logo.u; centerY: 512 * logo.u; radiusX: 452 * logo.u; radiusY: 136 * logo.u; startAngle: 0; sweepAngle: sweep }
                    }
                }
                Orbit { sweep: 360 * logo.draw }
                Image {   // the planet: grows, turning, with a soft spring
                    readonly property real p: s.ease(s.soft, .3, 1.5)
                    anchors.fill: parent
                    source: "intro/logo-planet.png"
                    sourceSize: Qt.size(660, 660)
                    smooth: true; mipmap: true
                    scale: Math.max(0, p)
                    rotation: -30 * (1 - p)
                    opacity: Math.min(1, s.raw(.3, 1.5) / .3)
                }
                Orbit { sweep: Math.min(180, 360 * logo.draw) }
                Image {   // the moon: arrives last, from behind
                    id: moon
                    readonly property real p: s.ease(s.soft, 1.85, .9)
                    anchors.fill: parent
                    source: "intro/logo-moon.png"
                    sourceSize: Qt.size(660, 660)
                    smooth: true; mipmap: true
                    // turn around the moon itself (it sits at ~ (934, 357) of 1024)
                    transform: [
                        Scale { origin.x: 934 * logo.u; origin.y: 357 * logo.u; xScale: Math.max(0, moon.p); yScale: Math.max(0, moon.p) },
                        Rotation { origin.x: 934 * logo.u; origin.y: 357 * logo.u; angle: -90 * (1 - moon.p) },
                        Translate { x: -40 * (1 - moon.p); y: 30 * (1 - moon.p) }
                    ]
                    opacity: Math.min(1, s.raw(1.85, .9) / .4)
                }
            }
            // the word, revealed left to right
            Item {
                width: word.implicitWidth; height: word.implicitHeight
                anchors.verticalCenter: parent.verticalCenter
                clip: true
                Item {
                    width: parent.width * s.ease(s.gentle, 2.95, 1.05); height: parent.height
                    clip: true
                    Text {
                        id: word
                        text: "VOIDLINE"
                        color: s.ink
                        font.family: s.face; font.pixelSize: 250; font.weight: Font.Black
                        font.styleName: "ExtraCondensed Black"
                        lineHeightMode: Text.ProportionalHeight; lineHeight: .86
                    }
                }
            }
        }

        // version chip with the codename, and the line
        Row {
            id: sub
            anchors { horizontalCenter: parent.horizontalCenter; top: lockup.bottom; topMargin: 40 }
            spacing: 28
            Rectangle {
                id: chip
                readonly property real p: s.ease(s.soft, 3.55, .8)
                anchors.verticalCenter: parent.verticalCenter
                width: chipRow.width + 48; height: 72; radius: 36
                color: "#3c2c78"
                opacity: Math.min(1, Math.max(0, p)); transform: Translate { y: 30 * (1 - chip.p) }
                Row {
                    id: chipRow
                    anchors.centerIn: parent; spacing: 12
                    Blob { size: 22; lobes: 4; depth: .1; fill: s.lilac; anchors.verticalCenter: parent.verticalCenter }
                    Text { text: s.version; color: "#e6ddff"; font.family: s.face; font.pixelSize: 40; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                    Rectangle { width: 2; height: 30; color: Qt.rgba(230 / 255, 221 / 255, 1, .3); anchors.verticalCenter: parent.verticalCenter }
                    Text { text: "✦ " + s.codename; color: s.lilac; font.family: s.face; font.pixelSize: 40; font.weight: Font.Bold; anchors.verticalCenter: parent.verticalCenter }
                }
            }
            Text {
                id: line
                readonly property real p: s.ease(s.out, 3.72, .8)
                anchors.verticalCenter: parent.verticalCenter
                text: s.tagline
                color: s.softInk
                font.family: s.face; font.pixelSize: 40; font.weight: Font.Medium
                opacity: p * (1 - s.settle); transform: Translate { y: 30 * (1 - line.p) }
            }
        }
    }
}
