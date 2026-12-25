import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// "Open with": pick the app for a file, once or from now on. Opened from a
// desktop icon, from Files (Scripts > Open with…) or with
//   qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell openWith /path/to/file
Scope {
    id: root

    readonly property string path: Shell.openWithPath
    readonly property string fileName: path.split("/").pop()
    // Kind of file ("image/png") and the apps the system suggests for it.
    property string kind: ""
    property string current: ""
    property var suggested: []
    property bool everything: false
    property bool always: false
    // What the file is, in words ("PDF document"), and the app picked in the list.
    property string kindName: ""
    property var chosen: null
    readonly property string ext: fileName.includes(".") ? fileName.split(".").pop().toUpperCase() : ""

    onPathChanged: {
        kind = ""; kindName = ""; current = ""; suggested = []; everything = false; always = false; chosen = null
        if (path.length > 0) probe.running = true
    }

    function entry(file) {
        const id = file.replace(/\.desktop$/, "")
        return DesktopEntries.applications.values.find(e => e.id === id) ?? null
    }
    function open(app) {
        if (always && kind.length > 0 && /^[\w.@+-]+$/.test(app.id))
            Quickshell.execDetached(["xdg-mime", "default", app.id + ".desktop", kind])
        let cmd = app.command.slice()
        if (cmd.length === 0) Apps.openUrl("file://" + path)
        else {
            cmd.push(path)
            if (app.runInTerminal) cmd = [Apps.terminal, "-e"].concat(cmd)
            Quickshell.execDetached([...Apps.cleanEnv].concat(cmd))
        }
        Shell.openWithPath = ""
    }

    Process {
        id: probe
        command: ["sh", "-c", "t=$(xdg-mime query filetype \"$1\" 2>/dev/null); echo \"@@$t\"; echo \"##$(gio info -a standard::description \"$1\" 2>/dev/null | sed -n 's/^ *standard::description: //p')\"; LC_ALL=C gio mime \"$t\" 2>/dev/null", "sh", root.path]
        stdout: StdioCollector {
            onStreamFinished: {
                const apps = []
                for (const line of text.split("\n")) {
                    if (line.startsWith("@@")) { root.kind = line.slice(2).trim(); continue }
                    if (line.startsWith("##")) { root.kindName = line.slice(2).trim(); continue }
                    const def = line.match(/^Default application for .*: (\S+\.desktop)\s*$/)
                    if (def) root.current = def[1]
                    else if (/^\s+\S+\.desktop\s*$/.test(line) && !apps.includes(line.trim())) apps.push(line.trim())
                }
                const found = apps.map(a => root.entry(a)).filter(e => e && !e.noDisplay)
                // the default first, it is the one picked
                found.sort((a, b) => (b.id + ".desktop" === root.current) - (a.id + ".desktop" === root.current))
                root.suggested = found
                root.chosen = found.length > 0 ? found[0] : null
                // Nothing suggested: go straight to the full list.
                if (found.length === 0) root.everything = true
            }
        }
    }

    LazyLoader {
        active: root.path.length > 0

        PanelWindow {
            id: win
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: M3.Md.alpha(M3.Md.scrim, 0.5)
            WlrLayershell.namespace: "voidline-openwith"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property var shown: root.everything ? Apps.search(filter.text) : root.suggested
            // the picked app: the one clicked, else the default, else the first
            readonly property var pick: root.chosen ?? (shown.find(a => a.id + ".desktop" === root.current) ?? (shown.length > 0 ? shown[0] : null))
            function go() { if (win.pick) root.open(win.pick) }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: Shell.openWithPath = "" }

            SysDialog {
                id: card
                anchors.centerIn: parent
                width: Math.min(540, parent.width - 32)
                icon: "open_in_new"; lobes: 6
                fill: M3.Md.secondaryContainer; ink: M3.Md.secondaryContainerInk
                title: Lang.t("Open with")
                focus: !root.everything
                Keys.onEscapePressed: Shell.openWithPath = ""
                Keys.onReturnPressed: win.go()
                Keys.onEnterPressed: win.go()

                // the file
                Rectangle {
                    width: parent.width; height: 64; radius: 20
                    color: M3.Md.surfaceContainerHighest
                    Row {
                        x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        width: parent.width - 28
                        Item {
                            width: 32; height: 32; anchors.verticalCenter: parent.verticalCenter
                            Image {
                                id: kindIcon
                                anchors.fill: parent
                                sourceSize: Qt.size(64, 64)
                                source: root.kind ? Quickshell.iconPath(root.kind.replace("/", "-"), true) : ""
                                visible: status === Image.Ready
                            }
                            M3.Icon { anchors.centerIn: parent; visible: !kindIcon.visible; name: "draft"; size: 28; color: M3.Md.primary }
                        }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 44
                            M3.Txt { width: parent.width; elide: Text.ElideMiddle; role: "titleMedium"; text: root.fileName }
                            M3.Txt { width: parent.width; elide: Text.ElideRight; role: "bodySmall"; color: M3.Md.surfaceVariantInk; visible: text.length > 0
                                text: root.kindName || root.kind }
                        }
                    }
                }

                // search, once the whole list is shown
                Rectangle {
                    visible: root.everything
                    width: parent.width; height: 56
                    radius: 28
                    color: M3.Md.surfaceContainerHighest
                    M3.Icon { id: glass; x: 18; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: M3.Md.surfaceVariantInk }
                    TextInput {
                        id: filter
                        anchors.left: glass.right; anchors.leftMargin: 12
                        anchors.right: parent.right; anchors.rightMargin: 20
                        anchors.verticalCenter: parent.verticalCenter
                        color: M3.Md.surfaceInk
                        selectionColor: M3.Md.primaryContainer
                        font.family: M3.Md.font
                        font.features: ({ "liga": 0, "clig": 0 })
                        font.pixelSize: 16
                        clip: true
                        focus: root.everything
                        onVisibleChanged: if (visible) forceActiveFocus()
                        onTextChanged: root.chosen = null
                        Keys.onEscapePressed: Shell.openWithPath = ""
                        Keys.onReturnPressed: win.go()
                        M3.Txt {
                            visible: filter.text.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                            text: Lang.t("Search apps")
                        }
                    }
                }

                // the apps; the picked one is filled
                ListView {
                    id: appChoices
                    width: parent.width
                    height: Math.min(320, contentHeight)
                    visible: count > 0
                    clip: true
                    spacing: 4
                    boundsBehavior: Flickable.StopAtBounds
                    SettingsWheel { view: appChoices }
                    model: win.shown
                    delegate: M3.Interactive {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property bool picked: !!win.pick && win.pick.id === modelData.id
                        readonly property bool isDefault: modelData.id + ".desktop" === root.current
                        width: ListView.view.width
                        height: 60
                        restRadius: picked ? M3.Md.cornerXL : 8
                        pressedRadius: 8
                        color: picked ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                        ink: picked ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                        // a second click on the picked one opens it
                        onClicked: picked ? root.open(modelData) : root.chosen = modelData
                        AppIcon { id: appIcon; x: 16; anchors.verticalCenter: parent.verticalCenter; size: 32; icon: row.modelData.icon; name: row.modelData.name }
                        M3.Txt {
                            anchors.left: appIcon.right; anchors.leftMargin: 14
                            anchors.right: parent.right; anchors.rightMargin: 50
                            anchors.verticalCenter: parent.verticalCenter
                            elide: Text.ElideRight
                            role: "bodyLarge"
                            color: row.picked ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                            text: row.modelData.name + (row.isDefault ? "  ·  " + Lang.t("default") : "")
                        }
                        M3.Icon { visible: row.picked; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                            name: "check"; size: 22; color: M3.Md.secondaryContainerInk }
                    }
                }
                M3.Txt {
                    visible: win.shown.length === 0
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("No apps found")
                }

                // once or from now on
                M3.Segmented {
                    width: parent.width; fill: true
                    visible: root.kind.length > 0
                    value: root.always ? "always" : "once"
                    options: [{ id: "once", label: Lang.t("Just this once") },
                              { id: "always", label: root.ext ? Lang.t("Always for %1", root.ext) : Lang.t("Always for this kind") }]
                    onPicked: id => root.always = id === "always"
                }

                Item {
                    width: parent.width; height: 56
                    M3.Button {
                        anchors.left: parent.left; anchors.leftMargin: -12
                        anchors.verticalCenter: parent.verticalCenter
                        visible: !root.everything
                        variant: "text"
                        text: Lang.t("Other apps")
                        onClicked: root.everything = true
                    }
                    Row {
                        anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        M3.Button { variant: "text"; size: "medium"; text: Lang.t("Cancel"); onClicked: Shell.openWithPath = "" }
                        M3.Button { variant: "filled"; size: "medium"; text: Lang.t("Open##verb"); enabled: win.shown.length > 0; onClicked: win.go() }
                    }
                }
                Component.onCompleted: if (!root.everything) forceActiveFocus()
            }
        }
    }
}
