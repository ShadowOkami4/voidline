import QtQuick

// The background of the logo intro (the shell's welcome screen and the
// showcase): the void, a violet glow from the right, a faint grid and the
// field of shapes, denser and larger towards the right. Same seed and rules
// as the intro, so the login, the welcome and the showcase look like one
// thing. Drawn at 1920 × 1200 and scaled to cover. The shapes spring in once.
Item {
    id: s
    clip: true
    readonly property real k: Math.max(width / 1920, height / 1200)
    // seconds since the screen came up
    property real t: 0
    NumberAnimation on t { from: 0; to: 3; duration: 3000 }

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
    function ease(curve, delay, dur) { return curve(Math.max(0, Math.min(1, (t - delay) / dur))) }

    Rectangle { anchors.fill: parent; color: "#08070c" }
    Item {
        width: 1920; height: 1200
        anchors.centerIn: parent
        scale: s.k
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
        Canvas {   // 48 px grid
            anchors.fill: parent
            opacity: 0.4
            onPaint: {
                const g = getContext("2d"); g.reset()
                g.strokeStyle = "rgba(255,255,255,0.035)"; g.lineWidth = 1
                for (let x = .5; x < width; x += 48) { g.beginPath(); g.moveTo(x, 0); g.lineTo(x, height); g.stroke() }
                for (let y = .5; y < height; y += 48) { g.beginPath(); g.moveTo(0, y); g.lineTo(width, y); g.stroke() }
            }
        }
        readonly property var field: {
            let seed = 11
            const r = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296 }
            const cols = ["#8e6bff", "#c3b1ff", "#e8a0bf", "#5ed3dc", "#f2c46d"]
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
            x: -36
            Repeater {
                model: parent.parent.field
                Item {
                    required property var modelData
                    readonly property real p: s.ease(s.spring, .15 + modelData.d * 1.1, .7)
                    x: modelData.x - modelData.sz / 2; y: modelData.y - modelData.sz / 2
                    width: modelData.sz; height: modelData.sz
                    scale: p
                    rotation: modelData.rot * (1 - p)
                    opacity: modelData.o * Math.min(1, Math.max(0, p))
                    Cookie { visible: modelData.sh.l >= 0; anchors.fill: parent; lobes: modelData.sh.l; depth: modelData.sh.d; fill: modelData.c }
                    Rectangle { visible: modelData.sh.l < 0; anchors.centerIn: parent; width: parent.width * .72; height: width; radius: width * .22; rotation: 45; color: modelData.c }
                }
            }
        }
    }
}
