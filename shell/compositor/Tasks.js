// Stable IDs are the only identity shared by task views. Prefer live records.
function usable(windows, flags) {
    const byId = new Map()
    for (const w of windows) {
        if (w.id == null || w.id === "") continue
        // null while waiting for the initial Hyprland snapshot. Other
        // compositors supply no flags and have their own window lifecycle.
        if (flags === null && !w.minimized && w.mapped !== true) continue
        if (flags != null) {
            const mapped = flags[address(w.id)]
            if (mapped === undefined || (!mapped && !w.minimized)) continue
        } else if (!w.minimized && w.mapped === false) continue
        const prior = byId.get(w.id)
        if (!prior || (w.mapped === true && prior.mapped !== true)) byId.set(w.id, w)
    }
    return Array.from(byId.values())
}
function reconcile(order, windows) {
    const pending = new Map(windows.map(w => [w.id, w]))
    const next = []
    for (const old of order) {
        if (!pending.has(old.id)) continue
        next.push(pending.get(old.id))
        pending.delete(old.id)
    }
    return next.concat(Array.from(pending.values()))
}

// A successful full Hyprland snapshot is authoritative for membership.
// An absent address differs from a backend with no mapping information.
function address(id) { return String(id).toLowerCase().replace(/^0x/, "") }
function snapshot(clients) {
    if (!Array.isArray(clients)) throw Error("Invalid client list")
    const flags = {}
    for (const c of clients) {
        if (!c.address || typeof c.mapped !== "boolean") throw Error("Incomplete client record")
        const id = address(c.address)
        flags[id] = flags[id] === true || c.mapped
    }
    return flags
}

function opening(windows) {
    return windows.filter(w => w.focused && !w.minimized)
        .concat(windows.filter(w => !w.focused && !w.minimized), windows.filter(w => w.minimized))
}

function selection(shown, id, index) {
    const next = shown.findIndex(w => w.id === id)
    return next >= 0 ? next : Math.max(0, Math.min(index, shown.length - 1))
}

// Niri does not expose a foreign-toplevel handle ID. Ambiguous matches
// cannot safely be used for a preview, but both windows remain tasks.
function preview(win, windows, handles) {
    const app = win.app_id || "", title = win.title || ""
    if (!app && !title) return null
    if (windows.some(w => w.id !== win.id && (w.app_id || "") === app && (w.title || "") === title)) return null
    const matches = handles.filter(t => t.appId === app && t.title === title)
    return matches.length === 1 ? matches[0] : null
}
