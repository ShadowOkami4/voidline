import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Stream Deck (Starlight). The deck itself is the page: its keys as
// StreamController lays them out, page by page. Click a key, and on the
// right pick one of Voidline's actions: its command is copied for
// StreamController's "Run command". StreamController stays the app that
// drives the deck; this page only reads its pages.
ColumnLayout {
    id: page
    spacing: 28
    readonly property bool wide: width >= 1000

    Component.onCompleted: { StreamDeck.refresh(); pagesRead.running = true }

    readonly property var deck: StreamDeck.decks[0] ?? null
    // Key grid by model: columns × rows.
    readonly property var grid: {
        const n = (deck?.name || "") + " " + (deck?.product || "")
        return /xl/i.test(n) ? [8, 4] : /mini/i.test(n) ? [3, 2] : /plus|neo/i.test(n) ? [4, 2] : [5, 3]
    }
    readonly property int keyCount: grid[0] * grid[1]

    // ---- StreamController's pages, read only ----------------------------------------------
    // Native and Flatpak StreamController both keep their data here.
    readonly property string pagesDir: Quickshell.env("HOME") + "/.var/app/" + StreamDeck.flatpakId + "/data/pages"
    property var scPages: []           // [{ name, keys: { "x×y": {...} } }]
    property int pageIndex: 0
    readonly property var scPage: scPages[pageIndex] ?? null
    Process {
        id: pagesRead
        command: ["sh", "-c", "for f in \"$1\"/*.json; do [ -f \"$f\" ] || continue; printf '@@page %s\\n' \"$(basename \"$f\" .json)\"; tr -d '\\n' < \"$f\"; echo; done", "sh", page.pagesDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = []
                const lines = text.split("\n")
                for (let i = 0; i < lines.length; i++) {
                    if (!lines[i].startsWith("@@page ")) continue
                    let keys = {}
                    try { keys = JSON.parse(lines[i + 1] || "{}").keys ?? {} } catch (e) {}
                    out.push({ name: lines[i].slice(7), keys: keys })
                }
                page.scPages = out
            }
        }
    }
    function rgb(c) { return c && c.length >= 3 ? Qt.rgba(c[0] / 255, c[1] / 255, c[2] / 255, (c[3] ?? 255) / 255) : null }
    // What a key shows: its background, its label and how many actions it has.
    function keyAt(i) {
        if (!scPage) return null
        const k = scPage.keys[(i % grid[0]) + "x" + Math.floor(i / grid[0])]
        const st = k?.states?.["0"] ?? k
        if (!st) return null
        const labels = st.labels ?? {}
        const text = ["center", "top", "bottom"].map(p => labels[p]?.text).find(t => t) ?? ""
        const actions = (st.actions ?? []).map(a => String(a.id ?? a.name ?? "").split("::").pop())
        const bg = rgb(st.background?.color)
        if (!text && actions.length === 0 && !bg) return null
        return { text: text, actions: actions, bg: bg }
    }
    property int chosen: 0
    readonly property var key: keyAt(chosen)
    property string picked: ""         // the action whose command was copied last

    component Key: Item {
        id: kk
        property var it: null
        property bool on: false
        property real size: 96
        width: size; height: size
        Rectangle {
            anchors.fill: parent
            radius: kk.size * 0.2
            color: kk.it ? (kk.it.bg ?? M3.Md.accent(0)) : "#101012"
            border.width: kk.on ? 4 : 0; border.color: M3.Md.primary
            M3.Txt {
                visible: !!kk.it
                anchors.centerIn: parent
                width: kk.size - 10
                horizontalAlignment: Text.AlignHCenter; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                role: "labelSmall"; font.pixelSize: Math.max(9, kk.size * 0.13)
                text: kk.it ? (kk.it.text || (kk.it.actions[0] ?? "")) : ""
                color: "white"
            }
            M3.Icon { visible: !kk.it; anchors.centerIn: parent; name: "add"; size: kk.size * 0.3; color: "#5a5a60" }
        }
        scale: kk.on ? 1.06 : 1
        Behavior on scale { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.OutBack } }
    }

    M3.Hero {
        Layout.fillWidth: true
        icon: "grid_view"
        label: page.deck ? page.deck.name : "Stream Deck"
        big: !page.deck ? Lang.t("No deck connected")
            : page.scPages.length > 1 ? Lang.t("%1 keys, %2 pages", page.keyCount, page.scPages.length)
            : page.scPages.length === 1 ? Lang.t("%1 keys, one page", page.keyCount) : Lang.t("%1 keys", page.keyCount)
        text: !page.deck ? Lang.t("Plug in a Stream Deck; it shows up here.")
            : StreamDeck.locked ? Lang.t("Connected, but apps may not use it yet.")
            : StreamDeck.running ? Lang.t("Connected over USB. StreamController drives the deck; Voidline brings its actions.")
            : Lang.t("Connected over USB. StreamController is not running.")
        sideWidth: 0.42
        slotHeight: 150
        Row {
            anchors.centerIn: parent
            spacing: 8
            Repeater {
                model: [
                    { i: "usb", t: "USB", s: !page.deck ? Lang.t("nothing") : StreamDeck.locked ? Lang.t("locked") : Lang.t("connected") },
                    { i: StreamDeck.running ? "play_circle" : "pause_circle", t: "StreamController", s: !StreamDeck.app ? Lang.t("missing") : StreamDeck.running ? Lang.t("running") : Lang.t("off") },
                    { i: "auto_stories", t: page.scPages.length === 1 ? Lang.t("1 page") : Lang.t("%1 pages", page.scPages.length), s: StreamDeck.autostart ? Lang.t("from login on") : Lang.t("when opened") }
                ]
                Rectangle {
                    required property var modelData
                    width: 112; height: 120; radius: M3.Md.cornerXL
                    color: M3.Md.alpha(M3.Md.primaryContainerInk, 0.10)
                    Column {
                        anchors.centerIn: parent; spacing: 6
                        width: parent.width - 12
                        M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: parent.parent.modelData.i; size: 30; filled: true; color: M3.Md.primaryContainerInk }
                        M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; role: "titleSmall"; text: parent.parent.modelData.t; color: M3.Md.primaryContainerInk }
                        M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight; role: "labelSmall"; text: parent.parent.modelData.s; color: M3.Md.primaryContainerInk; opacity: 0.8 }
                    }
                }
            }
        }
    }

    // ---- what is missing, first ----
    M3.ListGroup {
        visible: StreamDeck.problem.length > 0 || (StreamDeck.scanned && StreamDeck.app.length === 0)
            || StreamDeck.locked || (StreamDeck.decks.length === 0 && StreamDeck.scanned && !StreamDeck.hasRule)
        Layout.fillWidth: true
        M3.ListItem {
            visible: StreamDeck.problem.length > 0
            icon: "error"; accent: 5; lobes: 9
            headline: StreamDeck.problem
        }
        M3.ListItem {
            visible: StreamDeck.scanned && StreamDeck.app.length === 0
            icon: "download"; accent: 1; lobes: 8
            headline: Lang.t("StreamController is not installed")
            supporting: Lang.t("The app for the keys: pages, icons, plugins and what each key does. It comes from Flathub.")
            trailing: Component { M3.Button { text: Lang.t("Install"); onClicked: Shell.findApp("StreamController") } }
        }
        M3.ListItem {
            visible: StreamDeck.locked || (StreamDeck.decks.length === 0 && StreamDeck.scanned && !StreamDeck.hasRule)
            icon: "verified_user"; accent: 2; lobes: 5
            headline: Lang.t("Allow apps to use Stream Decks")
            supporting: Lang.t("Adds the system rule StreamController needs, once, with your password. Decks that are plugged in work right away.")
            trailing: Component { M3.Button { text: Lang.t("Allow"); enabled: !StreamDeck.busy; onClicked: StreamDeck.allowAccess() } }
        }
    }

    GridLayout {
        id: top
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 24

        // ---- the deck ----
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 14
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: page.scPages
                    M3.Chip {
                        required property var modelData
                        required property int index
                        text: modelData.name; icon: index === 0 ? "home" : "auto_stories"
                        selected: page.pageIndex === index
                        onClicked: { page.pageIndex = index; page.chosen = 0 }
                    }
                }
                M3.Chip { visible: StreamDeck.app.length > 0; text: Lang.t("Page"); icon: "add"; onClicked: StreamDeck.openApp() }
            }
            Rectangle {   // the device
                id: deckView
                Layout.fillWidth: true
                implicitHeight: width * (page.grid[1] / page.grid[0]) * 0.95 + 40
                radius: M3.Md.cornerXXL
                color: "#1b1b1f"
                border.width: 1; border.color: Qt.rgba(1, 1, 1, 0.06)
                Rectangle {   // the inner well
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: -6
                    width: keyGrid.width + 40; height: keyGrid.height + 40
                    radius: M3.Md.cornerXL
                    color: "#0c0c0e"
                    Grid {
                        id: keyGrid
                        anchors.centerIn: parent
                        columns: page.grid[0]; spacing: Math.round(deckView.width * 0.022)
                        readonly property real ks: (deckView.width * 0.78 - spacing * (page.grid[0] - 1)) / page.grid[0]
                        Repeater {
                            model: page.keyCount
                            Key {
                                required property int index
                                size: keyGrid.ks
                                it: page.keyAt(index)
                                on: page.chosen === index
                                MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: page.chosen = parent.index }
                            }
                        }
                    }
                }
                M3.Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 } role: "labelSmall"; color: "#6a6a70"; text: "STREAM DECK"; font.letterSpacing: 3 }
            }
            M3.Txt {
                Layout.fillWidth: true; wrapMode: Text.Wrap
                role: "bodySmall"; color: M3.Md.surfaceVariantInk
                text: page.scPages.length > 0 ? Lang.t("The keys as StreamController shows them. Pages, icons and plugins are set there.")
                    : Lang.t("StreamController has no pages yet. Open it once to lay out the keys.")
            }
        }

        // ---- the chosen key ----
        M3.Card {
            Layout.preferredWidth: page.wide ? 400 : -1
            Layout.fillWidth: !page.wide
            Layout.alignment: Qt.AlignTop
            implicitHeight: ed.implicitHeight + 48
            variant: "low"
            ColumnLayout {
                id: ed
                x: 24; y: 24; width: parent.width - 48
                spacing: 16
                RowLayout {
                    spacing: 16
                    Key { it: page.key; size: 84 }
                    ColumnLayout {
                        spacing: 0
                        Layout.fillWidth: true
                        M3.Txt { role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("Key %1", page.chosen + 1) + (page.scPage ? " · " + page.scPage.name : "") }
                        M3.Txt { Layout.fillWidth: true; elide: Text.ElideRight; role: "headlineSmall"; emphasized: true; text: page.key ? (page.key.text || Lang.t("No label")) : Lang.t("Empty") }
                        M3.Txt {
                            Layout.fillWidth: true; wrapMode: Text.Wrap
                            role: "bodySmall"; color: M3.Md.surfaceVariantInk
                            text: page.key && page.key.actions.length > 0 ? page.key.actions.join(", ") : Lang.t("Pick below what it should do")
                        }
                    }
                }
                M3.Txt { Layout.fillWidth: true; role: "titleSmall"; text: Lang.t("Voidline on this key") }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 4; columnSpacing: 8; rowSpacing: 8
                    Repeater {
                        model: StreamDeck.actions
                        M3.Interactive {
                            id: ac
                            required property var modelData
                            required property int index
                            readonly property bool on: page.picked === modelData.args
                            Layout.fillWidth: true; Layout.preferredWidth: 1
                            implicitHeight: 76
                            restRadius: on ? M3.Md.cornerL : M3.Md.cornerM; pressedRadius: M3.Md.cornerS
                            color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
                            ink: on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                            tip: modelData.label
                            onClicked: { StreamDeck.copy(modelData); page.picked = modelData.args }
                            Column {
                                anchors.centerIn: parent; spacing: 4
                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter; width: 32; height: 32; radius: 9
                                    color: ac.modelData.args === "record" ? M3.Md.errorContainer : M3.Md.accent(ac.index % 6)
                                    M3.Icon { anchors.centerIn: parent; name: ac.modelData.icon; size: 18; filled: true
                                        color: ac.modelData.args === "record" ? M3.Md.errorContainerInk : M3.Md.accentInk(ac.index % 6) }
                                }
                                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; width: ac.width - 8; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                                    role: "labelSmall"; text: ac.modelData.label; color: ac.ink }
                            }
                        }
                    }
                }
                M3.Txt {
                    Layout.fillWidth: true; wrapMode: Text.Wrap
                    role: "bodySmall"
                    color: page.picked && StreamDeck.copied === page.picked ? M3.Md.primary : M3.Md.surfaceVariantInk
                    text: page.picked && StreamDeck.copied === page.picked
                        ? Lang.t("Copied. In StreamController give key %1 the action \"Run command\" (Os plugin) and paste it.", page.chosen + 1)
                        : Lang.t("Click an action to copy its command. In StreamController give the key the action \"Run command\" (Os plugin) and paste it.")
                }
                M3.Button {
                    visible: StreamDeck.app.length > 0
                    variant: "tonal"; icon: "open_in_new"; text: Lang.t("Open StreamController")
                    onClicked: StreamDeck.openApp()
                }
            }
        }
    }

    // ---- the device ----
    ColumnLayout {
        visible: StreamDeck.app.length > 0
        Layout.fillWidth: true
        spacing: 8
        M3.Section { Layout.fillWidth: true; title: Lang.t("Device") }
        M3.ListGroup {
            Layout.fillWidth: true
            M3.ListItem {
                icon: "play_circle"; accent: 0; lobes: 6
                headline: Lang.t("Start StreamController at login")
                supporting: Lang.t("Runs in the background from login on, so the keys work without opening the window.")
                toggle: true; checked: StreamDeck.autostart
                onClicked: StreamDeck.setAutostart(!StreamDeck.autostart)
            }
            M3.ListItem {
                icon: "open_in_new"; accent: 4; lobes: 4
                headline: Lang.t("Open StreamController")
                supporting: Lang.t("For pages, plugins, folders and your own images")
                chevron: true
                onClicked: StreamDeck.openApp()
            }
            M3.ListItem {
                icon: "verified_user"; accent: 2; lobes: 9
                headline: Lang.t("USB access")
                supporting: StreamDeck.locked ? Lang.t("Connected, but apps may not use it yet.") : StreamDeck.hasRule ? Lang.t("StreamController reaches the deck") : Lang.t("No system rule yet")
                value: StreamDeck.locked || !StreamDeck.hasRule ? "" : Lang.t("OK")
                trailing: StreamDeck.locked || !StreamDeck.hasRule ? allowButton : null
            }
        }
    }
    Component { id: allowButton; M3.Button { variant: "tonal"; text: Lang.t("Allow"); enabled: !StreamDeck.busy; onClicked: StreamDeck.allowAccess() } }
}
