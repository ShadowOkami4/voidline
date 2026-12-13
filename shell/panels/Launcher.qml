import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.compositor
import qs.core
import qs.services
import qs.settings
import qs.widgets

// App launcher: type to search, arrows to move, Enter to launch, Esc to close.
PanelSurface {
    id: root

    open: Shell.panel === "launcher"
    anchor: Style.launcherAnchor
    panelWidth: Style.launcherWidth
    panelHeight: Style.launcherHeight

    readonly property int columns: Style.launcherColumns
    // "> something" runs it as a command instead of searching apps.
    readonly property bool commandMode: search.text.startsWith(">")
    readonly property string commandText: commandMode ? search.text.slice(1).trim() : ""
    // Games have a tab of their own; typing still finds them here too.
    property var results: commandMode ? [] : (search.text.trim().length === 0 ? Apps.search("").filter(e => !Games.isGame(e)) : Apps.search(search.text))
    function run() {
        if (commandText.length === 0) return
        Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv, "sh", "-c", commandText])
        Shell.close()
    }

    // ---- more than apps: sums, settings, files, the web ---------------------------
    readonly property string words: commandMode ? "" : search.text.trim()

    // A small calculator: + - * / ^ %, brackets, comma or point. Returns ""
    // when the text is no sum.
    function calc(text) {
        const src = text.replace(/\s+/g, "").replace(/,/g, ".").replace(/[x×]/g, "*").replace(/÷/g, "/")
        if (!/^[-+(]*\d/.test(src) && !/^[-+(]*\.\d/.test(src)) return ""
        if (!/^[\d.+\-*\/^%()]+$/.test(src) || !/[+\-*\/^%]/.test(src.slice(1))) return ""
        let i = 0
        const fail = () => { throw new Error("no sum") }
        function atom() {
            if (src[i] === "(") { ++i; const v = sum(); if (src[i] !== ")") fail(); ++i; return v }
            if (src[i] === "-") { ++i; return -raised() }
            if (src[i] === "+") { ++i; return raised() }
            const m = src.slice(i).match(/^(\d+\.?\d*|\.\d+)/)
            if (!m) fail()
            i += m[0].length
            let v = Number(m[0])
            if (src[i] === "%" && !/[\d(.]/.test(src[i + 1] || "")) { ++i; v /= 100 }
            return v
        }
        function raised() { const base = atom(); if (src[i] === "^") { ++i; return Math.pow(base, raised()) } return base }
        function product() {
            let v = raised()
            while (src[i] === "*" || src[i] === "/" || src[i] === "%") {
                const op = src[i++]; const r = raised()
                v = op === "*" ? v * r : (op === "/" ? v / r : v % r)
            }
            return v
        }
        function sum() {
            let v = product()
            while (src[i] === "+" || src[i] === "-") { const op = src[i++]; const r = product(); v = op === "+" ? v + r : v - r }
            return v
        }
        try {
            const v = sum()
            if (i !== src.length || !isFinite(v)) return ""
            return String(parseFloat(v.toPrecision(12))).replace(".", Lang.locale.decimalPoint)
        } catch (e) { return "" }
    }

    // Files in your home folder whose name contains the words.
    property var files: []
    property string filesFor: ""
    onWordsChanged: { pick = -1; if (words.length >= 3) seek.restart(); else { seek.stop(); files = []; filesFor = "" } }
    Timer {
        id: seek
        interval: 280
        onTriggered: {
            if (finder.running) { restart(); return }
            finder.asked = root.words
            // The words go in as data, never as part of the command.
            // A big home folder must not keep the search busy: two seconds at most.
            finder.command = ["sh", "-c", "timeout 2 find \"$HOME\" -maxdepth 5 \\( -name '.*' -o -name node_modules -o -name __pycache__ \\) -prune -o -iname \"*$1*\" -print 2>/dev/null | head -n 4", "sh", root.words.replace(/[*?\[\]\\]/g, "")]
            finder.running = true
        }
    }
    Process {
        id: finder
        property string asked: ""
        stdout: StdioCollector {
            onStreamFinished: {
                if (finder.asked !== root.words) return
                root.files = text.split("\n").filter(l => l.length > 0)
                root.filesFor = finder.asked
            }
        }
    }

    // What the words could mean besides an app, best guess first.
    readonly property var extras: {
        const q = words
        const out = []
        if (q.length === 0) return out
        const answer = calc(q)
        // "wecker 7:30", "alarm 6"
        const wake = q.toLowerCase().match(/^(wecker|alarm)\b\s*(.*)$/)
        if (wake) {
            const m = wake[2].trim().match(/^(\d{1,2})(?:[:. ]?(\d{2}))?$/)
            const ok = m && Number(m[1]) < 24 && Number(m[2] || 0) < 60
            const at = ok ? (Number(m[1]) < 10 ? "0" : "") + Number(m[1]) + ":" + (m[2] || "00") : ""
            if (ok) out.push({ kind: "alarm", icon: "alarm_add", title: Lang.t("Set an alarm for %1", at), hint: Lang.t("Rings once. More in Settings > Date & time."), value: at })
            else out.push({ kind: "hint", icon: "alarm", title: Lang.t("Alarm: add the time"), hint: Lang.t("For example: alarm 7:30"), value: 0 })
            return out
        }
        // "timer 10", "25 min", "90s"
        const timed = q.toLowerCase().match(/^timer\b\s*(.*)$/)
        const span = timed ? Countdown.parse(timed[1]) : (/[a-z]/i.test(q) ? Countdown.parse(q) : 0)
        if (Countdown.running && (timed || span > 0))
            out.push({ kind: "timerStop", icon: "timer_off", title: Lang.t("Stop the timer"), hint: Lang.t("%1 left", Countdown.text), value: 0 })
        if (span > 0)
            out.push({ kind: "timer", icon: "timer", title: Lang.t("Start a timer of %1", Countdown.words(span)), hint: Lang.t("The bar counts down, a notification rings."), value: span })
        else if (timed && !Countdown.running)
            out.push({ kind: "hint", icon: "timer", title: Lang.t("Timer: add how long"), hint: Lang.t("For example: timer 10, timer 90s, timer 1,5h"), value: 0 })
        if (answer.length > 0) out.push({ kind: "calc", icon: "calculate", title: answer, hint: Lang.t("Enter copies the result"), value: answer })
        for (const p of Pages.find(q).slice(0, 2))
            out.push({ kind: "page", icon: p.icon, title: p.label, hint: Lang.t("Settings") + "  ·  " + p.hint, value: p.id })
        if (filesFor === q)
            for (const f of files)
                out.push({ kind: "file", icon: "draft", title: f.replace(/^.*\//, ""), hint: f.replace(/\/[^\/]*$/, "").replace(Quickshell.env("HOME"), "~"), value: f })
        if (q.length > 1 && answer.length === 0 && !timed && span === 0) {
            if (results.length === 0 && Packages.available)
                out.push({ kind: "install", icon: "download", title: Lang.t("Look for \"%1\" to install", q), hint: Lang.t("Install apps"), value: q })
            if (Config.webSearch.includes("%s"))
                out.push({ kind: "web", icon: "travel_explore", title: Lang.t("Search the web for \"%1\"", q), hint: Config.webSearch.replace(/^[a-z]+:\/\//, "").replace(/\/.*$/, ""), value: q })
        }
        return out
    }
    // Highlighted extra, or -1 while the app grid has the highlight.
    property int pick: -1
    readonly property int chosen: results.length === 0 ? Math.max(0, pick) : pick
    function act(x) {
        if (!x || x.kind === "hint") return
        Shell.close()
        if (x.kind === "timer") Countdown.start(x.value)
        else if (x.kind === "alarm") Clocks.addAlarm(x.value, "")
        else if (x.kind === "timerStop") Countdown.stop()
        else if (x.kind === "calc") Quickshell.execDetached(["wl-copy", "--", x.value])
        else if (x.kind === "page") Shell.openSettings(x.value)
        else if (x.kind === "file") Apps.openUrl(x.value)
        else if (x.kind === "install") Shell.findApp(x.value)
        else if (x.kind === "web") Apps.openUrl(Config.webSearch.replace("%s", encodeURIComponent(x.value)))
    }
    function enter() {
        if (commandMode) run()
        else if (tab === "games") { const g = gameResults[games.currentIndex]; if (g) { Shell.close(); Games.start(g) } }
        else if (chosen >= 0 && extras[chosen]) act(extras[chosen])
        else launch(results[grid.currentIndex])
    }
    // Down from the last row of apps goes on into the list underneath.
    function down() {
        if (tab === "games") { games.moveCurrentIndexDown(); return }
        if (chosen >= 0) { pick = Math.min(extras.length - 1, chosen + 1); return }
        const before = grid.currentIndex
        grid.moveCurrentIndexDown()
        if (grid.currentIndex === before && extras.length > 0) pick = 0
    }
    function up() {
        if (tab === "games") { games.moveCurrentIndexUp(); return }
        if (chosen > 0) pick = chosen - 1
        else if (chosen === 0 && results.length > 0) pick = -1
        else if (chosen < 0) grid.moveCurrentIndexUp()
    }

    // ---- tabs: apps, games ----------------------------------------------------
    property string tab: "apps"
    // Hidden games (right click) show up again, greyed out, while this is on.
    property bool showHidden: false
    // The game whose small menu (right click) is open.
    property string gameMenu: ""
    function gameDo(item, what) {
        gameMenu = ""
        if (what === "hide") Apps.toggleGame(item.key)
        else if (what === "page") { Shell.close(); Apps.openUrl("steam://nav/games/details/" + item.game.id) }
        else if (what === "folder") { Shell.close(); Apps.openUrl("file://" + item.game.dir) }
    }
    // "Played today", "3 days ago", from Steam's last played time.
    function played(t) {
        if (!t) return Lang.t("Not played yet")
        const day = 86400000
        const start = new Date(); start.setHours(0, 0, 0, 0)
        const days = Math.ceil((start.getTime() - t * 1000) / day)
        if (days <= 0) return Lang.t("Played today")
        if (days === 1) return Lang.t("Played yesterday")
        if (days < 30) return Lang.t("%1 days ago").arg(days)
        return new Date(t * 1000).toLocaleDateString(Lang.locale, "d MMM yyyy")
    }
    readonly property var gameResults: {
        const q = words.toLowerCase()
        const list = showHidden ? Games.everything : Games.all
        return q.length === 0 ? list : list.filter(g => g.name.toLowerCase().includes(q))
    }
    function switchTab(name) {
        tab = name
        pick = -1
        gameMenu = ""
        if (name === "games") { Games.refresh(); games.currentIndex = 0 }
        search.forceActiveFocus()
    }

    // ---- you, and the way out --------------------------------------------------
    property string person: Quickshell.env("USER") || ""
    property string picture: ""
    property string armed: ""
    Timer { id: disarm; interval: 3000; onTriggered: root.armed = "" }
    function power(action) {
        if (armed !== action) { armed = action; disarm.restart(); return }
        armed = ""
        Shell.close()
        if (action === "logout") Compositor.quit()
        else Quickshell.execDetached(["systemctl", action])
    }
    Process {
        id: who
        command: ["sh", "-c", `
n=$(getent passwd "$USER" | cut -d: -f5 | cut -d, -f1)
echo "name=\${n:-$USER}"
for p in "$HOME/.face" "/var/lib/AccountsService/icons/$USER"; do [ -s "$p" ] && { echo "picture=$p"; break; }; done
true`]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n")) {
                    if (line.startsWith("name=")) root.person = line.slice(5)
                    else if (line.startsWith("picture=")) root.picture = line.slice(8)
                }
            }
        }
    }

    onOpenChanged: {
        if (open) {
            search.text = ""; grid.currentIndex = 0; tab = "apps"; armed = ""; showHidden = false; gameMenu = ""; powerBtn.selected = false
            search.forceActiveFocus()
            who.running = true
        }
    }
    onResultsChanged: grid.currentIndex = 0
    onGameResultsChanged: games.currentIndex = 0

    function launch(entry) {
        if (!entry) return
        Apps.used(entry)
        Apps.launch(entry)
        Shell.close()
    }

    // A tab chip above the grid.
    component TabChip: Pressable {
        id: chip
        property string name: ""
        property string glyph: ""
        property string text: ""
        property int count: -1
        readonly property bool current: root.tab === name
        implicitWidth: chipRow.implicitWidth + 32
        implicitHeight: 38
        color: current ? Theme.secondaryContainer : "transparent"
        restRadius: Theme.cornerFull
        Behavior on color { Tint {} }
        onClicked: root.switchTab(name)
        Row {
            id: chipRow
            anchors.centerIn: parent
            spacing: 8
            MIcon {
                anchors.verticalCenter: parent.verticalCenter
                icon: chip.glyph
                size: 18
                filled: chip.current
                color: chip.current ? Theme.inkOnSecondaryContainer : Theme.inkMuted
            }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: chip.text
                font.pixelSize: Theme.textLabel + 1
                font.weight: chip.current ? Font.Bold : Font.Medium
                color: chip.current ? Theme.inkOnSecondaryContainer : Theme.inkMuted
            }
            Rectangle {
                visible: chip.count > 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, countLabel.implicitWidth + 10)
                height: 20
                radius: 10
                color: chip.current ? Theme.inkOnSecondaryContainer : Theme.surfaceContainerHighest
                Label {
                    id: countLabel
                    anchors.centerIn: parent
                    text: chip.count
                    font.pixelSize: Theme.textLabelS
                    font.weight: Font.Bold
                    color: chip.current ? Theme.secondaryContainer : Theme.inkMuted
                }
            }
        }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 20
        anchors.bottomMargin: 14
        spacing: 12

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 52
            radius: height / 2
            color: Theme.surfaceContainerHighest
            border.width: search.activeFocus ? 2 : 0
            border.color: Theme.primary

            MIcon {
                id: searchIcon
                x: 18
                anchors.verticalCenter: parent.verticalCenter
                icon: root.commandMode ? "terminal" : "search"
                size: 22
                color: search.activeFocus ? Theme.primary : Theme.inkMuted
            }
            TextInput {
                id: search
                anchors.left: searchIcon.right
                anchors.leftMargin: 12
                anchors.right: parent.right
                anchors.rightMargin: 20
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.ink
                selectionColor: Theme.primaryContainer
                selectedTextColor: Theme.inkOnPrimaryContainer
                font.family: Theme.font
                font.features: ({ "liga": 0, "clig": 0 })
                font.pixelSize: Theme.textTitle
                clip: true

                Keys.onEscapePressed: { if (root.gameMenu.length > 0) root.gameMenu = ""; else Shell.close() }
                Keys.onReturnPressed: root.enter()
                Keys.onEnterPressed: root.enter()
                Keys.onRightPressed: (root.tab === "games" ? games : grid).moveCurrentIndexRight()
                Keys.onLeftPressed: (root.tab === "games" ? games : grid).moveCurrentIndexLeft()
                Keys.onDownPressed: root.down()
                Keys.onUpPressed: root.up()
                // Tab steps into the list underneath, Ctrl + Tab changes tab.
                Keys.onTabPressed: event => {
                    if (event.modifiers & Qt.ControlModifier) root.switchTab(root.tab === "apps" ? "games" : "apps")
                    else root.pick = root.pick < 0 && root.extras.length > 0 ? 0 : -1
                }

                // Starts a little after the cursor, which would otherwise sit on its first letter.
                Label {
                    x: 6
                    visible: search.text.length === 0
                    text: root.tab === "games" ? Lang.t("Search your games") : Lang.t("Search apps, settings and files, or work out a sum")
                    color: Theme.inkMuted
                    font.pixelSize: Theme.textTitle
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !root.commandMode
            spacing: 6
            TabChip { name: "apps"; glyph: "apps"; text: Lang.t("Apps") }
            TabChip { name: "games"; glyph: "sports_esports"; text: Lang.t("Games"); count: Games.all.length }
            Item { Layout.fillWidth: true }
            Pressable {
                visible: root.tab === "games" && Games.hiddenCount > 0
                implicitWidth: hiddenLabel.implicitWidth + 24
                implicitHeight: 30
                color: root.showHidden ? Theme.secondaryContainer : "transparent"
                restRadius: Theme.cornerFull
                onClicked: root.showHidden = !root.showHidden
                Label {
                    id: hiddenLabel
                    anchors.centerIn: parent
                    text: Lang.t("%1 hidden").arg(Games.hiddenCount)
                    font.pixelSize: Theme.textLabelS
                    font.weight: Font.DemiBold
                    color: root.showHidden ? Theme.inkOnSecondaryContainer : Theme.primary
                }
            }
            Label {
                text: root.tab === "games"
                    ? (Games.all.length > 0 ? Lang.t("Right click for more") : "")
                    : (root.words.length > 0 ? Lang.t("%1 apps").arg(root.results.length) : Lang.t("Right click pins an app"))
                font.pixelSize: Theme.textLabelS
                color: Theme.inkMuted
                Layout.rightMargin: 8
            }
        }

        // ---- apps ----
        GridView {
            id: grid
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 112
            // With no app to show, the list underneath moves up.
            visible: root.tab === "apps" && (count > 0 || root.extras.length === 0)
            clip: true
            cellWidth: Math.floor(width / root.columns)
            cellHeight: 112
            model: root.results
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { id: gridWheel; view: grid }
            highlightFollowsCurrentItem: true
            highlightMoveDuration: Motion.effects
            highlight: Rectangle {
                radius: Theme.cornerLInc
                color: Theme.secondaryContainer
                opacity: root.chosen < 0 ? 1 : 0
                Behavior on opacity { Fade {} }
            }

            delegate: Pressable {
                id: cell
                required property var modelData
                required property int index
                width: grid.cellWidth
                height: grid.cellHeight
                restRadius: Theme.cornerLInc
                pressedRadius: Theme.cornerM
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                // Right click pins an app to the front, or lets it go again.
                onClicked: mouse => mouse.button === Qt.RightButton ? Apps.togglePin(modelData) : root.launch(modelData)
                onHoveredChanged: if (hovered && gridWheel.fullyVisible(this)) { grid.currentIndex = index; root.pick = -1 }
                MIcon {
                    visible: Apps.isPinned(cell.modelData)
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 8
                    icon: "keep"
                    filled: true
                    size: 14
                    color: Theme.primary
                }
                // The icons pop in row by row when the launcher opens.
                readonly property real arrived: root.shown(1 + Math.min(6, Math.floor(index / root.columns) * 0.8 + (index % root.columns) * 0.15))
                opacity: arrived
                scale: 0.8 + 0.2 * arrived

                Column {
                    anchors.centerIn: parent
                    spacing: 9
                    AppIcon {
                        anchors.horizontalCenter: parent.horizontalCenter
                        size: 52
                        icon: cell.modelData.icon
                        name: cell.modelData.name
                        scale: cell.pressed ? 0.88 : (cell.hovered ? 1.06 : 1)
                        Behavior on scale { Spring {} }
                    }
                    Label {
                        width: cell.width - 14
                        horizontalAlignment: Text.AlignHCenter
                        text: cell.modelData.name
                        font.pixelSize: Theme.textLabel
                        font.weight: grid.currentIndex === cell.index && root.chosen < 0 ? Font.DemiBold : Font.Medium
                        color: grid.currentIndex === cell.index && root.chosen < 0 ? Theme.inkOnSecondaryContainer : Theme.ink
                    }
                }
            }

            Label {
                anchors.centerIn: parent
                visible: grid.count === 0 && root.extras.length === 0
                text: !root.commandMode ? Lang.t("No apps found")
                    : (root.commandText.length > 0 ? Lang.t("Press Enter to run:  ") + root.commandText : Lang.t("Type a command, then press Enter"))
                color: Theme.inkMuted
            }
        }

        // Sums, settings, files, the web.
        Column {
            Layout.fillWidth: true
            visible: root.tab === "apps" && root.extras.length > 0
            spacing: 4
            Repeater {
                model: root.tab === "apps" ? root.extras : []
                Pressable {
                    id: extra
                    required property var modelData
                    required property int index
                    readonly property bool on: root.chosen === index
                    width: parent.width
                    height: modelData.kind === "calc" ? 64 : 50
                    color: on ? Theme.secondaryContainer : (modelData.kind === "calc" ? Theme.surfaceContainerHighest : "transparent")
                    restRadius: on ? Theme.cornerL : Theme.cornerXL
                    Behavior on color { Tint {} }
                    onClicked: root.act(modelData)
                    onHoveredChanged: if (hovered) root.pick = index
                    NumberAnimation on opacity { from: 0; to: 1; duration: Motion.effects }

                    MIcon {
                        id: sign
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        icon: extra.modelData.icon
                        size: extra.modelData.kind === "calc" ? 28 : 22
                        color: extra.on ? Theme.inkOnSecondaryContainer : Theme.primary
                    }
                    Column {
                        anchors.left: sign.right
                        anchors.leftMargin: 14
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        anchors.verticalCenter: parent.verticalCenter
                        Label {
                            width: parent.width
                            elide: Text.ElideMiddle
                            text: (extra.modelData.kind === "calc" ? "= " : "") + extra.modelData.title
                            font.pixelSize: extra.modelData.kind === "calc" ? Theme.textHeadline : Theme.textBody
                            font.weight: extra.modelData.kind === "calc" ? Font.Black : Font.DemiBold
                            color: extra.on ? Theme.inkOnSecondaryContainer : Theme.ink
                        }
                        Label {
                            width: parent.width
                            elide: Text.ElideMiddle
                            text: extra.modelData.hint
                            font.pixelSize: Theme.textLabelS
                            color: extra.on ? Theme.inkOnSecondaryContainer : Theme.inkMuted
                        }
                    }
                }
            }
        }
        Item { Layout.fillHeight: true; visible: root.tab === "apps" && !grid.visible }

        // ---- games: their cover art, played last first ----
        GridView {
            id: games
            readonly property int perRow: Math.max(3, Math.floor(width / 120))
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: root.tab === "games"
            clip: true
            cellWidth: Math.floor(width / perRow)
            cellHeight: Math.round((cellWidth - 12) * 1.5) + 58
            model: root.tab === "games" ? root.gameResults : []
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { id: gamesWheel; view: games }
            currentIndex: 0

            delegate: Pressable {
                id: game
                required property var modelData
                required property int index
                readonly property bool on: games.currentIndex === index
                width: games.cellWidth
                height: games.cellHeight
                color: "transparent"
                restRadius: Theme.cornerL
                opacity: modelData.hidden ? 0.4 : 1
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                readonly property bool menu: root.gameMenu === modelData.key
                // Right click opens a small menu on the cover: hide, Steam page, folder.
                readonly property var actions: [{ id: "hide", icon: modelData.hidden ? "visibility" : "visibility_off", label: modelData.hidden ? Lang.t("Show again") : Lang.t("Hide") }]
                    .concat(modelData.kind === "steam" ? [{ id: "page", icon: "info", label: Lang.t("Steam page") }] : [])
                    .concat(modelData.kind === "steam" && modelData.game.dir ? [{ id: "folder", icon: "folder_open", label: Lang.t("Game folder") }] : [])
                onClicked: mouse => {
                    if (mouse.button === Qt.RightButton) root.gameMenu = menu ? "" : modelData.key
                    else if (menu || root.gameMenu.length > 0) root.gameMenu = ""
                    else { Shell.close(); Games.start(modelData) }
                }
                onHoveredChanged: if (hovered && gamesWheel.fullyVisible(this)) games.currentIndex = index

                ClippingRectangle {
                    id: poster
                    x: 6
                    y: 4
                    width: parent.width - 12
                    height: Math.round(width * 1.5)
                    radius: Theme.cornerL
                    color: Theme.surfaceContainerHighest
                    border.width: game.on ? 3 : 0
                    border.color: Theme.primary
                    scale: game.pressed ? 0.95 : (game.on ? 1.03 : 1)
                    Behavior on scale { Spring {} }

                    Image {
                        id: art
                        anchors.fill: parent
                        source: game.modelData.poster ? "file://" + game.modelData.poster : ""
                        sourceSize.width: 300
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                    }
                    // No cover art: the game's icon on a tile of its own.
                    Column {
                        visible: art.status !== Image.Ready
                        anchors.centerIn: parent
                        width: parent.width - 16
                        spacing: 10
                        AppIcon {
                            anchors.horizontalCenter: parent.horizontalCenter
                            size: 56
                            icon: game.modelData.icon
                            name: game.modelData.name
                        }
                        Label {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            wrapMode: Text.Wrap
                            maximumLineCount: 3
                            text: game.modelData.name
                            font.pixelSize: Theme.textLabel
                            font.weight: Font.Bold
                        }
                    }
                    // Play, on the one under the pointer or keys.
                    Rectangle {
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.margins: 8
                        width: 38
                        height: 38
                        radius: 19
                        color: Theme.primary
                        opacity: game.on && !game.menu ? 1 : 0
                        Behavior on opacity { Fade {} }
                        MIcon { anchors.centerIn: parent; icon: "play_arrow"; filled: true; size: 24; color: Theme.inkOnPrimary }
                    }
                    // The menu.
                    Rectangle {
                        anchors.fill: parent
                        visible: game.menu
                        color: Qt.rgba(0, 0, 0, 0.62)
                        Column {
                            anchors.centerIn: parent
                            width: parent.width - 16
                            spacing: 6
                            Repeater {
                                model: game.actions
                                Pressable {
                                    id: act
                                    required property var modelData
                                    width: parent.width
                                    implicitHeight: 34
                                    color: Theme.surfaceContainerHighest
                                    restRadius: Theme.cornerFull
                                    onClicked: root.gameDo(game.modelData, modelData.id)
                                    Row {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: act.modelData.icon; size: 16; color: Theme.ink }
                                        Label {
                                            anchors.verticalCenter: parent.verticalCenter
                                            text: act.modelData.label
                                            font.pixelSize: Theme.textLabelS
                                            font.weight: Font.DemiBold
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Label {
                    id: gameTitle
                    anchors.top: poster.bottom
                    anchors.topMargin: 8
                    elide: Text.ElideRight
                    x: 8
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    text: game.modelData.name
                    font.pixelSize: Theme.textLabel
                    font.weight: game.on ? Font.Bold : Font.Medium
                    color: game.on ? Theme.ink : Theme.inkMuted
                }
                Label {
                    visible: game.modelData.kind === "steam"
                    anchors.top: gameTitle.bottom
                    x: 8
                    width: parent.width - 16
                    horizontalAlignment: Text.AlignHCenter
                    text: root.played(game.modelData.last)
                    font.pixelSize: Theme.textLabelS
                    color: Theme.inkMuted
                }
            }

            Column {
                anchors.centerIn: parent
                width: Math.min(parent.width - 40, 380)
                visible: games.count === 0
                spacing: 10
                MIcon { anchors.horizontalCenter: parent.horizontalCenter; icon: "sports_esports"; size: 44; color: Theme.inkMuted }
                Label {
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: root.words.length > 0 ? Lang.t("No game called \"%1\"").arg(root.words)
                        : (Games.scanned ? Lang.t("No games found. Steam games, and games installed with Heroic, Lutris or their own installer show up here.") : Lang.t("Looking for games…"))
                    color: Theme.inkMuted
                }
            }
        }

        // ---- you, settings, lock, power ----
        Rectangle {
            Layout.fillWidth: true
            Layout.leftMargin: -6
            Layout.rightMargin: -6
            implicitHeight: 56
            radius: Theme.cornerFull
            color: Theme.surfaceContainerHigh

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 6

                ClippingRectangle {
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: 20
                    color: Theme.primaryContainer
                    Image {
                        id: face
                        anchors.fill: parent
                        source: root.picture.length > 0 ? "file://" + root.picture : ""
                        sourceSize.width: 80
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }
                    Label {
                        visible: face.status !== Image.Ready
                        anchors.centerIn: parent
                        text: root.person.charAt(0).toUpperCase()
                        font.weight: Font.Black
                        color: Theme.inkOnPrimaryContainer
                    }
                }
                Label {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    text: root.armed.length > 0 ? Lang.t("Click again to confirm") : root.person
                    font.weight: Font.DemiBold
                    color: root.armed.length > 0 ? Theme.primary : Theme.ink
                }

                // Power choices open in place; each needs a second click.
                Repeater {
                    model: [
                        { id: "suspend", icon: "bedtime", label: Lang.t("Sleep") },
                        { id: "logout", icon: "logout", label: Lang.t("Log out") },
                        { id: "reboot", icon: "restart_alt", label: Lang.t("Restart") },
                        { id: "poweroff", icon: "power_settings_new", label: Lang.t("Shut down") }
                    ]
                    Pressable {
                        id: choice
                        required property var modelData
                        visible: powerBtn.selected
                        readonly property bool hot: root.armed === modelData.id
                        implicitWidth: hot ? choiceLabel.implicitWidth + 52 : 40
                        implicitHeight: 40
                        color: hot ? Theme.error : Theme.surfaceContainerHighest
                        restRadius: Theme.cornerFull
                        Behavior on implicitWidth { Spring {} }
                        Behavior on color { Tint {} }
                        onClicked: root.power(modelData.id)
                        Row {
                            anchors.centerIn: parent
                            spacing: 6
                            MIcon { icon: choice.modelData.icon; size: 20; color: choice.hot ? Theme.inkOnPrimary : Theme.ink; anchors.verticalCenter: parent.verticalCenter }
                            Label {
                                id: choiceLabel
                                visible: choice.hot
                                anchors.verticalCenter: parent.verticalCenter
                                text: choice.modelData.label
                                font.weight: Font.Bold
                                color: Theme.inkOnPrimary
                            }
                        }
                    }
                }
                IconBtn {
                    visible: !powerBtn.selected
                    icon: "settings"
                    size: 40
                    onClicked: Shell.openSettings()
                }
                IconBtn {
                    visible: !powerBtn.selected
                    icon: "lock"
                    size: 40
                    onClicked: Shell.lock()
                }
                IconBtn {
                    id: powerBtn
                    icon: selected ? "close" : "power_settings_new"
                    size: 40
                    tonal: true
                    onClicked: { selected = !selected; root.armed = "" }
                }
            }
        }
    }

}