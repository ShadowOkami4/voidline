import QtQuick
import qs.widgets

// Widgets on every screen at once. The screens are drawn as they are
// arranged on the Displays page (size, turn and scale included). A widget
// belongs to one screen and holds on to the nearest corner or edge of it
// (a = "tl", "tc", "tr", "ml", ..., dx/dy from there), so it stays in its
// place when the resolution or the arrangement changes. Drag it onto another
// screen to move it there. A screen that is unplugged lends its widgets to
// the main screen until it is back; "all" shows a widget on every screen.
Rectangle {
    id: d
    property var page
    readonly property var gone: Proto.deskGone
    property Item chosenCard: null

    radius: Md.cornerXXL
    color: Md.surfaceContainerLow
    clip: true

    readonly property var mons: Proto.monitors
    readonly property var sizes: mons.map(m => Proto.size(m))
    readonly property var bounds: {
        let x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        mons.forEach((m, i) => { x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y); x1 = Math.max(x1, m.x + sizes[i].w); y1 = Math.max(y1, m.y + sizes[i].h) })
        return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 }
    }
    // Room above (view choice) and below (screen names, unplug chips).
    readonly property real padTop: 72
    readonly property real padBottom: 104
    // "" = every screen; a name zooms in on that screen.
    readonly property string view: Proto.deskView
    readonly property var vb: {
        const i = index(view)
        if (i < 0) return bounds
        const m = mons[i], S = sizes[i], g = 40
        return { x: m.x - g, y: m.y - g, w: S.w + 2 * g, h: S.h + 2 * g }
    }
    readonly property real k: Math.min((width - 48) / vb.w, (height - padTop - padBottom) / vb.h)
    implicitHeight: Math.min(vb.h * (width - 48) / vb.w, view ? 720 : 620) + padTop + padBottom
    Behavior on implicitHeight { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    property real kk: k
    Behavior on kk { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    readonly property real sx: (width - vb.w * k) / 2 - (vb.x - bounds.x) * k
    readonly property real sy: padTop + (height - padTop - padBottom - vb.h * k) / 2 - (vb.y - bounds.y) * k
    property real ax: sx
    property real ay: sy
    Behavior on ax { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    Behavior on ay { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
    readonly property string mainName: (mons.find(m => m.primary) || mons[0]).name
    readonly property int barH: 52

    function index(name) { return mons.findIndex(m => m.name === name) }
    // Where the widget is shown: its own screen, or the main one while its
    // screen is missing.
    function home(e) { return (gone.includes(e.s) || index(e.s) < 0) ? mainName : e.s }
    function screensOf(e) { return e.all ? mons.filter(m => !gone.includes(m.name)).map(m => m.name) : [home(e)] }
    // Top left of a widget of size w×h on screen `name`, in stage coordinates.
    // Borrowed widgets (their screen is missing) line up in the middle of
    // the main screen's right edge, so they never land on its own widgets.
    function borrowed(e) { return !e.all && home(e) !== e.s }
    function spot(e, name, w, h) {
        const i = index(name), m = mons[i], S = sizes[i]
        let a = e.a || "tl", dx = e.dx, dy = e.dy
        if (borrowed(e)) {
            const guests = page.placed.filter(p => borrowed(p)), n = guests.findIndex(p => p.id === e.id)
            a = "mr"; dx = 70; dy = (n - (guests.length - 1) / 2) * 300
        }
        let x = a[1] === "l" ? dx : a[1] === "r" ? S.w - w - dx : (S.w - w) / 2 + dx
        let y = a[0] === "t" ? dy : a[0] === "b" ? S.h - h - dy : (S.h - h) / 2 + dy
        x = Math.max(12, Math.min(S.w - w - 12, x))
        y = Math.max(barH + 16, Math.min(S.h - h - 12, y))
        return { x: m.x - bounds.x + x, y: m.y - bounds.y + y }
    }
    // After a drag: the screen under the widget's middle, and the nearest
    // corner or edge to hold on to.
    function drop(id, sx, sy, w, h) {
        const cx = sx + bounds.x + w / 2, cy = sy + bounds.y + h / 2
        let best = -1, dist = 1e12
        mons.forEach((m, i) => {
            if (gone.includes(m.name)) return
            const S = sizes[i]
            const ddx = Math.max(m.x - cx, 0, cx - (m.x + S.w)), ddy = Math.max(m.y - cy, 0, cy - (m.y + S.h))
            const dd = ddx * ddx + ddy * ddy
            if (dd < dist) { dist = dd; best = i }
        })
        const m = mons[best], S = sizes[best]
        const lx = Math.max(12, Math.min(S.w - w - 12, sx + bounds.x - m.x))
        const ly = Math.max(barH + 16, Math.min(S.h - h - 12, sy + bounds.y - m.y))
        const mx = lx + w / 2, my = ly + h / 2
        const hk = mx < S.w / 3 ? "l" : mx > S.w * 2 / 3 ? "r" : "c"
        const vk = my < S.h / 3 ? "t" : my > S.h * 2 / 3 ? "b" : "m"
        const dx = hk === "l" ? lx : hk === "r" ? S.w - w - lx : lx - (S.w - w) / 2
        const dy = vk === "t" ? ly : vk === "b" ? S.h - h - ly : ly - (S.h - h) / 2
        page.placed = page.placed.map(p => p.id === id ? Object.assign({}, p, { s: m.name, a: vk + hk, dx: Math.round(dx), dy: Math.round(dy) }) : p)
    }

    Item {
    id: port
    y: d.padTop - 10
    width: d.width; height: d.height - d.padTop + 10 - 64
    clip: true
    Item {
        id: stage
        x: d.ax
        y: d.ay - port.y
        width: d.bounds.w; height: d.bounds.h
        scale: d.kk
        transformOrigin: Item.TopLeft

        // ---- screens ----
        Repeater {
            model: d.mons
            Item {
                id: scr
                required property var modelData
                required property int index
                readonly property var sz: d.sizes[index]
                readonly property bool off: d.gone.includes(modelData.name)
                x: modelData.x - d.bounds.x; y: modelData.y - d.bounds.y
                width: sz.w; height: sz.h
                Rectangle {
                    anchors.fill: parent
                    color: Md.surfaceContainerLowest
                    clip: true
                    opacity: scr.off ? 0.28 : 1
                    Behavior on opacity { NumberAnimation { duration: Md.medium4 } }
                    Image { anchors.fill: parent; source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 1200; asynchronous: true }
                    NewBar { anchors.fill: parent; h: d.barH; zones: d.page.barZones; highlight: d.page.barHover }
                }
                Rectangle {
                    anchors.fill: parent; anchors.margins: -6
                    color: "transparent"
                    radius: 18
                    border.width: 6
                    border.color: scr.off ? Md.outline : d.page.chosenEntry && d.home(d.page.chosenEntry) === scr.modelData.name ? Md.primary : Md.alpha(Md.surfaceInk, 0.18)
                }
                Column {
                    visible: scr.off
                    anchors.centerIn: parent
                    spacing: 20
                    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: "link_off"; size: 140; color: Md.surfaceInk }
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; text: "Getrennt"; font.pixelSize: 88; font.weight: Font.DemiBold; color: Md.surfaceInk }
                }
            }
        }

        // ---- guides for the chosen widget: what it holds on to ----
        Item {
            id: guide
            readonly property var e: d.page.chosenEntry
            readonly property Item card: d.chosenCard
            visible: !!e && !!card && !card.dragging && !d.borrowed(e)
            readonly property int si: e ? d.index(d.home(e)) : -1
            readonly property var m: si >= 0 ? d.mons[si] : null
            readonly property var ms: si >= 0 ? d.sizes[si] : null
            readonly property real mx: m ? m.x - d.bounds.x : 0
            readonly property real my: m ? m.y - d.bounds.y : 0
            readonly property string a: e ? (e.a || "tl") : "tl"
            readonly property real lw: 2 / d.kk
            z: 5
            // horizontal: from the held edge to the card
            Rectangle {
                visible: !!guide.card && guide.a[1] !== "c"
                color: Md.primary
                height: guide.lw
                y: guide.card ? guide.card.y + guide.card.height / 2 : 0
                x: !guide.card ? 0 : guide.a[1] === "l" ? guide.mx : guide.card.x + guide.card.width
                width: !guide.card || !guide.ms ? 0 : guide.a[1] === "l" ? guide.card.x - guide.mx : guide.mx + guide.ms.w - guide.card.x - guide.card.width
            }
            Rectangle {   // centre line when it holds on to the middle
                visible: !!guide.card && guide.a[1] === "c"
                color: Md.alpha(Md.primary, 0.8)
                width: guide.lw; x: guide.ms ? guide.mx + guide.ms.w / 2 : 0
                y: guide.my + d.barH; height: guide.ms ? guide.ms.h - d.barH : 0
            }
            Rectangle {
                visible: !!guide.card && guide.a[0] !== "m"
                color: Md.primary
                width: guide.lw
                x: guide.card ? guide.card.x + guide.card.width / 2 : 0
                y: !guide.card ? 0 : guide.a[0] === "t" ? guide.my : guide.card.y + guide.card.height
                height: !guide.card || !guide.ms ? 0 : guide.a[0] === "t" ? guide.card.y - guide.my : guide.my + guide.ms.h - guide.card.y - guide.card.height
            }
            Rectangle {
                visible: !!guide.card && guide.a[0] === "m"
                color: Md.alpha(Md.primary, 0.8)
                height: guide.lw; y: guide.ms ? guide.my + guide.ms.h / 2 : 0
                x: guide.mx; width: guide.ms ? guide.ms.w : 0
            }
            Rectangle {   // the corner it holds on to
                visible: !!guide.card
                width: 26 / d.kk; height: width; radius: width / 2
                color: Md.primary
                border.width: 3 / d.kk; border.color: Md.primaryInk
                x: (guide.ms ? guide.mx + ({ l: 0, c: guide.ms.w / 2, r: guide.ms.w })[guide.a[1]] : 0) - width / 2
                y: (guide.ms ? guide.my + ({ t: d.barH, m: guide.ms.h / 2, b: guide.ms.h })[guide.a[0]] : 0) - height / 2
            }
        }

        // ---- widgets ----
        Repeater {
            id: cards
            model: d.page.placed
            Item {
                id: group
                required property var modelData
                readonly property var entry: modelData
                Repeater {
                    model: d.screensOf(group.entry)
                    Item {
                        id: holder
                        required property string modelData
                        required property int index
                        readonly property bool primary: modelData === d.home(group.entry)
                        readonly property bool borrowed: primary && d.home(group.entry) !== group.entry.s && !group.entry.all
                        readonly property bool on: d.page.chosen === group.entry.id
                        readonly property bool dragging: grip.drag.active
                        readonly property var at: d.spot(group.entry, modelData, width, height)
                        function claim() { if (primary && on) d.chosenCard = holder }
                        Component.onCompleted: claim()
                        onOnChanged: claim()
                        x: at.x; y: at.y
                        z: dragging ? 20 : on ? 10 : 1
                        width: ld.item ? ld.item.implicitWidth : 0
                        height: ld.item ? ld.item.implicitHeight : 0
                        opacity: primary ? 1 : 0.9
                        Loader {
                            id: ld
                            anchors.fill: parent
                            Component.onCompleted: setSource(d.page.kinds[group.entry.id].file, d.page.props(group.entry.id, group.entry.v, group.entry.o))
                        }
                        Connections {
                            target: group
                            function onModelDataChanged() { if (!ld.item) return; if (group.entry.v) ld.item.variant = group.entry.v; ld.item.opts = group.entry.o || {} }
                        }
                        Rectangle {   // selection; dashed look for copies and borrowed ones
                            visible: holder.on || holder.borrowed || !holder.primary
                            anchors.fill: parent; anchors.margins: -12
                            radius: Md.cornerXXL + 12
                            color: holder.borrowed ? Md.alpha(Md.tertiary, 0.12) : "transparent"
                            border.width: holder.on && holder.primary ? 6 : 4
                            border.color: holder.borrowed ? Md.tertiary : holder.primary ? Md.primary : Md.alpha(Md.primary, 0.55)
                        }
                        Rectangle {   // a tag for copies and borrowed ones
                            visible: holder.borrowed || !holder.primary
                            anchors { left: parent.left; bottom: parent.top; bottomMargin: 22 }
                            height: 56; radius: 28
                            width: tagRow.implicitWidth + 40
                            color: holder.borrowed ? Md.tertiaryContainer : Md.secondaryContainer
                            Row {
                                id: tagRow
                                anchors.centerIn: parent
                                spacing: 10
                                Icon { anchors.verticalCenter: parent.verticalCenter; size: 36; name: holder.borrowed ? "link_off" : "content_copy"; color: holder.borrowed ? Md.tertiaryContainerInk : Md.secondaryContainerInk }
                                Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 34; font.weight: Font.DemiBold
                                    color: holder.borrowed ? Md.tertiaryContainerInk : Md.secondaryContainerInk
                                    text: holder.borrowed ? "Wartet auf " + group.entry.s : "Kopie" }
                            }
                        }
                        MouseArea {
                            id: grip
                            anchors.fill: parent
                            enabled: holder.primary
                            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                            drag.target: holder
                            drag.minimumX: 0; drag.maximumX: d.bounds.w - holder.width
                            drag.minimumY: 0; drag.maximumY: d.bounds.h - holder.height
                            onPressed: d.page.chosen = group.entry.id
                            onReleased: if (drag.active || holder.x !== holder.at.x || holder.y !== holder.at.y) d.drop(group.entry.id, holder.x, holder.y, holder.width, holder.height)
                        }
                    }
                }
            }
        }
    }

    // ---- names under the screens ----
    Item {
    anchors.fill: parent
    Repeater {
        model: d.mons
        Rectangle {
            required property var modelData
            required property int index
            readonly property bool main: modelData.primary
            readonly property bool off: d.gone.includes(modelData.name)
            x: stage.x + (modelData.x - d.bounds.x + d.sizes[index].w / 2) * d.kk - width / 2
            y: stage.y + (modelData.y - d.bounds.y + d.sizes[index].h) * d.kk + 10
            height: 28; radius: 14
            width: nm.implicitWidth + 22
            color: off ? Md.surfaceContainerHighest : main ? Md.primary : Md.alpha(Md.inverseSurface, 0.88)
            Txt { id: nm; anchors.centerIn: parent; role: "labelMedium"
                color: off ? Md.surfaceVariantInk : main ? Md.primaryInk : Md.inverseSurfaceInk
                text: modelData.name + (main ? " · Haupt" : "") + (modelData.turn % 180 ? " · hochkant" : "") }
        }
    }

    }
    }
    Row {
        x: 20; y: 18
        spacing: 12
        Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleMedium"; text: "Desktop" }
        Segmented {
            value: d.view
            options: [{ id: "", label: "Alle", icon: "view_quilt" }].concat(d.mons.map(m => ({ id: m.name, label: m.name })))
            onPicked: id => Proto.deskView = id
        }
    }
    Row {
        anchors { left: parent.left; leftMargin: 20; bottom: parent.bottom; bottomMargin: 18 }
        spacing: 8
        Repeater {
            model: d.mons
            Chip {
                required property var modelData
                icon: d.gone.includes(modelData.name) ? "link_off" : modelData.turn % 180 ? "stay_current_portrait" : "desktop_windows"
                text: modelData.name
                selected: !d.gone.includes(modelData.name)
                onClicked: {
                    if (modelData.primary) { d.Window.window.snack("Der Hauptbildschirm bleibt angeschlossen"); return }
                    Proto.deskGone = selected ? d.gone.concat([modelData.name]) : d.gone.filter(n => n !== modelData.name)
                }
            }
        }
        Txt { anchors.verticalCenter: parent.verticalCenter; role: "bodySmall"; color: Md.surfaceVariantInk; text: "  Abziehen simulieren" }
    }
    Rectangle {
        anchors { right: parent.right; bottom: parent.bottom; margins: 16 }
        width: hint.implicitWidth + 24; height: 32; radius: 16
        color: Md.alpha(Md.inverseSurface, 0.9)
        Txt { id: hint; anchors.centerIn: parent; role: "labelMedium"; color: Md.inverseSurfaceInk; text: "Live · ziehen, auch auf einen anderen Bildschirm" }
    }
}
