.pragma library
// The button (or other control) that shows a text: the nearest ancestor of
// the label that takes clicks.
function control(T, label) {
    for (let p = label; p; p = p.parent) {
        if (typeof p.clicked === "function") return p
    }
    return label ? label.parent : null
}
// The steps of tests/ui-sim.qml, as generators: each `yield` hands a
// promise (a wait, a saved picture) to the driver, which goes on when it
// settles. Quickshell's JavaScript has generators but no async/await.

function* pages(T) {
    const { win, wait, shot, inspect, log, check, want, findBy, findType, typeOf, ev, stage, viewC, chipC, Widgets, Pages, Lang, Md } = T
    const ids = []
    for (const g of Pages.areas) for (const a of g.items) for (const p of a.pages) if (!ids.includes(p)) ids.push(p)
    for (const p of Pages.all) if (p.id && !ids.includes(p.id)) ids.push(p.id)   // pages reached from other pages too
    for (const size of [[1080, 760], [820, 520]]) {
        win.width = size[0]; win.height = size[1]
        for (const id of ids) {
            const name = "page-" + id + "-" + size[0]
            if (!want(name)) continue
            win.page = id
            yield wait(1800)
            if (!win.pageItem) { log("FAIL  " + name + ": did not load"); T.fail(); continue }
            yield shot(win.pageBody, name)
            inspect(win.pageBody, name)
        }
    }
}
// A real mouse wheel: 120 per notch must move a Settings page clearly.
function* wheel(T) {
    const { win, wait, shot, inspect, log, check, want, findBy, findType, typeOf, ev, stage, viewC, chipC, Widgets, Pages, Lang, Md } = T
    if (!want("wheel")) return
    win.width = 1080; win.height = 760
    win.page = "widgets"
    yield wait(1800)
    const flick = findType(win.contentItem, "Flickable", f => f.contentHeight > f.height + 400)
    if (!flick) { log("FAIL  wheel: no scrolling page"); T.fail(); return }
    flick.contentY = 0
    yield wait(200)
    ev.mouseWheel(flick, flick.width / 2, flick.height / 2, Qt.NoButton, Qt.NoModifier, 0, -120, -1)
    yield wait(700)
    const one = flick.contentY
    for (let i = 0; i < 4; i++) { ev.mouseWheel(flick, flick.width / 2, flick.height / 2, Qt.NoButton, Qt.NoModifier, 0, -120, -1); yield wait(40) }
    yield wait(900)
    log("wheel: one notch " + Math.round(one) + " px, five fast notches " + Math.round(flick.contentY) + " px")
    check(one >= 40 && one <= 400, "wheel: one notch moves 40–400 px")
    check(flick.contentY > one * 2.5, "wheel: fast notches add up")
    ev.mouseWheel(flick, flick.width / 2, flick.height / 2, Qt.NoButton, Qt.NoModifier, 0, 120 * 50, -1)
    yield wait(900)
    check(flick.contentY <= 1, "wheel: scrolling back stops at the top")
}
function* widgets(T) {
    const { win, wait, shot, inspect, log, check, want, findBy, findType, typeOf, ev, stage, viewC, chipC, Widgets, Pages, Lang, Md } = T
    for (const k of Widgets.kinds) {
        const v = (k.options.find(o => o.variant) || { choices: [{ value: "" }] }).choices
        for (const c of v) {
            const base = "widget-" + k.kind + (c.value ? "-" + c.value : "")
            if (!want(base)) continue
            // As set up, then with each switch of this variant turned off.
            const toggles = k.options.filter(o => o.type === "bool" && (!o.only || o.only.includes(c.value)) && o.where !== "bar")
            const runs = [{ name: base, saved: c.value ? { style: c.value } : {} }]
            for (const o of toggles) {
                const saved = c.value ? { style: c.value } : {}
                saved[o.key] = !o.def
                runs.push({ name: base + "-" + o.key + (o.def ? "-off" : "-on"), saved: saved })
            }
            for (const r of runs) {
                const o = viewC.createObject(stage, { kind: k.kind, options: Widgets.optionsFor(k.kind, r.saved, "desktop"), x: 24, y: 24 })
                yield wait(900)
                yield shot(o, r.name)
                inspect(o, r.name)
                o.destroy()
                yield wait(50)
            }
        }
    }
    for (const k of Widgets.kinds.filter(k => k.bar)) {
        for (const ch of [24, 32, 44]) {
            const name = "chip-" + k.kind + "-" + ch
            if (!want(name)) continue
            const o = chipC.createObject(stage, { kind: k.kind, ch: ch, sample: k.kind === "record", x: 24, y: 24 })
            yield wait(700)
            yield shot(o, name)
            inspect(o, name)
            o.destroy()
            yield wait(50)
        }
    }
}
// The About page's game, played with simulated clicks.
function* game(T) {
    const { win, wait, shot, inspect, log, check, want, findBy, findType, typeOf, ev, stage, viewC, chipC, Widgets, Pages, Lang, Md } = T
    if (!want("game")) return
    win.width = 1080; win.height = 760
    win.page = "about"
    yield wait(1800)
    const page = win.pageItem
    const logo = findBy(win.pageItem, o => typeOf(o).indexOf("LogoMark") >= 0)
    if (!page || !logo) { log("FAIL  game: no about page or logo"); T.fail(); return }
    const tile = logo.parent
    for (let i = 0; i < 3; i++) { ev.mouseClick(tile, tile.width / 2, tile.height / 2, Qt.LeftButton, Qt.NoModifier, -1); yield wait(120) }
    check(page.taps === 3 && !page.playing, "game: three taps count, no game yet")
    yield shot(win.contentItem, "game-0-taps")
    for (let i = 0; i < 2; i++) { ev.mouseClick(tile, tile.width / 2, tile.height / 2, Qt.LeftButton, Qt.NoModifier, -1); yield wait(120) }
    check(page.playing && page.taps === 0, "game: the fifth tap starts a round")
    yield wait(700)
    yield shot(win.contentItem, "game-1-playing")
    let caught = 0
    for (let i = 0; i < 4; i++) {
        const prey = findBy(win.contentItem, o => o.z === 20 && o.visible && typeOf(o) === "Item" && o.width >= 34 && o.width <= 60)
        if (!prey) break
        ev.mousePress(prey, prey.width / 2, prey.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
        ev.mouseRelease(prey, prey.width / 2, prey.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
        caught++
        yield wait(150)
    }
    check(page.score === caught && caught === 4, "game: four catches score " + page.score)
    const hero = logo.parent.parent
    const board = findBy(hero, o => o.visible && o.radius === Md.cornerXL && o.opacity > 0.5 && o.y > hero.height / 2)
    check(!!board, "game: the board shows during a round")
    // Every catch lands above the board, inside the header.
    let inside = true
    for (let i = 0; i < 40; i++) {
        page.spawn()
        const prey = findBy(win.contentItem, o => o.z === 20 && o.visible && typeOf(o) === "Item" && o.width >= 34 && o.width <= 60)
        if (prey && board && (prey.y + prey.height > board.y - 15 || prey.x < 15 || prey.x + prey.width > hero.width - 15)) inside = false
    }
    check(inside, "game: shapes land inside the field, above the board")
    page.secondsLeft = 1
    yield wait(1400)
    check(!page.playing && page.result, "game: the round ends with the score card")
    yield wait(700)
    yield shot(win.contentItem, "game-2-result")
    inspect(win.pageBody, "game-result")
    const again = findBy(hero, o => o.text === Lang.t("Play again"))
    if (again) {
        const b = control(T, again)
        ev.mouseClick(b, b.width / 2, b.height / 2, Qt.LeftButton, Qt.NoModifier, -1)
        yield wait(200)
        check(page.playing && page.score === 0, "game: Play again starts a fresh round")
        const stop = findBy(hero, o => o.text === Lang.t("Stop"))
        if (stop) { const sb = control(T, stop); ev.mouseClick(sb, sb.width / 2, sb.height / 2, Qt.LeftButton, Qt.NoModifier, -1); yield wait(700) }
        check(!page.playing && !page.result, "game: Stop goes back to the header")
        yield shot(win.contentItem, "game-3-stopped")
    } else { log("FAIL  game: no Play again button"); T.fail() }
}
