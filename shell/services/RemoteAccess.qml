pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets

// "May this app control the computer?" Asked by voidline-portal (see
// portal/src/main.rs) before an app such as KDE Connect or RustDesk gets to
// move the mouse, type or see the screen. The answer goes back into the
// file the portal names: "allow" or "deny".
//
// "Always allow" remembers the app in Config.remoteAllowed; the Phone page
// lists those apps and can take them off again.
Singleton {
    id: root

    // [{ app, file }] waiting for an answer; the first one is shown.
    property var queue: []
    readonly property var current: queue.length > 0 ? queue[0] : null
    readonly property string runtime: Quickshell.env("XDG_RUNTIME_DIR") || "/tmp"

    function validFile(file) {
        const name = String(file).slice(runtime.length + 1)
        return String(file).startsWith(runtime + "/voidline-remote-") && /^voidline-remote-[0-9]+-[0-9]+$/.test(name)
    }
    function reply(file, yes) {
        if (!validFile(file)) return
        Quickshell.execDetached(["sh", "-c", 'printf %s "$1" > "$2.tmp" && mv "$2.tmp" "$2"', "sh", yes ? "allow" : "deny", file])
    }
    function done(yes, always) {
        const c = current
        if (!c) return
        if (yes && always && c.app.length > 0 && !Config.remoteAllowed.includes(c.app))
            Config.remoteAllowed = Config.remoteAllowed.concat([c.app])
        reply(c.file, yes)
        queue = queue.slice(1)
    }
    function forget(app) { Config.remoteAllowed = Config.remoteAllowed.filter(a => a !== app) }

    // The app's name and icon from its desktop entry, where there is one.
    function entryOf(app) {
        if (!app) return null
        const id = app.toLowerCase()
        return DesktopEntries.applications.values.find(e => String(e.id).toLowerCase().replace(/\.desktop$/, "") === id)
            ?? DesktopEntries.applications.values.find(e => id.startsWith(String(e.id).toLowerCase().replace(/\.desktop$/, "") + "."))
            ?? null
    }
    function nameOf(app) {
        if (!app) return Lang.t("An app")
        if (/kdeconnect/i.test(app)) return "KDE Connect"
        const e = entryOf(app)
        if (e && e.name) return e.name
        const last = app.split(".").filter(p => !/^(daemon|desktop|app)$/i.test(p)).pop() || app
        return last.charAt(0).toUpperCase() + last.slice(1)
    }
    function iconOf(app) {
        if (/kdeconnect/i.test(app)) return "kdeconnect"
        const e = entryOf(app)
        return e && e.icon ? e.icon : ""
    }

    // Apps you already let in through luminous's own dialog keep that
    // permission: its list is read once, the first time this runs.
    FileView {
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/xdg-desktop-portal-luminous/whitelist.json"
        printErrors: false
        onLoaded: {
            if (Config.remoteImported) return
            try {
                const old = (JSON.parse(text()).remote || []).filter(a => typeof a === "string" && a.length > 0 && !Config.remoteAllowed.includes(a))
                if (old.length > 0) Config.remoteAllowed = Config.remoteAllowed.concat(old)
            } catch (e) {}
            Config.remoteImported = true
        }
        onLoadFailed: Config.remoteImported = true
    }

    IpcHandler {
        target: "remote"
        function ask(app: string, file: string): void {
            if (!root.validFile(file)) return
            if (app.length > 0 && Config.remoteAllowed.includes(app)) { root.reply(file, true); return }
            root.queue = root.queue.concat([{ app: app, file: file }])
        }
        // The portal stopped waiting: drop the question.
        function expire(file: string): void {
            root.queue = root.queue.filter(q => q.file !== file)
        }
    }

    LazyLoader {
        active: !!root.current

        PanelWindow {
            id: win
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: Theme.alpha("#000000", 0.5)
            WlrLayershell.namespace: "voidline-remote"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            readonly property string app: root.current ? root.current.app : ""
            readonly property string appName: root.nameOf(app)
            readonly property string logo: root.iconOf(app)

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            Rectangle {
                id: card
                anchors.centerIn: parent
                width: 460
                height: body.implicitHeight + 56
                radius: Theme.cornerXXL
                color: Theme.surfaceContainerHigh
                focus: true
                Keys.onEscapePressed: root.done(false, false)

                // Comes up with a little spring.
                scale: 0.92
                opacity: 0
                Component.onCompleted: { scale = 1; opacity = 1; forceActiveFocus() }
                Behavior on scale { Spring {} }
                Behavior on opacity { Fade {} }

                ColumnLayout {
                    id: body
                    x: 28
                    y: 28
                    width: parent.width - 56
                    spacing: 14

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 72
                        implicitHeight: 72
                        Blob { anchors.fill: parent; lobes: 9; fill: Theme.primaryContainer }
                        AppIcon {
                            anchors.centerIn: parent
                            visible: win.logo.length > 0
                            size: 40
                            icon: win.logo
                            name: win.appName
                        }
                        MIcon {
                            anchors.centerIn: parent
                            visible: win.logo.length === 0
                            icon: "settings_remote"
                            filled: true
                            size: 32
                            color: Theme.inkOnPrimaryContainer
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: Lang.t("Let %1 control this computer?", win.appName)
                        font.pixelSize: 22
                        font.weight: Font.Black
                    }
                    Label {
                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.Wrap
                        text: Lang.t("It can move the pointer, click and type, and may see the screen. Only allow it if you started this yourself.")
                        color: Theme.inkMuted
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: win.app.length > 0
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideMiddle
                        text: win.app
                        font.pixelSize: Theme.textLabelS
                        color: Theme.inkMuted
                        opacity: 0.7
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 8
                        Pressable {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 50
                            color: Theme.surfaceContainerHighest
                            onClicked: root.done(false, false)
                            Label { anchors.centerIn: parent; text: Lang.t("Don't allow"); font.weight: Font.DemiBold }
                        }
                        Pressable {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 1
                            implicitHeight: 50
                            color: Theme.primary
                            tint: Theme.inkOnPrimary
                            onClicked: root.done(true, false)
                            Label { anchors.centerIn: parent; text: Lang.t("Allow once"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                        }
                    }
                    Pressable {
                        Layout.fillWidth: true
                        visible: win.app.length > 0
                        implicitHeight: 44
                        color: "transparent"
                        onClicked: root.done(true, true)
                        Label {
                            anchors.centerIn: parent
                            text: Lang.t("Always allow %1", win.appName)
                            font.weight: Font.DemiBold
                            color: Theme.primary
                        }
                    }
                }
            }
        }
    }
}
