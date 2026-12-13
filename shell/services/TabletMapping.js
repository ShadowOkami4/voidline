// OTD listdisplays gives origins. Its settings store centers.
// Artist exposes the entire virtual axis range to the compositor.
// Absolute emulates a mouse, so OTD must target the selected screen.
function parse(text) {
    const displays = {}
    for (const line of text.split("\n")) {
        const m = line.match(/^(\d+): (.+) \((\d+)x(\d+)@<(-?\d+),\s*(-?\d+)>\)\s*$/)
        if (!m) continue
        const connector = m[2].match(/\(([^()]+)\)$/)
        const key = m[2] === "Virtual Display" ? "" : connector?.[1]
        if (key === undefined) continue
        const w = Number(m[3]), h = Number(m[4])
        if (w && h) displays[key] = { Width: w, Height: h,
            X: Number(m[5]) + w / 2, Y: Number(m[6]) + h / 2, Rotation: 0 }
    }
    return displays
}

function target(displays, screen, mode) {
    if (!displays[screen]) return null
    if (mode === "artist") return displays[""] || null
    return mode === "absolute" ? displays[screen] : null
}

function matches(area, expected) {
    return !!area && !!expected && ["Width", "Height", "X", "Y", "Rotation"]
        .every(k => area[k] === expected[k])
}
