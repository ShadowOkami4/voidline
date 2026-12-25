import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Default apps (Starlight): which app opens what, as a grid of tiles; a
// tile opens the apps that can do it right below. Reads and writes the
// standard desktop defaults (mimeapps.list) through gio and xdg-mime, so
// every app honours them. The terminal is Voidline's own setting.
ColumnLayout {
    id: page
    spacing: 24
    readonly property bool wide: width >= 860

    // `probe` is the file type asked about; `types` are all set together.
    readonly property var kinds: [
        { id: "browser", icon: "language", lobes: 8, label: Lang.t("Web browser"), probe: "x-scheme-handler/https",
          types: ["x-scheme-handler/http", "x-scheme-handler/https", "text/html"] },
        { id: "mail", icon: "mail", lobes: 0, label: Lang.t("Email"), probe: "x-scheme-handler/mailto", types: ["x-scheme-handler/mailto"] },
        { id: "files", icon: "folder", lobes: 4, label: Lang.t("File manager"), probe: "inode/directory", types: ["inode/directory"] },
        { id: "text", icon: "edit_note", lobes: 5, label: Lang.t("Text editor"), probe: "text/plain", types: ["text/plain"] },
        { id: "images", icon: "image", lobes: 8, label: Lang.t("Image viewer"), probe: "image/png",
          types: ["image/png", "image/jpeg", "image/webp", "image/gif", "image/bmp", "image/svg+xml"] },
        { id: "video", icon: "movie", lobes: 0, label: Lang.t("Video player"), probe: "video/mp4",
          types: ["video/mp4", "video/x-matroska", "video/webm", "video/quicktime", "video/x-msvideo"] },
        { id: "music", icon: "music_note", lobes: 4, label: Lang.t("Music player"), probe: "audio/mpeg",
          types: ["audio/mpeg", "audio/flac", "audio/ogg", "audio/x-wav", "audio/mp4"] },
        { id: "pdf", icon: "picture_as_pdf", lobes: 5, label: Lang.t("PDF documents"), probe: "application/pdf", types: ["application/pdf"] }
    ]

    // { kindId: { current: "app.desktop", apps: ["app.desktop", ...] } }
    property var found: ({})
    property string open: ""

    function entry(file) {
        const id = file.replace(/\.desktop$/, "")
        return DesktopEntries.applications.values.find(e => e.id === id) ?? null
    }
    function nameOf(file) {
        if (!file) return Lang.t("Not set")
        const e = entry(file)
        return e ? e.name : file.replace(/\.desktop$/, "")
    }
    function refresh() { probe.running = true }
    function choose(kind, file) {
        if (!/^[\w.@+-]+\.desktop$/.test(file)) return
        setter.command = ["xdg-mime", "default", file].concat(kind.types)
        setter.running = true
    }

    Process {
        id: probe
        running: true
        command: ["sh", "-c", "for t in \"$@\"; do echo \"@@$t\"; LC_ALL=C gio mime \"$t\" 2>/dev/null; done", "sh"]
            .concat(page.kinds.map(k => k.probe))
        stdout: StdioCollector {
            onStreamFinished: {
                const byType = {}
                let cur = null
                for (const line of text.split("\n")) {
                    if (line.startsWith("@@")) { cur = byType[line.slice(2)] = { current: "", apps: [] }; continue }
                    if (!cur) continue
                    const def = line.match(/^Default application for .*: (\S+\.desktop)\s*$/)
                    if (def) cur.current = def[1]
                    else if (/^\s+\S+\.desktop\s*$/.test(line) && !cur.apps.includes(line.trim())) cur.apps.push(line.trim())
                }
                const out = {}
                for (const k of page.kinds) out[k.id] = byType[k.probe] ?? { current: "", apps: [] }
                page.found = out
            }
        }
    }
    Process { id: setter; onExited: page.refresh() }

    // Terminals come from the app list, the choice is Voidline's own setting.
    readonly property var terminals: DesktopEntries.applications.values
        .filter(e => !e.noDisplay && (e.categories || []).includes("TerminalEmulator") && e.command.length > 0)
    function base(cmd) { return String(cmd).split("/").pop() }
    readonly property var terminalEntry: terminals.find(e => base(e.command[0]) === base(Config.terminal)) ?? null

    function fileOf(id) { return id === "terminal" ? "" : ((found[id] ?? {}).current || "") }
    function iconOf(id) {
        if (id === "terminal") return terminalEntry ? terminalEntry.icon : "utilities-terminal"
        const e = entry(fileOf(id))
        return e ? e.icon : ""
    }
    function appOf(id) { return id === "terminal" ? (terminalEntry ? terminalEntry.name : Config.terminal) : nameOf(fileOf(id)) }
    readonly property var tiles: kinds.concat([{ id: "terminal", icon: "terminal", lobes: 8, label: "Terminal" }])
    readonly property var openKind: kinds.find(k => k.id === open) ?? null
    readonly property var openInfo: openKind ? (found[openKind.id] ?? { current: "", apps: [] }) : null

    M3.Txt {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        wrapMode: Text.WordWrap
        role: "bodyMedium"; color: M3.Md.surfaceVariantInk
        text: Lang.t("What opens links, folders, mail and files. Every app on the system follows this.")
    }

    Grid {
        id: defs
        Layout.fillWidth: true
        columns: page.wide ? 3 : 2
        spacing: 8
        Repeater {
            model: page.tiles
            M3.Interactive {
                id: da
                required property var modelData
                required property int index
                readonly property bool chosen: page.open === modelData.id
                readonly property bool none: modelData.id !== "terminal" && ((page.found[modelData.id] ?? { apps: [] }).apps.length === 0)
                width: (defs.width - defs.spacing * (defs.columns - 1)) / defs.columns
                height: 104
                restRadius: chosen ? M3.Md.cornerXL : M3.Md.cornerL
                pressedRadius: M3.Md.cornerM
                color: chosen ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                ink: chosen ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                interactive: !none
                onClicked: page.open = chosen ? "" : modelData.id
                Row {
                    x: 16; y: 14
                    spacing: 6
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: da.modelData.icon; size: 16; color: da.chosen ? da.ink : M3.Md.primary }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelMedium"; text: da.modelData.label; color: da.chosen ? da.ink : M3.Md.primary }
                }
                AppIcon { id: daIcon; x: 16; y: 48; size: 36; icon: page.iconOf(da.modelData.id); name: page.appOf(da.modelData.id) }
                M3.Txt {
                    anchors { left: daIcon.right; leftMargin: 12; right: parent.right; rightMargin: 44; verticalCenter: daIcon.verticalCenter }
                    elide: Text.ElideRight
                    role: "titleMedium"; color: da.ink
                    text: da.none ? Lang.t("No app installed for this") : (page.appOf(da.modelData.id) || Lang.t("Not set"))
                }
                M3.Icon { visible: !da.none; anchors { right: parent.right; rightMargin: 14; verticalCenter: daIcon.verticalCenter } name: da.chosen ? "unfold_less" : "unfold_more"; color: da.chosen ? da.ink : M3.Md.surfaceVariantInk }
            }
        }
    }

    // The apps that can open the chosen kind.
    M3.ListGroup {
        visible: !!page.openKind && !!page.openInfo
        Layout.fillWidth: true
        title: page.openKind ? Lang.t("Open with") + " · " + page.openKind.label : ""
        Repeater {
            model: page.openInfo ? page.openInfo.apps : []
            M3.ListItem {
                required property string modelData
                readonly property var app: page.entry(modelData)
                readonly property bool current: modelData === page.openInfo.current
                color: current ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                headline: page.nameOf(modelData)
                textInset: 48
                trailing: Component { Row {
                    spacing: 8
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; visible: current; name: "check"; color: M3.Md.secondaryContainerInk }
                } }
                onClicked: page.choose(page.openKind, modelData)
                AppIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 32; icon: app ? app.icon : ""; name: page.nameOf(modelData) }
            }
        }
    }

    // Terminals: Voidline's own setting; anything not listed can be typed in.
    M3.ListGroup {
        visible: page.open === "terminal"
        Layout.fillWidth: true
        title: Lang.t("Terminal for apps that run in one")
        Repeater {
            model: page.open === "terminal" ? page.terminals : []
            M3.ListItem {
                required property var modelData
                readonly property bool current: modelData === page.terminalEntry
                color: current ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                headline: modelData.name
                textInset: 48
                trailing: Component { M3.Icon { visible: current; name: "check"; color: M3.Md.secondaryContainerInk } }
                onClicked: Config.terminal = page.base(modelData.command[0])
                AppIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 32; icon: modelData.icon; name: modelData.name }
            }
        }
        Rectangle {
            property bool first: false
            property bool last: true
            width: parent.width
            height: 72
            topLeftRadius: M3.Md.cornerXS; topRightRadius: M3.Md.cornerXS
            bottomLeftRadius: M3.Md.cornerL; bottomRightRadius: M3.Md.cornerL
            color: M3.Md.surfaceContainer
            SettingsField {
                x: 16; width: parent.width - 32
                anchors.verticalCenter: parent.verticalCenter
                icon: "edit"
                hint: "Terminal"
                text: Config.terminal
                onAccepted: if (text.trim().length > 0) Config.terminal = text.trim()
            }
        }
    }

    M3.ListGroup {
        Layout.fillWidth: true
        title: Lang.t("Launcher")
        M3.ListItem {
            icon: "travel_explore"; accent: 2; lobes: 8
            headline: Lang.t("Web search")
            supporting: Lang.t("Where \"search the web\" in the launcher goes. Nothing is sent until you choose that line.")
            implicitHeight: 88
            interactive: false
            trailing: Component { Dropdown {
                width: 200
                value: Config.webSearch
                options: [
                    { value: "https://duckduckgo.com/?q=%s", label: "DuckDuckGo" },
                    { value: "https://www.startpage.com/do/search?q=%s", label: "Startpage" },
                    { value: "https://search.brave.com/search?q=%s", label: "Brave" },
                    { value: "https://www.ecosia.org/search?q=%s", label: "Ecosia" },
                    { value: "https://www.google.com/search?q=%s", label: "Google" },
                    { value: "https://www.bing.com/search?q=%s", label: "Bing" },
                    { value: "", label: Lang.t("Off") }
                ]
                onPicked: v => Config.webSearch = v
            } }
        }
    }
}
