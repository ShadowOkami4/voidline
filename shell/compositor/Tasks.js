// Stable IDs are the only identity shared by task views. Prefer live records.
function usable(windows) {
    const byId = new Map()
    for (const w of windows) {
        if (w.id == null || w.id === "" || (!w.minimized && w.mapped === false)) continue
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
