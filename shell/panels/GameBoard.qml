import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Spiele (Super + G): the game library full screen on the screen in use,
// made for the sofa as much as for the desk. The game in focus fills the
// background with its hero art; its logo, when it was played and the start
// profile (Settings > Games) sit on the left with a large "Play". The
// library runs along the bottom as a carousel, the game in focus as the
// large item. Arrows or a controller move, Enter or A starts, Esc or B
// closes. The picture button chooses art: Steam's own, your own file or
// SteamGridDB (with its API key), written to Steam's own grid folder so
// Steam shows the same (see gridart.py).
Item {
    id: g
    // Open: the window shows it (reads the library, runs the controller).
    property bool open: false
    focus: open
    // Drawn scaled up on large screens: symbols render as curves (Theme.scaledUp).
    readonly property bool sharpen: true
    // How far the screen has opened (GameScreen animates it, linear).
    property real intro: 1
    // The screen rises as glass (GameScreen); on it the game in focus
    // slides in from the left and the library from the right, while the
    // glass turns solid. intro is already eased.
    // st(d, span): 0…1 of the part that starts at d and lasts span.
    function st(d, span = 0.5) {
        const t = Math.max(0, Math.min(1, (intro - d) / span))
        return 1 - Math.pow(1 - t, 2)
    }
    onOpenChanged: {
        if (!open) { warm = true; g.cool.restart() }
        if (!open) { artOpen = false; launchOpen = false; searching = false; return }
        Games.refresh()
        reset()
        forceActiveFocus()
    }
    // Back to the first recent game, at once: called when the screen has gone
    // (GameScreen), so it opens already in place instead of sliding there.
    function reset() {
        tab = "recent"; focusAt = 0; query = ""; searching = false; artOpen = false
        lane.positionViewAtBeginning()
    }

    // ---- the library ----------------------------------------------------------------
    property string tab: "recent"
    property string query: ""
    property bool searching: false
    readonly property var steam: Games.library
    readonly property var others: Games.others
    function favFirst(l) { return l.filter(x => x.fav).concat(l.filter(x => !x.fav)) }
    readonly property var base: tab === "steam" ? favFirst(steam) : tab === "other" ? favFirst(others)
        : tab === "recent" ? steam.filter(x => x.last > 0).concat(steam.filter(x => !x.last)).slice(0, 12)
        : favFirst(steam.concat(others))
    readonly property var list: query === "" ? base : steam.concat(others).filter(x => x.name.toLowerCase().includes(query.toLowerCase()))
    property int focusAt: 0
    onListChanged: focusAt = Math.max(0, Math.min(focusAt, list.length - 1))
    readonly property var cur: list.length ? list[Math.max(0, Math.min(focusAt, list.length - 1))] : null
    readonly property var tabs: [{ id: "recent", label: Lang.t("Recent"), icon: "history" }, { id: "all", label: Lang.t("All"), n: steam.length + others.length },
                                 { id: "steam", label: "Steam", n: steam.length }, { id: "other", label: Lang.t("Other"), n: others.length }]
        .filter(t => t.n !== 0)
    function nextTab(step) {
        const at = tabs.findIndex(t => t.id === tab)
        tab = tabs[(at + step + tabs.length) % tabs.length].id
        focusAt = 0; query = ""; searching = false
    }
    // The pictures load while the screen is shown, and for a minute after
    // it closes (a quick return is instant); then they let go of their
    // memory (hero, logo and covers held some 35 MB while it was closed).
    property bool warm: false
    readonly property bool awake: open || intro > 0.001 || warm
    property Timer cool: Timer { interval: 60000; onTriggered: g.warm = false }
    function src(path) { return path && awake ? "file://" + path + "?" + Games.gridStamp : "" }
    function playedText(x) {
        if (!x || !x.last) return Lang.t("Not played yet")
        const d = Math.floor((Date.now() / 1000 - x.last) / 86400)
        return d <= 0 ? Lang.t("Played today") : d === 1 ? Lang.t("Played yesterday") : Lang.t("Played %1 days ago", d)
    }
    function play() {
        if (!cur) return
        if (cur.kind === "steam") Games.play(cur)
        else { Apps.used(cur.entry); Apps.launch(cur.entry) }
        Shell.close()
    }
    // A Steam game: its launch options; anything else: the profile settings.
    function profile() { if (cur && cur.kind === "steam") launch.show(); else Shell.openSettings("games") }
    function back() {
        if (artOpen) artOpen = false
        else if (launchOpen) { if (!launch.working) launchOpen = false }
        else if (searching) { searching = false; query = ""; forceActiveFocus() }
        else Shell.close()
    }
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: g.open }

    Keys.onPressed: event => {
        const k = event.key
        if (k === Qt.Key_Escape) back()
        else if (artOpen) return
        else if (launchOpen) { if (k === Qt.Key_Return || k === Qt.Key_Enter) launch.set(); else return }
        else if (k === Qt.Key_Left) focusAt = Math.max(0, focusAt - 1)
        else if (k === Qt.Key_Right) focusAt = Math.min(list.length - 1, focusAt + 1)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) play()
        else if (k === Qt.Key_Backtab || (k === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) nextTab(-1)
        else if (k === Qt.Key_Tab) nextTab(1)
        else if (event.text.length === 1 && event.text.trim() !== "" && !(event.modifiers & Qt.ControlModifier)) {
            searching = true; findIn.text += event.text; findIn.forceActiveFocus()
        } else return
        event.accepted = true
    }

    // A game controller, while the screen is open (pad.py).
    Process {
        running: g.open
        command: ["python3", Quickshell.shellDir + "/pad.py"]
        stdout: SplitParser {
            onRead: line => {
                const b = line.trim()
                if (g.launchOpen) {
                    if (b === "b") g.back()
                    else if (b === "a") launch.set()
                    else if (b === "x" && launch.ours) launch.reset()
                    return
                }
                if (g.artOpen) {
                    if (b === "b") g.artOpen = false
                    else if (b === "a" && art.canApply) art.apply()
                    else if (b === "left") art.move(-1)
                    else if (b === "right") art.move(1)
                    else if (b === "lb" || b === "rb") art.nextKind(b === "rb" ? 1 : -1)
                    return
                }
                if (b === "a" || b === "start") g.play()
                else if (b === "b" || b === "back") g.back()
                else if (b === "x") g.profile()
                else if (b === "y") { g.searching = !g.searching; if (g.searching) findIn.forceActiveFocus(); else { g.query = ""; g.forceActiveFocus() } }
                else if (b === "lb") g.nextTab(-1)
                else if (b === "rb") g.nextTab(1)
                else if (b === "left") g.focusAt = Math.max(0, g.focusAt - 1)
                else if (b === "right") g.focusAt = Math.min(g.list.length - 1, g.focusAt + 1)
            }
        }
    }

    // ---- background: the game in focus --------------------------------------------
    // Glass while it moves (the desktop shows through, blurred), solid when there.
    Rectangle { anchors.fill: parent; color: M3.Md.surfaceContainerLowest; opacity: 0.45 + 0.55 * g.st(0.3, 0.7) }
    // The hero art, crossfaded: the new picture loads in the back buffer
    // and fades in over the old one, which stays until it is covered (no
    // dark flash between two games). In over the glass while opening.
    Item {
        id: hero
        width: parent.width; height: Math.round(width / 3.097)
        readonly property string want: g.cur && g.cur.hero ? g.src(g.cur.hero) : g.cur && g.cur.poster ? g.src(g.cur.poster) : ""
        // which of the two shows (0: heroA, 1: heroB)
        property int front: 0
        onWantChanged: {
            // nothing to show (closed a while): both let go of their memory
            if (!want) { heroA.source = ""; heroB.source = ""; return }
            const back = front === 0 ? heroB : heroA
            if (String(back.source) === want && back.status === Image.Ready) front = 1 - front
            else back.source = want
        }
        opacity: 0.35 + 0.65 * g.st(0.15, 0.7)
        GameHero { id: heroA; on: hero.front === 0; onReady: if (String(source) === hero.want) hero.front = 0 }
        GameHero { id: heroB; on: hero.front === 1; onReady: if (String(source) === hero.want) hero.front = 1 }
    }
    Rectangle {   // darker to the left, where the text is
        width: parent.width; height: hero.height
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: M3.Md.alpha(M3.Md.surfaceContainerLowest, 0.92) }
            GradientStop { position: 0.45; color: M3.Md.alpha(M3.Md.surfaceContainerLowest, 0.55) }
            GradientStop { position: 1; color: M3.Md.alpha(M3.Md.surfaceContainerLowest, 0.1) }
        }
    }
    Rectangle {   // and into the floor of the carousel
        y: hero.height - 344; width: parent.width; height: 344
        gradient: Gradient {
            GradientStop { position: 0; color: "transparent" }
            GradientStop { position: 1; color: M3.Md.surfaceContainerLowest }
        }
    }

    // ---- top: title, tabs, status --------------------------------------------------
    Row {
        x: 72; y: 44
        spacing: 16
        opacity: g.st(0.1)
        transform: Translate { y: (1 - g.st(0.1)) * -16 }
        Blob { size: 56; lobes: 9; fill: M3.Md.primaryContainer; anchors.verticalCenter: parent.verticalCenter
            M3.Icon { anchors.centerIn: parent; name: "sports_esports"; size: 30; filled: true; color: M3.Md.primaryContainerInk } }
        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineMedium"; text: Lang.t("Games"); rightPadding: 20 }
        // the tabs: one connected group (LB / RB or Tab move along it)
        TabGroup {
            anchors.verticalCenter: parent.verticalCenter
            options: g.tabs
            value: g.query === "" ? g.tab : ""
            onPicked: id => { g.tab = id; g.focusAt = 0; g.query = ""; g.searching = false; g.forceActiveFocus() }
        }
    }
    Row {
        anchors { right: parent.right; rightMargin: 72 }
        y: 44; height: 56
        opacity: g.st(0.1)
        transform: Translate { y: (1 - g.st(0.1)) * -16 }
        spacing: 14
        Rectangle {
            visible: GamingMode.policy !== "off"
            anchors.verticalCenter: parent.verticalCenter
            width: gm.implicitWidth + 32; height: 52; radius: 26
            color: M3.Md.alpha(M3.Md.tertiaryContainer, 0.9)
            Row { id: gm; anchors.centerIn: parent; spacing: 10
                M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "bolt"; filled: true; size: 22; color: M3.Md.tertiaryContainerInk }
                M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: M3.Md.tertiaryContainerInk
                    text: GamingMode.policy === "always" ? Lang.t("Game mode is on") : Lang.t("Game mode starts with the game") } }
        }
        // Search: a pill that opens into a field.
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: g.searching ? 360 : 52; height: 52; radius: 26
            color: M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
            border.width: findIn.activeFocus ? 2 : 0; border.color: M3.Md.primary
            Behavior on width { NumberAnimation { duration: 250 * Motion.scale; easing.type: Easing.OutCubic } }
            M3.Icon { x: 13; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 26 }
            TextInput {
                id: findIn
                visible: g.searching
                anchors { left: parent.left; leftMargin: 52; right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter }
                color: M3.Md.surfaceInk; font.family: M3.Md.font; font.pixelSize: 18; clip: true
                onTextChanged: { g.query = text; g.focusAt = 0 }
                Keys.onReturnPressed: g.play()
                Keys.onLeftPressed: event => { if (cursorPosition === 0) { g.focusAt = Math.max(0, g.focusAt - 1) } else event.accepted = false }
                Keys.onRightPressed: event => { if (cursorPosition === text.length) { g.focusAt = Math.min(g.list.length - 1, g.focusAt + 1) } else event.accepted = false }
                Keys.onEscapePressed: { text = ""; g.searching = false; g.forceActiveFocus() }
                M3.Txt { visible: !findIn.text; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("Search games") }
            }
            MouseArea {
                visible: !g.searching
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: { g.searching = true; findIn.forceActiveFocus() }
            }
            onVisibleChanged: if (!g.searching) findIn.text = ""
        }
        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineSmall"; leftPadding: 8; rightPadding: 8
            text: Qt.formatTime(clock.date, Config.clock24h === false ? "h:mm AP" : "HH:mm") }
        M3.Interactive {
            anchors.verticalCenter: parent.verticalCenter
            width: 52; height: 52; restRadius: 26; pressedRadius: M3.Md.cornerM
            color: M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
            tip: Lang.t("Close")
            onClicked: Shell.close()
            M3.Icon { anchors.centerIn: parent; name: "close"; size: 26 }
        }
    }

    // ---- the game in focus ------------------------------------------------------------
    Column {
        id: focusCol
        x: 120; y: 150
        width: 820
        opacity: g.st(0.2)
        transform: Translate { x: (1 - g.st(0.2)) * -140 }
        spacing: 22
        Rectangle {
            width: tag.implicitWidth + 28; height: 36; radius: 18
            color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.85)
            visible: !!g.cur
            M3.Txt { id: tag; anchors.centerIn: parent; role: "labelLarge"; color: M3.Md.surfaceVariantInk
                text: !g.cur ? "" : g.cur.kind === "app" ? Lang.t("From your apps") : g.focusAt === 0 && g.tab === "recent" && g.query === "" && g.cur.last ? Lang.t("Continue playing") : "Steam" }
        }
        Item {
            width: parent.width; height: 170
            Image {
                id: logo
                anchors.left: parent.left; anchors.bottom: parent.bottom
                width: Math.min(640, parent.width); height: parent.height
                source: g.cur && g.cur.logo ? g.src(g.cur.logo) : ""
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                verticalAlignment: Image.AlignBottom
                sourceSize.width: 1280
                asynchronous: true
            }
            M3.Txt {
                visible: logo.status !== Image.Ready
                anchors.bottom: parent.bottom
                width: parent.width
                wrapMode: Text.WordWrap; maximumLineCount: 2; elide: Text.ElideRight
                font.pixelSize: 88; font.weight: Font.Bold; lineHeight: 0.95
                text: g.cur ? g.cur.name : g.query ? Lang.t("Nothing matches “%1”.", g.query) : !Games.scanned ? Lang.t("Looking for games…") : Lang.t("No games found")
            }
        }
        M3.Txt {
            role: "titleLarge"; color: M3.Md.surfaceVariantInk
            text: !g.cur ? "" : [g.playedText(g.cur), g.cur.size ? Format.bytes(g.cur.size) : "", g.cur.kind === "app" ? "" : "Steam"].filter(x => x).join("  ·  ")
        }
        // the start profile, as set in Settings > Games
        Row {
            spacing: 10
            visible: !!g.cur && g.cur.kind === "steam"
            Repeater {
                model: [{ id: "gamemode", i: "sports_esports", t: "GameMode" }, { id: "mangohud", i: "monitoring", t: "MangoHud" },
                        { id: "gamescope", i: "fit_screen", t: "Gamescope" }, { id: "lsfg", i: "auto_awesome", t: Lang.t("Frame generation %1×", Config.gameMultiplier) }]
                Rectangle {
                    id: pc
                    required property var modelData
                    readonly property bool on: Config.gameProfile.includes(modelData.id)
                    height: 44; radius: 22
                    width: pr.implicitWidth + 32
                    color: on ? M3.Md.alpha(M3.Md.secondaryContainer, 0.95) : "transparent"
                    border.width: on ? 0 : 2; border.color: M3.Md.alpha(M3.Md.outline, 0.8)
                    Row { id: pr; anchors.centerIn: parent; spacing: 8
                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: pc.on ? pc.modelData.i : "block"; size: 20; color: pc.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: pc.modelData.t; color: pc.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk } }
                }
            }
        }
        Item { width: 1; height: 6 }
        Row {
            spacing: 14
            M3.Interactive {   // the main action
                width: playRow.implicitWidth + 72; height: 84
                restRadius: 42; pressedRadius: M3.Md.cornerL
                color: M3.Md.primary; ink: M3.Md.primaryInk
                enabled: !!g.cur
                Accessible.name: Lang.t("Play")
                onClicked: g.play()
                Row { id: playRow; anchors.centerIn: parent; spacing: 14
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "play_arrow"; filled: true; size: 40; color: M3.Md.primaryInk }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 30; font.weight: Font.DemiBold; color: M3.Md.primaryInk; text: Lang.t("Play") } }
            }
            M3.Interactive {
                width: tuneRow.implicitWidth + 56; height: 84
                restRadius: 42; pressedRadius: M3.Md.cornerL
                color: M3.Md.alpha(M3.Md.secondaryContainer, 0.95); ink: M3.Md.secondaryContainerInk
                Accessible.name: Lang.t("Start profile")
                onClicked: g.profile()
                Row { id: tuneRow; anchors.centerIn: parent; spacing: 12
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "tune"; size: 30; color: M3.Md.secondaryContainerInk }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; font.pixelSize: 24; font.weight: Font.Medium; color: M3.Md.secondaryContainerInk; text: Lang.t("Start profile") } }
            }
            Repeater {
                model: [{ i: "favorite", t: Lang.t("Favourite") }, { i: "folder_open", t: Lang.t("Open the game folder") }, { i: "imagesmode", t: Lang.t("Choose pictures") }]
                M3.Interactive {
                    id: sb
                    required property var modelData
                    required property int index
                    visible: index === 0 ? !!g.cur : !!g.cur && g.cur.kind === "steam" && (index !== 1 || !!g.cur.dir)
                    width: 84; height: 84; restRadius: 42; pressedRadius: M3.Md.cornerL
                    readonly property bool on: index === 0 && !!g.cur && g.cur.fav
                    color: on ? M3.Md.alpha(M3.Md.tertiaryContainer, 0.95) : M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.85)
                    tip: modelData.t
                    onClicked: {
                        if (index === 0) Apps.toggleFavGame(g.cur.key)
                        else if (index === 1) Apps.openUrl("file://" + g.cur.dir)
                        else art.show()
                    }
                    M3.Icon { anchors.centerIn: parent; name: sb.modelData.i; size: 32; filled: sb.on; color: sb.on ? M3.Md.tertiaryContainerInk : M3.Md.surfaceInk }
                }
            }
        }
    }

    // ---- the library: a carousel, the game in focus as the large item ---------------------
    M3.Txt { x: 120; y: g.height - 510; role: "titleLarge"; opacity: g.st(0.25)
        text: g.query ? Lang.t("Search: %1", g.query) : ({ recent: Lang.t("Recently played"), all: Lang.t("All games"), steam: "Steam", other: Lang.t("From your apps") })[g.tab] }
    M3.Txt { anchors.right: parent.right; anchors.rightMargin: 120; y: g.height - 506; role: "titleMedium"; color: M3.Md.surfaceVariantInk; opacity: g.st(0.25)
        text: g.list.length ? Lang.t("%1 of %2", Math.min(g.focusAt, g.list.length - 1) + 1, g.list.length) : "" }
    ListView {
        id: lane
        // Room above and below the cards for the focus ring of the large one.
        x: 0; y: g.height - 476; width: parent.width; height: 404
        orientation: ListView.Horizontal
        spacing: 18
        clip: true
        readonly property real small: 184
        readonly property real big: 252
        model: g.list
        currentIndex: g.focusAt
        highlightRangeMode: ListView.StrictlyEnforceRange
        preferredHighlightBegin: 120
        preferredHighlightEnd: 120 + big
        // instant while the screen opens or closes, so the cards do not scroll then
        highlightMoveDuration: g.intro < 1 ? 0 : 400 * Motion.scale
        cacheBuffer: 1600
        onCurrentIndexChanged: if (currentIndex !== g.focusAt && currentIndex >= 0) g.focusAt = currentIndex
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool on: index === g.focusAt
            width: on ? lane.big : lane.small
            height: lane.height
            // the library slides in from the right, the cards a little apart;
            // once the screen is open nothing of that is worked out any more
            readonly property real enter: g.intro >= 1 ? 1 : g.st(0.25 + 0.2 * Math.max(0, Math.min(1, (x - lane.contentX) / Math.max(1, lane.width))))
            opacity: enter
            transform: Translate { x: (1 - cell.enter) * (320 + cell.x * 0.15) }
            Behavior on width { NumberAnimation { duration: 400 * Motion.scale; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasizedDecelerate } }
            // The card keeps the large size and is scaled down: growing and
            // shrinking then never redraws its rounded picture (a layer).
            M3.Interactive {
                id: cv
                width: lane.big
                height: width * 1.5   // Steam's library capsule, 600 × 900
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 10
                transformOrigin: Item.BottomLeft
                scale: cell.width / lane.big
                restRadius: (cell.on ? M3.Md.cornerXXL : M3.Md.cornerXL) * lane.big / Math.max(1, cell.width)
                pressedRadius: M3.Md.cornerL * lane.big / Math.max(1, cell.width)
                color: M3.Md.surfaceContainerHigh
                opacity: cell.index < g.focusAt ? 0.35 : 1
                Behavior on opacity { NumberAnimation { duration: 250 * Motion.scale } }
                Accessible.name: cell.modelData.name
                onClicked: { if (cell.on) g.play(); else g.focusAt = cell.index; g.forceActiveFocus() }
                Item {
                    anchors.fill: parent
                    layer.enabled: true
                    layer.effect: M3.RoundMask { radius: cv.radius }
                    Image {
                        id: poster
                        anchors.fill: parent
                        source: g.src(cell.modelData.poster)
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 600
                        asynchronous: true
                    }
                    Column {
                        visible: poster.status !== Image.Ready
                        anchors.centerIn: parent
                        width: parent.width - 32
                        spacing: 14
                        Image { anchors.horizontalCenter: parent.horizontalCenter; width: 72; height: 72; sourceSize: Qt.size(256, 256)
                            source: cell.modelData.icon ? Quickshell.iconPath(cell.modelData.icon, true) : "" }
                        M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "titleMedium"; text: cell.modelData.name }
                    }
                }
                M3.Icon {
                    visible: cell.modelData.fav
                    anchors { right: parent.right; top: parent.top; margins: 12 }
                    name: "favorite"; filled: true; size: 22; color: M3.Md.tertiary
                }
                Rectangle {
                    anchors.fill: parent; anchors.margins: -8
                    radius: cv.radius + 8
                    color: "transparent"
                    border.width: cell.on ? 5 : 0
                    border.color: M3.Md.primary
                }
            }
        }
    }

    // ---- what the buttons do ----------------------------------------------------------
    // One row for the keyboard and the controller alike.
    KeyHints {
        x: 120; y: g.height - 60
        opacity: g.st(0.3)
        hints: [{ keys: ["←", "→"], label: Lang.t("Choose") }, { keys: ["Enter", "A"], label: Lang.t("Play") },
                { keys: ["X"], label: Lang.t("Start profile") }, { keys: ["Y"], label: Lang.t("Search") },
                { keys: ["Tab", "LB", "RB"], label: Lang.t("Tabs") }, { keys: ["Esc", "B"], label: Lang.t("Close") }]
    }

    // ---- choosing art (the picture button): Steam, your own, SteamGridDB -------------------
    property bool artOpen: false
    Rectangle {
        anchors.fill: parent; color: M3.Md.scrim
        opacity: g.artOpen || g.launchOpen ? 0.55 : 0; visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 250 * Motion.scale } }
        MouseArea { anchors.fill: parent; onClicked: g.back() }
    }
    Rectangle {
        id: art
        objectName: "art"
        visible: g.artOpen
        x: 120; y: Math.max(120, g.height - 900)
        width: parent.width - 240; height: 840
        radius: 44
        color: M3.Md.surfaceContainerLow
        MouseArea { anchors.fill: parent }

        property string kind: "cover"
        property var picks: []          // SteamGridDB results for this kind
        property string pick: ""        // "steam", a URL, a local file, or "" (as it is)
        property bool gridKey: false
        property string error: ""
        property var styles: []
        property bool animated: false
        property bool safe: true
        readonly property var game: g.cur
        // Steam's own picture, before anything you chose.
        readonly property var steamOwn: game ? (Games.steam.find(x => x.id === game.id) || {}) : ({})
        readonly property var kinds: ({
            cover: { w: 200, h: 300, label: Lang.t("Cover"), own: steamOwn.poster || "", size: "600 × 900" },
            hero: { w: 520, h: 168, label: Lang.t("Background"), own: steamOwn.hero || "", size: "3840 × 1240" },
            logo: { w: 320, h: 170, label: Lang.t("Logo"), own: steamOwn.logo || "", size: Lang.t("any, transparent") },
            icon: { w: 160, h: 160, label: Lang.t("Icon"), own: "", size: "256 × 256" }
        })
        readonly property var k: kinds[kind]
        readonly property string chosen: game ? ((Games.grid[game.id] || {})[kind] || "") : ""
        readonly property bool mine: !!game && (Games.gridMine[game.id] || []).includes(kind)
        readonly property bool canApply: pick !== "" && !busy.running
        onKindChanged: { pick = ""; find() }
        onGameChanged: if (g.artOpen) { pick = ""; find() }

        function show() { if (!g.cur || g.cur.kind !== "steam") return; g.artOpen = true; pick = ""; error = ""; keyCheck.running = true }
        function nextKind(step) { const o = ["cover", "hero", "logo", "icon"]; kind = o[(o.indexOf(kind) + step + 4) % 4] }
        // Left and right walk Steam's own, the results, then your own file.
        function move(step) {
            const order = ["steam"].concat(picks.map(p => p.url))
            const at = order.indexOf(pick)
            pick = order[Math.max(0, Math.min(order.length - 1, at + step))]
        }
        function filters() {
            const f = styles.slice()
            if (animated) f.push("animated")
            if (!safe) f.push("nsfw")
            return f
        }
        function find() {
            picks = []; error = ""
            if (!gridKey || !game) return
            finder.running = false
            finder.command = ["python3", Quickshell.shellDir + "/gridart.py", "find", kind, String(game.id)].concat(filters())
            finder.running = true
        }
        function apply() {
            if (!canApply || !game) return
            busy.command = pick === "steam"
                ? ["python3", Quickshell.shellDir + "/gridart.py", "reset", String(game.id), kind]
                : ["python3", Quickshell.shellDir + "/gridart.py", "set", kind, String(game.id), pick]
            busy.running = true
        }
        function resetAll() {
            if (!game) return
            busy.command = ["python3", Quickshell.shellDir + "/gridart.py", "reset", String(game.id)]
            busy.running = true
        }
        Process {
            id: keyCheck
            command: ["python3", Quickshell.shellDir + "/keys.py", "has", "steamgriddb"]
            stdout: StdioCollector { onStreamFinished: { art.gridKey = text.trim() === "yes"; art.find() } }
        }
        Process {
            id: finder
            stdout: StdioCollector {
                onStreamFinished: {
                    try { const d = JSON.parse(text); art.error = d.error || ""; art.picks = d.items || []; if (d.error === "nokey") art.gridKey = false }
                    catch (e) { art.error = "network" }
                }
            }
        }
        Process {
            id: busy
            stdout: StdioCollector {
                onStreamFinished: {
                    try { const d = JSON.parse(text); art.error = d.error || "" } catch (e) { art.error = "network" }
                    Games.refreshGrid()
                    if (!art.error) art.pick = ""
                }
            }
        }
        Process {
            id: ownFile
            command: [...Apps.cleanEnv, "zenity", "--file-selection", "--title=" + Lang.t("Choose a picture"),
                "--file-filter=" + Lang.t("Pictures") + " | *.png *.jpg *.jpeg *.webp *.PNG *.JPG *.JPEG *.WEBP"]
            stdout: StdioCollector { onStreamFinished: { const p = text.trim(); if (p) art.pick = p } }
        }

        Row {
            x: 40; y: 36
            spacing: 16
            Blob { size: 56; lobes: 6; fill: M3.Md.secondaryContainer; anchors.verticalCenter: parent.verticalCenter
                M3.Icon { anchors.centerIn: parent; name: "imagesmode"; size: 28; color: M3.Md.secondaryContainerInk } }
            Column { anchors.verticalCenter: parent.verticalCenter
                M3.Txt { role: "headlineSmall"; text: Lang.t("Pictures for %1", art.game ? art.game.name : "") }
                M3.Txt { role: "bodyLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("Steam, your own or from the SteamGridDB community") } }
        }
        M3.Segmented {
            anchors.right: parent.right; anchors.rightMargin: 40; y: 44
            value: art.kind
            options: [{ id: "cover", label: Lang.t("Cover"), icon: "crop_portrait" }, { id: "hero", label: Lang.t("Background"), icon: "panorama" },
                      { id: "logo", label: Lang.t("Logo"), icon: "title" }, { id: "icon", label: Lang.t("Icon"), icon: "apps" }]
            onPicked: id => art.kind = id
        }
        Flow {
            x: 40; y: 128; width: parent.width - 80
            spacing: 8
            M3.Chip { text: Lang.t("All styles"); selected: art.styles.length === 0; onClicked: { art.styles = []; art.find() } }
            Repeater {
                model: [{ id: "official", t: Lang.t("Official") }, { id: "alternate", t: Lang.t("Alternative") }, { id: "material", t: "Material" }, { id: "no_logo", t: Lang.t("Without logo") }]
                M3.Chip {
                    required property var modelData
                    text: modelData.t
                    selected: art.styles.includes(modelData.id)
                    onClicked: { art.styles = selected ? art.styles.filter(s => s !== modelData.id) : art.styles.concat([modelData.id]); art.find() }
                }
            }
            M3.Chip { icon: "animation"; text: Lang.t("Animated"); selected: art.animated; onClicked: { art.animated = !art.animated; art.find() } }
            M3.Chip { icon: "visibility_off"; text: Lang.t("No NSFW"); selected: art.safe; onClicked: { art.safe = !art.safe; art.find() } }
        }

        // Steam's, your current choice, SteamGridDB's, your own file.
        component Slot: Column {
            id: slot
            property string img: ""
            property bool web: false
            property bool on: false
            property bool empty: false
            property string caption: ""
            property string glyph: ""
            property string label: ""
            signal picked()
            spacing: 10
            M3.Interactive {
                width: art.k.w; height: art.k.h
                restRadius: M3.Md.cornerXL; pressedRadius: M3.Md.cornerL
                color: slot.empty ? M3.Md.surfaceContainer : M3.Md.surfaceContainerHigh
                enabled: !slot.empty
                onClicked: slot.picked()
                Rectangle { anchors.fill: parent; anchors.margins: -8; radius: M3.Md.cornerXL + 8; color: "transparent"; border.width: slot.on ? 5 : 0; border.color: M3.Md.primary }
                Item {
                    anchors.fill: parent
                    visible: slot.img !== ""
                    layer.enabled: true; layer.effect: M3.RoundMask { radius: M3.Md.cornerXL }
                    Image { anchors.fill: parent; source: !slot.img ? "" : slot.web ? slot.img : "file://" + slot.img + "?" + Games.gridStamp
                        fillMode: art.kind === "logo" ? Image.PreserveAspectFit : Image.PreserveAspectCrop; sourceSize.width: 800; asynchronous: true }
                }
                Canvas {
                    visible: slot.empty
                    anchors.fill: parent
                    onPaint: { const c = getContext("2d"); c.reset(); c.setLineDash([10, 8]); c.lineWidth = 2; c.strokeStyle = M3.Md.outline; c.beginPath(); c.roundedRect(1, 1, width - 2, height - 2, 28, 28); c.stroke() }
                }
                Column {
                    visible: slot.img === "" && slot.glyph !== ""
                    anchors.centerIn: parent
                    spacing: 8
                    M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: slot.glyph; size: 40; color: slot.label ? M3.Md.primary : M3.Md.surfaceVariantInk; opacity: slot.empty ? 0.7 : 1 }
                    M3.Txt { visible: slot.label !== ""; anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; color: M3.Md.primary; text: slot.label }
                }
            }
            Row { spacing: 6
                M3.Icon { visible: slot.on; anchors.verticalCenter: parent.verticalCenter; name: "check"; size: 18; color: M3.Md.primary }
                M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; color: slot.on ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk; text: slot.caption } }
        }
        Flickable {
            x: 40; y: 196; width: parent.width - 80 - 460; height: parent.height - 196 - 120
            contentHeight: opts.height + 20
            clip: true
            Flow {
                id: opts
                x: 8; y: 8; width: parent.width - 16
                spacing: 20
                // what Steam has (selected while nothing else is chosen)
                Slot {
                    img: art.k.own; glyph: "image_not_supported"
                    on: art.pick === "steam" || (art.pick === "" && !art.chosen)
                    caption: art.k.own ? "Steam" : Lang.t("Steam has none")
                    onPicked: art.pick = art.chosen && art.mine ? "steam" : ""
                }
                Slot {
                    visible: art.chosen !== ""
                    img: art.chosen
                    on: art.pick === ""
                    caption: art.mine ? Lang.t("Chosen") : Lang.t("In Steam's grid")
                    onPicked: art.pick = ""
                }
                Repeater {
                    model: art.gridKey && art.picks.length ? art.picks : (art.kind === "icon" ? 4 : art.kind === "cover" ? 3 : 2)
                    Slot {
                        required property var modelData
                        readonly property bool real: typeof modelData === "object"
                        img: real ? modelData.thumb : ""; web: true
                        empty: !real; glyph: "cloud_download"
                        on: real && art.pick === modelData.url
                        caption: real ? (modelData.author || "SteamGridDB") : "SteamGridDB"
                        onPicked: if (real) art.pick = modelData.url
                    }
                }
                Slot {
                    readonly property bool local: art.pick !== "" && art.pick !== "steam" && !art.pick.startsWith("https://")
                    img: local ? art.pick : ""; glyph: "upload_file"
                    on: local
                    caption: local ? Lang.t("Your file") : art.k.size
                    label: Lang.t("Own file")
                    onPicked: ownFile.running = true
                }
            }
        }
        // set up SteamGridDB
        Rectangle {
            anchors.right: parent.right; anchors.rightMargin: 40; y: 196
            width: 420; height: setup.height + 56
            radius: M3.Md.cornerXL
            color: art.gridKey && !art.error ? M3.Md.surfaceContainer : M3.Md.tertiaryContainer
            Column {
                id: setup
                x: 28; y: 28; width: parent.width - 56
                spacing: 14
                readonly property color ink: art.gridKey && !art.error ? M3.Md.surfaceInk : M3.Md.tertiaryContainerInk
                Blob { size: 56; lobes: 9; fill: art.gridKey && !art.error ? M3.Md.primaryContainer : M3.Md.tertiary
                    M3.Icon { anchors.centerIn: parent; name: art.gridKey && !art.error ? "cloud_done" : "key"; size: 28; color: art.gridKey && !art.error ? M3.Md.primaryContainerInk : M3.Md.tertiaryInk } }
                M3.Txt { role: "titleLarge"; color: setup.ink
                    text: !art.gridKey ? Lang.t("Set up SteamGridDB") : art.error ? Lang.t("SteamGridDB is not answering") : finder.running ? Lang.t("Searching…") : Lang.t("%1 pictures on SteamGridDB", art.picks.length) }
                M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: setup.ink
                    text: !art.gridKey ? Lang.t("A free API key (steamgriddb.com › Profile › Preferences › API) brings covers, backgrounds, logos and icons from the community here – also for games outside Steam.")
                        : art.error === "denied" ? Lang.t("SteamGridDB did not accept the key. Check it in Settings › Games.")
                        : art.error === "nosteam" ? Lang.t("Steam's user folder was not found. Start Steam once and sign in.")
                        : art.error ? Lang.t("Check the connection and try again.")
                        : Lang.t("Pictures by the community. Picked ones are downloaded once and kept in Steam's grid folder.") }
                M3.Button { visible: !art.gridKey || art.error === "denied"; variant: "filled"; icon: "settings"; text: Lang.t("In Settings › Games"); onClicked: Shell.openSettings("games") }
            }
        }
        M3.Txt {
            x: 40; anchors.bottom: parent.bottom; anchors.bottomMargin: 48
            width: parent.width - 560; wrapMode: Text.WordWrap
            role: "bodyMedium"; color: M3.Md.surfaceVariantInk
            text: Lang.t("Chosen pictures go into Steam's own grid folder – Steam then shows the same (after it restarts).")
        }
        Row {
            anchors { right: parent.right; rightMargin: 40; bottom: parent.bottom; bottomMargin: 36 }
            spacing: 10
            M3.Button { variant: "text"; size: "medium"; text: Lang.t("Reset to Steam"); enabled: !!art.game && (Games.gridMine[art.game.id] || []).length > 0 && !busy.running; onClicked: art.resetAll() }
            M3.Button { variant: "filled"; size: "medium"; icon: "check"; text: Lang.t("Apply"); enabled: art.canApply; onClicked: art.apply() }
        }
    }

    // ---- the start profile written into Steam's launch options (launchopts.py) ----------
    property bool launchOpen: false
    Rectangle {
        id: launch
        objectName: "launch"
        visible: g.launchOpen
        width: 1040; height: lcol.implicitHeight + 112
        anchors.centerIn: parent
        radius: 44
        color: M3.Md.surfaceContainerLow
        MouseArea { anchors.fill: parent }

        readonly property var game: g.cur
        property string now: ""          // what Steam has for the game
        property bool ours: false        // Voidline wrote it
        property bool running: false     // Steam is open (it is closed for the write)
        property bool loaded: false
        property string error: ""
        property bool done: false
        readonly property bool working: run.running
        readonly property string want: Games.profileOptions
        // What will be written: Steam's options, edited here or replaced by the profile.
        readonly property string text: field.text.trim()
        readonly property bool same: loaded && now === text

        function show() { if (!game) return; g.launchOpen = true; error = ""; done = false; field.text = ""; load() }
        function load() {
            if (!game) return
            loaded = false
            look.command = ["python3", Quickshell.shellDir + "/launchopts.py", "get", game.id]
            look.running = true
        }
        function set() {
            if (!game || run.running || same || !loaded) return
            error = ""; done = false
            run.command = ["python3", Quickshell.shellDir + "/launchopts.py", "set", game.id, text, "--close"]
            run.running = true
        }
        function reset() {
            if (!game || run.running || !ours) return
            error = ""; done = false
            run.command = ["python3", Quickshell.shellDir + "/launchopts.py", "reset", game.id, "--close"]
            run.running = true
        }
        onGameChanged: if (g.launchOpen) { error = ""; done = false; load() }
        Process {
            id: look
            stdout: StdioCollector {
                onStreamFinished: {
                    let d = {}
                    try { d = JSON.parse(text) } catch (e) { d = { error: "nosteam" } }
                    launch.now = d.options || ""; launch.ours = !!d.ours; launch.running = !!d.running
                    launch.error = d.error || ""; launch.loaded = !d.error
                    field.text = launch.now
                }
            }
        }
        Process {
            id: run
            stdout: StdioCollector {
                onStreamFinished: {
                    let d = {}
                    try { d = JSON.parse(text) } catch (e) { d = { error: "write" } }
                    launch.error = d.error || ""
                    launch.done = !d.error
                    launch.load()
                }
            }
        }

        Column {
            id: lcol
            x: 56; y: 56; width: parent.width - 112
            spacing: 20
            Row {
                spacing: 20
                Blob { size: 64; lobes: 9; fill: M3.Md.secondaryContainer
                    M3.Icon { anchors.centerIn: parent; name: "tune"; size: 32; color: M3.Md.secondaryContainerInk } }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    M3.Txt { role: "headlineSmall"; text: Lang.t("Start profile") }
                    M3.Txt { role: "bodyLarge"; color: M3.Md.surfaceVariantInk; text: launch.game ? launch.game.name : "" }
                }
            }
            // Steam's launch options, to edit right here.
            Rectangle {
                width: parent.width; height: 112
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainerHighest
                border.width: field.activeFocus ? 3 : 0; border.color: M3.Md.primary
                M3.Txt { x: 24; y: 18; role: "labelLarge"; color: field.activeFocus ? M3.Md.primary : M3.Md.surfaceVariantInk; text: Lang.t("Launch options in Steam") }
                TextInput {
                    id: field
                    x: 24; y: 52; width: parent.width - 48; height: 40
                    verticalAlignment: TextInput.AlignVCenter
                    clip: true
                    enabled: launch.loaded && !launch.working
                    font.family: "monospace"; font.pixelSize: 20
                    color: M3.Md.surfaceInk
                    selectionColor: M3.Md.primary; selectedTextColor: M3.Md.primaryInk
                    Keys.onReturnPressed: launch.set()
                    Keys.onEnterPressed: launch.set()
                    Keys.onEscapePressed: { g.back(); g.forceActiveFocus() }
                    M3.Txt { visible: !parent.text && !parent.activeFocus; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                        text: launch.loaded ? Lang.t("None – the game starts as it is") : "…" }
                }
            }
            // The start profile from the settings, to take over with one press.
            Rectangle {
                width: parent.width
                height: pcol.implicitHeight + 40
                radius: M3.Md.cornerXL
                color: M3.Md.secondaryContainer
                Column {
                    id: pcol
                    x: 24; y: 20; width: parent.width - 48 - useBtn.width - 16
                    spacing: 8
                    M3.Txt { role: "labelLarge"; color: M3.Md.secondaryContainerInk; text: Lang.t("Your start profile") }
                    Text { width: parent.width; text: launch.want; wrapMode: Text.WrapAnywhere
                        font.family: "monospace"; font.pixelSize: 18; color: M3.Md.secondaryContainerInk }
                }
                M3.Button {
                    id: useBtn
                    anchors.right: parent.right; anchors.rightMargin: 20; anchors.verticalCenter: parent.verticalCenter
                    variant: "filled"; size: "small"; icon: "arrow_upward"; text: Lang.t("Use")
                    enabled: launch.loaded && field.text.trim() !== launch.want
                    onClicked: field.text = launch.want
                }
            }
            M3.Txt {
                width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"
                color: launch.error ? M3.Md.error : M3.Md.surfaceVariantInk
                text: launch.working ? (launch.running ? Lang.t("Closing Steam, writing, starting Steam again…") : Lang.t("Writing…"))
                    : launch.error === "steamclose" ? Lang.t("Steam did not close. Close it yourself and try again.")
                    : launch.error === "nosteam" ? Lang.t("No Steam account found on this computer.")
                    : launch.error === "game" ? Lang.t("Steam has no settings for this game yet. Start it once from Steam, then try again.")
                    : launch.error === "playing" ? Lang.t("A game is running. Close it first – closing Steam would end it.")
                    : launch.error === "notours" ? Lang.t("These options were not set by Voidline.")
                    : launch.error ? Lang.t("That did not work (%1).", launch.error)
                    : launch.done ? Lang.t("Done. Steam starts the game with these options from now on.")
                    : launch.same ? Lang.t("Edit the options above or take your start profile.")
                    : launch.running ? Lang.t("Steam only reads these options when it starts: it is closed for a moment and started again. Downloads pause meanwhile.")
                    : Lang.t("Steam is closed, so the options are written straight away.")
            }
            Item { width: 1; height: 4 }
            Row {
                anchors.right: parent.right
                spacing: 12
                M3.Button { variant: "text"; size: "medium"; icon: "settings"; text: Lang.t("Change the profile"); onClicked: Shell.openSettings("games") }
                M3.Button { visible: launch.ours; variant: "tonal"; size: "medium"; icon: "undo"; text: Lang.t("Back to before")
                    enabled: !launch.working; onClicked: launch.reset() }
                M3.Button { variant: "filled"; size: "medium"; icon: "check"
                    text: launch.running ? Lang.t("Close Steam and save") : Lang.t("Save")
                    enabled: launch.loaded && !launch.same && !launch.working; onClicked: launch.set() }
            }
        }
    }
}
