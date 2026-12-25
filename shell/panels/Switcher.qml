import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "../compositor/Tasks.js" as Tasks
import qs.core
import qs.compositor
import qs.m3 as M3
import qs.services
import qs.widgets

// Window overview (Super + Tab), as the prototype draws it (SwitcherMock):
// over the dimmed desktop, every window of every workspace as a live
// picture, in one row per workspace. The highlighted one is larger with a
// ring and a close button; minimised ones are paler with a chip.
// Tab or the arrows move, Enter or letting go of Super picks, Esc cancels.
// Typing filters, Delete closes, a number sends the window to that
// workspace. A window can also be dragged onto a workspace's name; right
// click on a name to rename it.
Item {
    id: root

    property bool open: false
    anchors.fill: parent

    // ---- opening and closing --------------------------------------------------------------
    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: root.open ? Motion.spatial : Motion.effectsSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: root.open ? Motion.spatialCurve : Motion.effectsSlowCurve } }
    readonly property bool showing: progress > 0.001
    visible: showing
    property real reveal: 0
    NumberAnimation { id: arrive; target: root; property: "reveal"; from: 0; to: 1; duration: Math.max(1, 800 * Motion.scale) }
    function shownAt(step) { const t = Math.max(0, Math.min(1, (reveal - step * 0.075) / 0.4)); return 1 - Math.pow(1 - t, 3) }

    // ---- what is listed ------------------------------------------------------------------
    readonly property var spaces: Compositor.workspaces
    // Frozen while open so the order does not jump around.
    property var list: []
    property string query: ""
    readonly property var matching: {
        const q = query.trim().toLowerCase()
        return q.length === 0 ? list : list.filter(w => (w.title || "").toLowerCase().includes(q) || (w.appId || "").toLowerCase().includes(q) || appName(w).toLowerCase().includes(q))
    }
    // One row per workspace that has windows; minimised windows stay with
    // their workspace, or get a row of their own when they have none.
    readonly property var groups: {
        const out = [], left = matching.slice()
        for (const ws of spaces) {
            const wins = left.filter(w => w.workspace === ws.id)
            if (wins.length === 0) continue
            // open ones first, minimised last
            out.push({ ws: ws, wins: wins.filter(w => !w.minimized).concat(wins.filter(w => w.minimized)) })
            for (const w of wins) left.splice(left.indexOf(w), 1)
        }
        if (left.length > 0) out.push({ ws: null, wins: left })
        return out
    }
    // The windows in the order they are drawn: keys walk this.
    readonly property var shown: groups.reduce((a, g) => a.concat(g.wins), [])
    property int index: 0
    readonly property var current: shown[index] ?? null
    onQueryChanged: index = 0

    // ---- sizes: everything fits on the screen ---------------------------------------------
    readonly property int widest: groups.reduce((m, g) => Math.max(m, g.wins.length), 1)
    readonly property real tileW: {
        const byWidth = (width - 240 - (widest - 1) * 24 - 80) / widest
        const rowsH = height - 196 - 120 - groups.length * (52 + 44 + 24)
        const byHeight = rowsH / Math.max(1, groups.length) * 16 / 9
        return Math.max(140, Math.min(300, byWidth, byHeight))
    }
    readonly property real bigW: Math.min(tileW * 1.27, tileW + 80)

    // ---- actions ---------------------------------------------------------------------------
    // Workspace being renamed (its index), or 0.
    property int naming: 0
    // Window being dragged, the pointer, and the workspace under it.
    property var dragging: null
    property point dragAt: Qt.point(0, 0)
    property var dropOn: null

    function live(record) { return record && Compositor.task(record.id) }
    function send(record, ws) {
        const win = live(record)
        if (!win || !ws || win.workspace === ws.id) return
        Compositor.moveToWorkspace(win.id, ws)
    }
    function closeTask(record) {
        const win = live(record)
        if (win) Compositor.closeWindow(win.id)
    }
    function appName(w) {
        const app = Apps.forAppId(w.appId)
        return app && app.name ? app.name : (w.appId || "")
    }
    function step(by) { if (shown.length > 0) index = (index + by + shown.length) % shown.length }
    // Up and down: the same place in the row above or below.
    function stepRow(by) {
        if (!current) return
        const g = groups.findIndex(x => x.wins.includes(current))
        const col = groups[g].wins.indexOf(current)
        const next = groups[(g + by + groups.length) % groups.length]
        index = shown.indexOf(next.wins[Math.min(col, next.wins.length - 1)])
    }
    function pick(record = current) {
        const win = live(record)
        Shell.close()
        if (!win) return
        if (win.minimized) Compositor.restore(win.id)
        else Compositor.focusWindow(win.id)
    }
    // The workspace whose name or chip is under a point (in this item).
    function targetUnder(p) {
        for (const set of [heads, empties]) {
            for (let i = 0; i < set.count; ++i) {
                const c = set.itemAt(i)
                if (!c || !c.ws || !c.visible) continue
                const q = c.mapFromItem(root, p.x, p.y)
                if (q.x >= -8 && q.y >= -8 && q.x <= c.width + 8 && q.y <= c.height + 8) return c.ws
            }
        }
        return null
    }

    onOpenChanged: {
        if (!open) return
        list = Tasks.opening(Compositor.taskWindows)
        query = ""
        naming = 0
        dragging = null
        dropOn = null
        // the window used before this one, as Alt + Tab does
        const prev = list.length > 1 ? list[1] : list[0]
        index = Math.max(0, shown.indexOf(prev))
        arrive.restart()
        keys.forceActiveFocus()
    }
    // Keep the opening order but drop closed or unmapped windows.
    Connections {
        target: Compositor
        function onTaskWindowsChanged() {
            if (!root.open) return
            const selected = root.current?.id
            const previous = root.index
            root.list = Tasks.reconcile(root.list, Compositor.taskWindows)
            root.index = Tasks.selection(root.shown, selected, previous)
            if (root.dragging && !root.shown.some(w => w.id === root.dragging.id)) {
                root.dropOn = null
                root.dragging = null
            }
        }
    }
    // Pressing the shortcut again while open moves on.
    Connections {
        target: Shell
        function onSwitcherStep() { if (root.open) root.step(1) }
    }

    // ---- the dimmed desktop ---------------------------------------------------------------
    Rectangle {
        anchors.fill: parent
        color: M3.Md.scrim
        opacity: 0.62 * Math.min(1, root.progress * 1.4)
    }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: Shell.close() }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        opacity: Math.min(1, root.progress * 1.6)
        transform: Translate { y: (1 - root.progress) * 32 }

        Keys.onPressed: event => {
            if (root.naming > 0) return
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right) root.step(1)
            else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left) root.step(-1)
            else if (event.key === Qt.Key_Down) root.stepRow(1)
            else if (event.key === Qt.Key_Up) root.stepRow(-1)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) root.pick()
            else if (event.key === Qt.Key_Escape) { if (root.query.length > 0) root.query = ""; else Shell.close() }
            // A number sends the highlighted window to that workspace.
            else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && root.spaces[event.key - Qt.Key_1])
                root.send(root.current, root.spaces[event.key - Qt.Key_1])
            else if (event.key === Qt.Key_Delete) root.closeTask(root.current)
            else if (event.key === Qt.Key_Backspace) root.query = root.query.slice(0, -1)
            // Letters search.
            else if (event.text.length === 1 && /[A-Za-zÀ-ÖØ-öø-ÿ ._-]/.test(event.text) && !(event.modifiers & (Qt.ControlModifier | Qt.MetaModifier | Qt.AltModifier)))
                root.query += event.text
            else return
            event.accepted = true
        }
        Keys.onReleased: event => {
            if (event.key === Qt.Key_Meta || event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R) root.pick()
        }

        // ---- search: typing filters ----
        Rectangle {
            id: search
            anchors.horizontalCenter: parent.horizontalCenter
            y: 96 - 80 * Math.max(0, Math.min(1, (keys.height - 900) / -400))
            width: 620; height: 64; radius: 32
            color: M3.Md.surfaceContainerHigh
            opacity: root.shownAt(0)
            Row {
                x: 24; anchors.verticalCenter: parent.verticalCenter; spacing: 14
                width: parent.width - 48 - count.width
                M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 26; color: root.query ? M3.Md.primary : M3.Md.surfaceVariantInk }
                M3.Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 40
                    elide: Text.ElideRight
                    role: "bodyLarge"
                    color: root.query ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk
                    text: root.query || Lang.t("Type to filter")
                }
            }
            Rectangle {
                id: count
                anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
                width: cnt.implicitWidth + 24; height: 44; radius: 22; color: M3.Md.secondaryContainer
                M3.Txt { id: cnt; anchors.centerIn: parent; role: "labelLarge"; color: M3.Md.secondaryContainerInk
                    text: root.shown.length === 1 ? Lang.t("1 window") : Lang.t("%1 windows", root.shown.length) }
            }
        }

        // ---- one row per workspace ----
        Column {
            id: rows
            anchors.horizontalCenter: parent.horizontalCenter
            y: search.y + 100
            spacing: 24
            Repeater {
                id: heads
                model: root.groups
                Column {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property var ws: modelData.ws
                    readonly property bool active: !!ws && ws.active
                    readonly property bool target: !!ws && !!root.dragging && !!root.dropOn && root.dropOn.id === ws.id
                    readonly property string given: ws ? Config.workspaceName(ws.index) : ""
                    readonly property bool editing: !!ws && root.naming === ws.index
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: 12
                    opacity: root.shownAt(1 + index)
                    transform: Translate { y: (1 - root.shownAt(1 + row.index)) * 20 }

                    // the workspace: click goes there, right click renames,
                    // a window dropped here moves there
                    M3.Interactive {
                        id: head
                        width: headRow.implicitWidth + 24 + (row.editing ? 140 : 0)
                        height: 44
                        restRadius: 22; pressedRadius: 14
                        color: row.target ? M3.Md.primary : "transparent"
                        ink: "#ffffff"
                        interactive: !!row.ws && !row.editing
                        Accessible.name: row.ws ? Lang.t("Workspace %1", row.ws.index) + (row.given ? ", " + row.given : "") : Lang.t("Minimised")
                        onClicked: { Shell.close(); Compositor.focusWorkspace(row.ws) }
                        MouseArea {
                            anchors.fill: parent
                            enabled: !!row.ws && !row.editing
                            acceptedButtons: Qt.RightButton
                            onClicked: { root.naming = row.ws.index; nameField.text = row.given; nameField.forceActiveFocus(); nameField.selectAll() }
                        }
                        Row {
                            id: headRow
                            x: 2; anchors.verticalCenter: parent.verticalCenter
                            spacing: 12
                            Rectangle {
                                width: 40; height: 40; radius: 20
                                color: row.active ? M3.Md.primary : M3.Md.surfaceContainerHighest
                                M3.Txt { anchors.centerIn: parent; visible: !!row.ws; role: "titleMedium"; text: row.ws ? String(row.ws.index) : ""
                                    color: row.active ? M3.Md.primaryInk : M3.Md.surfaceInk }
                                M3.Icon { anchors.centerIn: parent; visible: !row.ws; name: "minimize"; size: 20; color: M3.Md.surfaceInk }
                            }
                            M3.Txt {
                                visible: !row.editing
                                anchors.verticalCenter: parent.verticalCenter
                                role: "titleMedium"
                                color: row.target ? M3.Md.primaryInk : "#ffffff"
                                text: !row.ws ? Lang.t("Minimised")
                                    : row.given ? Lang.t("Workspace %1", row.ws.index) + " · " + row.given : Lang.t("Workspace %1", row.ws.index)
                            }
                            Rectangle {
                                visible: row.editing
                                anchors.verticalCenter: parent.verticalCenter
                                width: 220; height: 40; radius: 12
                                color: M3.Md.surfaceContainerHigh
                                border.width: 2; border.color: M3.Md.primary
                                TextInput {
                                    id: nameField
                                    anchors.fill: parent
                                    anchors.leftMargin: 14; anchors.rightMargin: 14
                                    verticalAlignment: TextInput.AlignVCenter
                                    maximumLength: 24
                                    color: M3.Md.surfaceInk
                                    selectionColor: M3.Md.primaryContainer
                                    font.family: M3.Md.font
                                    font.features: ({ "liga": 0, "clig": 0 })
                                    font.pixelSize: 16
                                    clip: true
                                    function done(save) {
                                        if (save) Config.setWorkspaceName(row.ws.index, text)
                                        root.naming = 0
                                        keys.forceActiveFocus()
                                    }
                                    Keys.onReturnPressed: done(true)
                                    Keys.onEnterPressed: done(true)
                                    Keys.onEscapePressed: done(false)
                                    M3.Txt {
                                        visible: nameField.text.length === 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                                        text: Lang.t("Name")
                                    }
                                }
                            }
                        }
                    }

                    Row {
                        spacing: 24
                        Repeater {
                            model: row.modelData.wins
                            Column {
                                id: tile
                                required property var modelData
                                readonly property bool current: !!root.current && root.current.id === modelData.id
                                readonly property bool minimised: !!modelData.minimized
                                spacing: 12
                                opacity: root.dragging && root.dragging.id === modelData.id ? 0.4 : 1

                                Item {
                                    id: shot
                                    width: tile.current ? root.bigW : root.tileW
                                    height: width * 9 / 16
                                    Behavior on width { NumberAnimation { duration: Motion.spatialFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }

                                    // ring around the highlighted one
                                    Rectangle {
                                        anchors.fill: parent; anchors.margins: -10
                                        radius: 30; color: "transparent"
                                        border.width: 5; border.color: M3.Md.primary
                                        opacity: tile.current ? 1 : 0
                                        Behavior on opacity { NumberAnimation { duration: Motion.effects } }
                                    }
                                    ClippingRectangle {
                                        anchors.fill: parent
                                        radius: 20
                                        color: M3.Md.surfaceContainerHigh
                                        opacity: tile.minimised ? 0.55 : 1
                                        ScreencopyView {
                                            id: view
                                            anchors.fill: parent
                                            captureSource: root.open ? (tile.modelData.handle ?? null) : null
                                            live: true
                                        }
                                        Column {
                                            anchors.centerIn: parent
                                            visible: !view.hasContent
                                            spacing: 8
                                            AppIcon { anchors.horizontalCenter: parent.horizontalCenter; size: Math.min(72, shot.height * 0.4)
                                                icon: Apps.iconNameFor(tile.modelData.appId); name: tile.modelData.appId }
                                        }
                                    }
                                    // app badge in the corner
                                    Rectangle {
                                        x: 10; y: parent.height - 46
                                        width: 36; height: 36; radius: 18
                                        color: M3.Md.surfaceContainerHigh
                                        visible: view.hasContent
                                        AppIcon { anchors.centerIn: parent; size: 22; icon: Apps.iconNameFor(tile.modelData.appId); name: tile.modelData.appId }
                                    }
                                    M3.Interactive {
                                        anchors.fill: parent
                                        restRadius: 20; pressedRadius: 14
                                        color: "transparent"; ink: "#ffffff"
                                        Accessible.name: (tile.modelData.title || tile.modelData.appId) + (tile.minimised ? ", " + Lang.t("minimised") : "")
                                        onHoveredChanged: if (hovered && !root.dragging) root.index = root.shown.findIndex(w => w.id === tile.modelData.id)
                                        onClicked: root.pick(tile.modelData)
                                    }
                                    // Drag the window onto a workspace's name to move it there.
                                    DragHandler {
                                        target: null
                                        onActiveChanged: {
                                            if (active) root.dragging = tile.modelData
                                            else {
                                                if (root.dropOn) root.send(root.dragging, root.dropOn)
                                                root.dragging = null
                                                root.dropOn = null
                                            }
                                        }
                                        onCentroidChanged: {
                                            if (!active) return
                                            root.dragAt = root.mapFromItem(null, centroid.scenePosition.x, centroid.scenePosition.y)
                                            root.dropOn = root.targetUnder(root.dragAt)
                                        }
                                    }
                                    // close it from here
                                    M3.Interactive {
                                        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: -18
                                        width: 44; height: 44
                                        restRadius: 22; pressedRadius: 14
                                        color: M3.Md.errorContainer; ink: M3.Md.errorContainerInk
                                        visible: tile.current
                                        Accessible.name: Lang.t("Close %1", tile.modelData.title || tile.modelData.appId)
                                        onClicked: root.closeTask(tile.modelData)
                                        M3.Icon { anchors.centerIn: parent; name: "close"; size: 22; color: M3.Md.errorContainerInk }
                                    }
                                }
                                Row {
                                    spacing: 8
                                    width: shot.width
                                    M3.Txt {
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.min(implicitWidth, parent.width - (minChip.visible ? minChip.width + 8 : 0))
                                        elide: Text.ElideRight
                                        role: tile.current ? "titleMedium" : "titleSmall"
                                        color: "#ffffff"
                                        text: tile.modelData.title || root.appName(tile.modelData)
                                    }
                                    Rectangle {
                                        id: minChip
                                        visible: tile.minimised
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: mt.implicitWidth + 16; height: 26; radius: 13; color: M3.Md.surfaceContainerHighest
                                        M3.Txt { id: mt; anchors.centerIn: parent; role: "labelMedium"; text: Lang.t("minimised") }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        // While dragging: the empty workspaces as places to drop on.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: Math.min(rows.y + rows.height + 24, keys.height - 140)
            spacing: 10
            visible: !!root.dragging
            Repeater {
                id: empties
                model: root.spaces.filter(ws => !root.groups.some(g => g.ws && g.ws.id === ws.id))
                Rectangle {
                    required property var modelData
                    readonly property var ws: modelData
                    readonly property bool target: !!root.dropOn && root.dropOn.id === modelData.id
                    width: et.implicitWidth + 32; height: 44; radius: 22
                    color: target ? M3.Md.primary : M3.Md.surfaceContainerHigh
                    M3.Txt { id: et; anchors.centerIn: parent; role: "labelLarge"; color: parent.target ? M3.Md.primaryInk : M3.Md.surfaceInk
                        text: Lang.t("Workspace %1", parent.modelData.index) }
                }
            }
        }

        // What is being dragged, under the pointer.
        Rectangle {
            visible: !!root.dragging
            z: 10
            x: root.dragAt.x - width / 2
            y: root.dragAt.y - height / 2
            width: 64; height: 64; radius: 20
            color: M3.Md.primaryContainer
            AppIcon {
                anchors.centerIn: parent
                size: 38
                icon: root.dragging ? Apps.iconNameFor(root.dragging.appId) : ""
                name: root.dragging ? root.dragging.appId : ""
            }
        }

        // Nothing to show: no windows, or none that match.
        Column {
            visible: root.shown.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: search.y + 160
            spacing: 14
            Blob {
                anchors.horizontalCenter: parent.horizontalCenter
                size: 88; lobes: 7; fill: M3.Md.surfaceContainerHigh
                M3.Icon { anchors.centerIn: parent; name: root.list.length === 0 ? "select_window" : "search_off"; size: 40; color: M3.Md.surfaceVariantInk }
            }
            M3.Txt {
                anchors.horizontalCenter: parent.horizontalCenter
                role: "titleMedium"; color: "#ffffff"
                text: root.list.length === 0 ? Lang.t("No windows open") : Lang.t("No window matches “%1”", root.query)
            }
        }

        // ---- what the keys do ----
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 34
            spacing: 26
            opacity: root.shownAt(4)
            Repeater {
                model: root.query.length > 0 ? [{ k: "Esc", t: Lang.t("clear the search") }, { k: "Enter", t: Lang.t("switch") }]
                    : [{ k: "Tab", t: Lang.t("next") }, { k: "Enter", t: Lang.t("switch") }, { k: Lang.t("Del"), t: Lang.t("close") },
                       { k: "1 – 9", t: Lang.t("to workspace") }, { k: "Esc", t: Lang.t("back") }]
                Row {
                    required property var modelData
                    spacing: 10
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: kc.implicitWidth + 22; height: 36; radius: 10
                        color: M3.Md.surfaceContainerHighest
                        border.width: 1; border.color: M3.Md.outlineVariant
                        M3.Txt { id: kc; anchors.centerIn: parent; role: "labelLarge"; text: modelData.k }
                    }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: "#ffffff"; text: modelData.t }
                }
            }
        }
    }
}
