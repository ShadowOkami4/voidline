import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.services

// Transparent layer covering the work area (the screen minus bar, frame and
// dock) that hosts the launcher and quick settings.
// It exists only while a panel is open (or animating out); clicking outside a
// panel or pressing Esc closes it. This works the same on every compositor,
// with no compositor-specific focus grabbing.
PanelWindow {
    id: host

    // There is one host; it sits on the screen the panel is opened on.
    readonly property bool mine: true
    readonly property bool wanted: mine && Shell.panel !== "" && Shell.panel !== "games"

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    visible: wanted || launcher.showing || quick.showing || calendar.showing || clipboard.showing || switcher.showing || emoji.showing || tray.showing || snap.showing || keys.showing || spaces.showing || widget.showing || walls.showing
    WlrLayershell.namespace: "voidline-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: Shell.close()
    }

    // The screenshot picker can take an open panel exactly: where each one
    // is, in this window's units.
    readonly property string screenName: screen ? screen.name : ""
    function shotRegions() {
        const named = [[launcher, Lang.t("Launcher")], [quick, Lang.t("Quick settings")], [calendar, Lang.t("Calendar")],
            [clipboard, Lang.t("Clipboard")], [switcher, Lang.t("Window switcher")], [tray, Lang.t("Tray menu")],
            [snap, Lang.t("Snap layouts")], [spaces, Lang.t("Workspace menu")], [widget, Lang.t("Widget")],
            [keys, Lang.t("Keyboard shortcuts")], [emoji, Lang.t("Emoji")], [walls, Lang.t("Wallpapers")]]
        const out = []
        for (const [p, name] of named) {
            if (!p.showing || !p.cardItem) continue
            const c = p.cardItem
            const at = c.mapToItem(null, 0, 0)
            out.push({ name: name, x: at.x, y: at.y, w: c.width * c.scale, h: c.height * c.scale })
        }
        return out
    }
    Component.onCompleted: Capture.panelHost = host
    Component.onDestruction: if (Capture.panelHost === host) Capture.panelHost = null

    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Shell.close()

        Launcher { id: launcher; open: host.mine && Shell.panel === "launcher" }
        QuickSettings { id: quick; open: host.mine && Shell.panel === "quick" }
        CalendarPanel { id: calendar; open: host.mine && Shell.panel === "calendar" }
        ClipboardPanel { id: clipboard; open: host.mine && Shell.panel === "clipboard" }
        Switcher { id: switcher; open: host.mine && Shell.panel === "switcher" }
        TrayMenu { id: tray; open: host.mine && Shell.panel === "tray" && !!Shell.trayItem }
        SnapPanel { id: snap; open: host.mine && Shell.panel === "snap" }
        WorkspaceMenu { id: spaces; open: host.mine && Shell.panel === "workspace" && !!Shell.workspaceTarget }
        WidgetPanel { id: widget; open: host.mine && Shell.panel === "widget" && Shell.widgetKind !== "" }
        KeysPanel { id: keys; open: host.mine && Shell.panel === "keys" }
        EmojiPanel { id: emoji; open: host.mine && Shell.panel === "emoji" }
        WallPicker { id: walls; open: host.mine && Shell.panel === "walls" }
    }
}
