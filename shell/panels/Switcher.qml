import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import "../compositor/Tasks.js" as Tasks
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Window overview (Super + Tab): every window on every workspace with a live
// picture of it, minimised ones included. Tab or the arrows move, Enter or
// letting go of Super picks, Esc cancels. Typing filters the windows, Delete
// closes the highlighted one, a number sends it to that workspace.
PanelSurface {
    id: root

    open: Shell.panel === "switcher"
    anchor: "center"

    readonly property int tileW: 260
    readonly property int tileH: 214
    readonly property int perRow: Math.max(1, Math.min(shown.length, Math.floor((parent.width - 120) / (tileW + 12))))
    readonly property int rows: Math.max(1, Math.ceil(shown.length / perRow))
    panelWidth: Math.max(480, perRow * (tileW + 12) + 40, strip.implicitWidth + 48)
    panelHeight: (shown.length > 0 ? rows * (tileH + 12) : 200) + 40 + stripH + footH
    readonly property int footH: 40

    // ---- workspaces: name them, and drag windows onto them --------------------------
    readonly property int stripH: 70
    readonly property var spaces: Compositor.workspaces
    // Workspace being renamed (its index), or 0.
    property int naming: 0
    // Window tile being dragged, and where the pointer is (in this panel).
    property var dragging: null
    property point dragAt: Qt.point(0, 0)
    property int dropOn: -1

    function chipUnder(p) {
        for (let i = 0; i < chips.count; ++i) {
            const c = chips.itemAt(i)
            if (!c) continue
            const q = c.mapFromItem(keys, p.x, p.y)
            if (q.x >= 0 && q.y >= 0 && q.x <= c.width && q.y <= c.height) return i
        }
        return -1
    }
    function live(record) {
        return record && Compositor.taskWindows.find(w => w.id === record.id)
    }
    function send(record, ws) {
        const win = live(record)
        if (!win || !ws || win.workspace === ws.id) return
        Compositor.moveToWorkspace(win.id, ws)
        list = list.map(w => w.id === win.id ? Object.assign({}, w, { workspace: ws.id, minimized: false }) : w)
    }

    // Frozen while open so the order does not jump around.
    property var list: []
    property int index: 0
    // Typed letters: only windows whose title or app matches.
    property string query: ""
    readonly property var shown: {
        const q = query.trim().toLowerCase()
        return q.length === 0 ? list : list.filter(w => (w.title || "").toLowerCase().includes(q) || (w.appId || "").toLowerCase().includes(q))
    }
    onQueryChanged: index = 0
    function closeAt(i) {
        const win = live(shown[i])
        if (!win) return
        Compositor.closeWindow(win.id)
        list = list.filter(w => w.id !== win.id)
        index = Math.max(0, Math.min(index, shown.length - 1))
    }
    function appName(w) {
        const app = Apps.forAppId(w.appId)
        return app && app.name ? app.name : (w.appId || "")
    }
    onOpenChanged: {
        if (!open) return
        const wins = Compositor.taskWindows
        list = wins.filter(w => w.focused && !w.minimized).concat(wins.filter(w => !w.focused && !w.minimized), wins.filter(w => w.minimized))
        query = ""
        index = list.length > 1 ? 1 : 0
        naming = 0
        dragging = null
        keys.forceActiveFocus()
    }
    // Keep the opening order but drop closed or unmapped windows.
    onDraggingChanged: if (!dragging && open) Qt.callLater(taskUpdates.refresh)
    Connections {
        id: taskUpdates
        target: Compositor
        function onTaskWindowsChanged() { refresh() }
        function refresh() {
            if (!root.open) return
            const wins = Compositor.taskWindows
            const selected = root.shown[root.index]
            const previous = root.index
            // Rebuilding a Repeater cancels the active DragHandler. Defer
            // metadata updates while every dragged-list ID is still live.
            if (root.dragging) {
                if (root.list.every(w => wins.some(v => v.id === w.id))) return
                root.dragging = null
            }
            root.list = Tasks.reconcile(root.list, wins)
            const next = root.shown.findIndex(w => w.id === selected?.id)
            root.index = next >= 0 ? next : Math.max(0, Math.min(previous, root.shown.length - 1))
        }
    }
    // Pressing the shortcut again while open moves on.
    Connections {
        target: Shell
        function onSwitcherStep() { if (root.open) root.step(1) }
    }

    function step(by) { if (shown.length > 0) index = (index + by + shown.length) % shown.length }
    function pick() {
        const win = live(shown[index])
        Shell.close()
        if (!win) return
        if (win.minimized) Compositor.restore(win.id)
        else Compositor.focusWindow(win.id)
    }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Tab || event.key === Qt.Key_Right) root.step(1)
            else if (event.key === Qt.Key_Backtab || event.key === Qt.Key_Left) root.step(-1)
            else if (event.key === Qt.Key_Down) root.step(root.perRow)
            else if (event.key === Qt.Key_Up) root.step(-root.perRow)
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) root.pick()
            else if (event.key === Qt.Key_Escape) { if (root.query.length > 0) root.query = ""; else Shell.close() }
            // A number sends the highlighted window to that workspace.
            else if (event.key >= Qt.Key_1 && event.key <= Qt.Key_9 && root.spaces[event.key - Qt.Key_1])
                root.send(root.shown[root.index], root.spaces[event.key - Qt.Key_1])
            else if (event.key === Qt.Key_Delete) root.closeAt(root.index)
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

        Row {
            id: strip
            anchors.horizontalCenter: parent.horizontalCenter
            y: 14
            spacing: 6

            Repeater {
                id: chips
                model: root.spaces
                Pressable {
                    id: chip
                    required property var modelData
                    required property int index
                    readonly property string given: Config.workspaceName(modelData.index)
                    readonly property bool editing: root.naming === modelData.index
                    readonly property int held: root.list.filter(w => w.workspace === modelData.id && !w.minimized).length
                    readonly property bool target: root.dragging && root.dropOn === index
                    readonly property var icons: root.list.filter(w => w.workspace === modelData.id && !w.minimized).slice(0, 3)
                    width: editing ? 170 : Math.max(56, faceRow.implicitWidth + 28)
                    height: 48
                    label: Lang.t("Workspace %1", modelData.index) + (given.length > 0 ? ", " + given : "") + (held > 0 ? ", " + Lang.t("%1 windows", held) : ", " + Lang.t("empty"))
                    color: target ? Theme.primary : (modelData.active ? Theme.secondaryContainer : Theme.surfaceContainerHighest)
                    restRadius: target || modelData.active ? Theme.cornerM : Theme.cornerFull
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    Behavior on color { Tint {} }
                    Behavior on width { Spring {} }
                    // Click: go there. Right click: give it a name.
                    onClicked: mouse => {
                        if (editing) return
                        if (mouse.button === Qt.RightButton) { root.naming = modelData.index; nameField.text = given; nameField.forceActiveFocus(); nameField.selectAll() }
                        else { Shell.close(); Compositor.focusWorkspace(modelData) }
                    }

                    Row {
                        id: faceRow
                        visible: !chip.editing
                        anchors.centerIn: parent
                        spacing: 8
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: chip.modelData.index + (chip.given.length > 0 ? "  " + chip.given : "")
                            font.pixelSize: Theme.textLabel + 2
                            font.weight: chip.modelData.active ? Font.Black : Font.DemiBold
                            color: chip.target ? Theme.inkOnPrimary : (chip.modelData.active ? Theme.inkOnSecondaryContainer : Theme.ink)
                        }
                        // Which apps live there, overlapping a little.
                        Row {
                            visible: chip.icons.length > 0
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: -6
                            Repeater {
                                model: chip.icons
                                Rectangle {
                                    required property var modelData
                                    width: 24
                                    height: 24
                                    radius: 12
                                    color: chip.color.a > 0 ? chip.color : Theme.surfaceContainerHighest
                                    AppIcon {
                                        anchors.centerIn: parent
                                        size: 18
                                        icon: Apps.iconNameFor(parent.modelData.appId)
                                        name: parent.modelData.appId
                                    }
                                }
                            }
                        }
                        Label {
                            visible: chip.held > 3
                            anchors.verticalCenter: parent.verticalCenter
                            text: "+" + (chip.held - 3)
                            font.pixelSize: Theme.textLabelS
                            font.weight: Font.Bold
                            color: Theme.inkMuted
                        }
                    }
                    TextInput {
                        id: nameField
                        visible: chip.editing
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 14
                        verticalAlignment: TextInput.AlignVCenter
                        maximumLength: 24
                        color: Theme.ink
                        selectionColor: Theme.primaryContainer
                        font.family: Theme.font
                        font.features: ({ "liga": 0, "clig": 0 })
                        font.pixelSize: Theme.textLabel + 1
                        clip: true
                        function done(save) {
                            if (save) Config.setWorkspaceName(chip.modelData.index, text)
                            root.naming = 0
                            keys.forceActiveFocus()
                        }
                        Keys.onReturnPressed: done(true)
                        Keys.onEnterPressed: done(true)
                        Keys.onEscapePressed: done(false)
                        Label {
                            visible: nameField.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: Lang.t("Name")
                            color: Theme.inkMuted
                        }
                    }
                }
            }
        }

        // What is being dragged, under the pointer.
        Rectangle {
            visible: !!root.dragging
            z: 10
            x: root.dragAt.x - width / 2
            y: root.dragAt.y - height / 2
            width: 56
            height: 56
            radius: Theme.cornerL
            color: Theme.primaryContainer
            AppIcon {
                anchors.centerIn: parent
                size: 34
                icon: root.dragging ? Apps.iconNameFor(root.dragging.appId) : ""
                name: root.dragging ? root.dragging.appId : ""
            }
        }

        Grid {
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.stripH + 20
            columns: root.perRow
            spacing: 12

            Repeater {
                model: root.shown
                Pressable {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool current: root.index === index
                    width: root.tileW
                    height: root.tileH
                    color: current ? Theme.secondaryContainer : Theme.surfaceContainer
                    restRadius: current ? Theme.cornerXL : Theme.cornerL
                    pressedRadius: Theme.cornerM
                    label: (modelData.title || modelData.appId) + (modelData.minimized ? ", " + Lang.t("minimised") : "")
                    scale: current ? 1.03 : 1
                    z: current ? 1 : 0
                    Behavior on color { Tint {} }
                    Behavior on scale { Spring {} }
                    onHoveredChanged: if (hovered) root.index = index
                    onClicked: { root.index = index; root.pick() }
                    opacity: root.dragging === modelData ? 0.4 : 1

                    // Drag the window onto a workspace at the top to move it there.
                    DragHandler {
                        target: null
                        onActiveChanged: {
                            if (active) root.dragging = tile.modelData
                            else {
                                if (root.dropOn >= 0) root.send(root.dragging, root.spaces[root.dropOn])
                                root.dragging = null
                                root.dropOn = -1
                            }
                        }
                        onCentroidChanged: {
                            if (!active) return
                            root.dragAt = keys.mapFromItem(null, centroid.scenePosition.x, centroid.scenePosition.y)
                            root.dropOn = root.chipUnder(root.dragAt)
                        }
                    }

                    // Live picture of the window (or its icon when the window
                    // manager cannot provide one, e.g. for minimised windows).
                    ClippingRectangle {
                        id: frame
                        x: 10
                        y: 10
                        width: parent.width - 20
                        height: 140
                        radius: Theme.cornerL
                        color: Theme.surfaceContainerHighest
                        opacity: tile.modelData.minimized ? 0.6 : 1

                        ScreencopyView {
                            id: view
                            anchors.centerIn: parent
                            captureSource: root.open ? (tile.modelData.handle ?? null) : null
                            live: true
                            constraintSize: Qt.size(frame.width, frame.height)
                        }
                        AppIcon {
                            anchors.centerIn: parent
                            visible: !view.hasContent
                            size: 64
                            icon: Apps.iconNameFor(tile.modelData.appId)
                            name: tile.modelData.appId
                        }
                        // Minimised, or on which workspace.
                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.margins: 8
                            width: where.implicitWidth + 16
                            height: 24
                            radius: 12
                            color: Theme.alpha(Theme.surfaceContainerLow, 0.85)
                            Label {
                                id: where
                                anchors.centerIn: parent
                                text: tile.modelData.minimized ? Lang.t("Minimised") : (tile.modelData.workspace > 0 ? Lang.t("Workspace %1", tile.modelData.workspace) : "")
                                font.pixelSize: Theme.textLabelS
                                font.weight: Font.Bold
                            }
                            visible: where.text.length > 0
                        }
                    }
                    // The highlighted window gets a ring around its picture.
                    Rectangle {
                        anchors.fill: frame
                        anchors.margins: -3
                        radius: Theme.cornerL + 3
                        color: "transparent"
                        border.width: 3
                        border.color: Theme.primary
                        opacity: tile.current ? 1 : 0
                        Behavior on opacity { Fade {} }
                    }
                    // Close it from here.
                    IconBtn {
                        anchors.right: frame.right
                        anchors.top: frame.top
                        anchors.margins: 6
                        visible: tile.current || tile.hovered
                        icon: "close"
                        size: 30
                        color: Theme.alpha(Theme.surfaceContainerLow, 0.9)
                        label: Lang.t("Close %1", tile.modelData.title || tile.modelData.appId)
                        onClicked: root.closeAt(tile.index)
                    }
                    // App badge on the picture's edge, then the title and the app.
                    Item {
                        id: badge
                        x: 18
                        y: frame.y + frame.height - 18
                        width: 36
                        height: 36
                        Blob {
                            anchors.fill: parent
                            lobes: tile.current ? 8 : 0
                            fill: tile.current ? Theme.primaryContainer : Theme.surfaceContainerHighest
                            rotation: tile.current ? 20 : 0
                            Behavior on rotation { Spring {} }
                        }
                        AppIcon {
                            anchors.centerIn: parent
                            size: 22
                            icon: Apps.iconNameFor(tile.modelData.appId)
                            name: tile.modelData.appId
                        }
                    }
                    Column {
                        anchors.left: badge.right
                        anchors.leftMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 10
                        Label {
                            width: parent.width
                            elide: Text.ElideRight
                            text: tile.modelData.title || tile.modelData.appId
                            font.pixelSize: Theme.textLabel + 1
                            font.weight: tile.current ? Font.Bold : Font.DemiBold
                            color: tile.current ? Theme.inkOnSecondaryContainer : Theme.ink
                        }
                        Label {
                            width: parent.width
                            elide: Text.ElideRight
                            text: root.appName(tile.modelData)
                            font.pixelSize: Theme.textLabelS
                            color: tile.current ? Theme.inkOnSecondaryContainer : Theme.inkMuted
                            opacity: 0.85
                        }
                    }
                }
            }
        }
        // Nothing to show: no windows, or none that match.
        Column {
            visible: root.shown.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: root.stripH + 46
            spacing: 10
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 64
                height: 64
                Blob { anchors.fill: parent; lobes: 7; fill: Theme.surfaceContainerHighest }
                MIcon { anchors.centerIn: parent; icon: root.list.length === 0 ? "select_window" : "search_off"; size: 28; color: Theme.inkMuted }
            }
            Label {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.list.length === 0 ? Lang.t("No windows open") : Lang.t("No window matches “%1”", root.query)
                font.weight: Font.DemiBold
                color: Theme.inkMuted
            }
        }

        // Typed search, and what the keys do.
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14
            spacing: 12
            Rectangle {
                visible: root.query.length > 0
                anchors.verticalCenter: parent.verticalCenter
                width: qRow.implicitWidth + 24
                height: 30
                radius: 15
                color: Theme.primaryContainer
                Row {
                    id: qRow
                    anchors.centerIn: parent
                    spacing: 6
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "search"; size: 16; color: Theme.inkOnPrimaryContainer }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: root.query; font.weight: Font.Bold; color: Theme.inkOnPrimaryContainer }
                }
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: root.query.length > 0 ? Lang.t("Esc clears the search")
                    : Lang.t("Type to search  ·  Enter opens  ·  Del closes  ·  1–9 moves to a workspace")
                font.pixelSize: Theme.textLabelS
                color: Theme.inkMuted
            }
        }
    }
}
