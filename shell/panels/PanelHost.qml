import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core

// Transparent layer covering the work area (the screen minus bar, frame and
// dock) that hosts the launcher and quick settings.
// It exists only while a panel is open (or animating out); clicking outside a
// panel or pressing Esc closes it. This works the same on every compositor,
// with no compositor-specific focus grabbing.
PanelWindow {
    id: host

    // There is one host; it sits on the screen the panel is opened on.
    readonly property bool mine: true
    readonly property bool wanted: mine && Shell.panel !== ""

    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: 0
    color: "transparent"
    visible: wanted || launcher.showing || quick.showing || calendar.showing || clipboard.showing || switcher.showing || emoji.showing || tray.showing || snap.showing || keys.showing || spaces.showing || widget.showing
    WlrLayershell.namespace: "voidline-panel"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: wanted ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onClicked: Shell.close()
    }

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
    }
}
