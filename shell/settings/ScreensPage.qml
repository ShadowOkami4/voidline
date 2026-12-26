import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets
import qs.screens as Gallery

// Settings > Styles > Shell screens: every screen around the desktop –
// welcome, lock, login, games, wallpaper, notifications, dialogs, sharing,
// the switcher, menus, panels and the shortcut overview – each at full size
// (1920 × 1200) scaled into the page, with what drives it.
//
// The previews are pictures (screens/, from the Settings prototype): they
// take no input except the welcome screen's, whose choices stay inside the
// picture, and every password field in them is only drawn. Where it is safe,
// "Show it" opens the real screen (the lock screen as its preview: nothing
// is locked, nothing typed is checked).
ColumnLayout {
    id: page
    spacing: 24

    // the intro's clock: plays on its own, or is scrubbed
    property real playT: 0
    readonly property real t: playT
    NumberAnimation on playT { id: play; from: 0; to: 6.2; duration: 6200; running: Gallery.Proto.screen === "welcome" }
    function replay() { play.restart() }
    function skip() { play.stop(); playT = 6.2 }

    // Another page can ask for one screen (Shell.screensPick).
    Component.onCompleted: {
        const want = Shell.screensPick
        if (want && all.some(x => x.id === want)) Gallery.Proto.screen = want
        Shell.screensPick = ""
        if (Gallery.Proto.screen === "welcome") replay()
    }
    Connections {
        target: Shell
        function onScreensPickChanged() {
            const want = Shell.screensPick
            if (!want || !page.all.some(x => x.id === want)) return
            Gallery.Proto.screen = want
            Shell.screensPick = ""
            if (want === "welcome") page.replay()
        }
    }

    // The login screen's size: scale= in the installed theme's theme.conf.user,
    // written as root by sddm-scale.sh (pkexec asks for the password).
    readonly property string loginTheme: "/usr/share/sddm/themes/voidline"
    readonly property real loginScale: {
        const m = (loginUser.text() || "").match(/^\s*scale\s*=\s*([0-9.]+)/m)
        const v = m ? parseFloat(m[1]) : 1
        return v >= 0.5 && v <= 2 ? v : 1
    }
    property real loginPick: -1         // the slider's value until it is applied
    property string loginNote: ""
    FileView {
        id: loginUser
        path: page.loginTheme + "/theme.conf.user"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
    }
    FileView { id: loginMain; path: page.loginTheme + "/Main.qml"; printErrors: false }
    readonly property bool loginInstalled: loginMain.loaded
    Process {
        id: loginApply
        stderr: StdioCollector { id: loginErr }
        onExited: code => {
            page.loginNote = code === 0 ? Lang.t("Saved. You see it at the next login.")
                : code === 126 || code === 127 ? "" : (loginErr.text.trim() || Lang.t("That did not work."))
            if (code === 0) { loginUser.reload(); page.loginPick = -1 }
        }
    }
    function applyLogin() {
        if (loginApply.running || loginPick < 0) return
        loginNote = ""
        loginApply.command = ["pkexec", "sh", Quickshell.shellDir + "/sddm-scale.sh", String(Math.round(loginPick * 100))]
        loginApply.running = true
    }

    function keysOf(id) { const c = Keybinds.combo(id); return c.length > 0 ? Keybinds.parts(c).join(" + ") : "" }
    // Every screen around the desktop, grouped as they are met.
    readonly property var groups: [
        { label: Lang.t("Start and lock"), items: [
            { id: "welcome", label: Lang.t("Welcome"), icon: "waving_hand", file: "WelcomeMock.qml",
              show: () => Shell.welcome(),
              text: Lang.t("On the first start: the logo intro from the showcase. Then the logo moves up and the four questions come under it – layout, dark theme, size, the most important keys. Any key or a click skips the intro.") },
            { id: "lock", label: Lang.t("Lock screen"), icon: "lock", file: "LockMock.qml",
              show: () => Shell.lockPreview(),
              text: Lang.t("The lock screen with the widgets from the widget page. The password field here is only a picture. Show it opens the lock screen's preview: nothing is locked and nothing typed is checked; Esc closes it.") },
            { id: "login", label: Lang.t("Login (SDDM)"), icon: "login", file: "LoginMock.qml",
              text: Lang.t("The login screen for SDDM. It cannot use the shell's files: colours come only from accent= in theme.conf, shapes and motion live in the theme itself. Install it with ./install.sh --sddm. Its size follows the screen and is a little smaller on a laptop; Size changes it from there (100 % is automatic) and asks for your password.") }] },
        { label: Lang.t("New"), items: [
            { id: "games", label: Lang.t("Games"), keys: "games", icon: "sports_esports", file: "GameLauncherMock.qml",
              show: () => Shell.toggle("games"),
              text: Lang.t("Opens the games full screen on the screen with the pointer. The game in focus fills the background; on the left its logo, when it was last played and its launch profile from Settings › Games; below, the library as a carousel. Arrows or a controller choose, Enter or A starts, Esc or B closes. The picture button chooses art: Steam, your own file or SteamGridDB (with your own API key, also for games outside Steam).") },
            { id: "walls", label: Lang.t("Wallpaper"), keys: "walls", icon: "wallpaper", file: "WallPickerMock.qml",
              show: () => Shell.toggle("walls"),
              text: Lang.t("A sheet over the bottom edge; the desktop stays visible and shows the chosen wallpaper at once. Top right the screens in their arrangement: one, several or all. On the right the colours from the picture. Clicking a picture tries it; only Apply changes something. The Workshop tab searches Wallpaper Engine's Steam Workshop: your subscriptions from disk, search with a Steam Web API key, subscribing through Steam, only content for everyone.") }] },
        { label: Lang.t("Notices and dialogs"), items: [
            { id: "hints", label: Lang.t("Notifications & OSD"), icon: "notifications", file: "HintsMock.qml",
              text: Lang.t("Notifications top right as a stack, grouped by app, replies right in the card. Volume, brightness and switches (microphone, caps lock) as one pill at the bottom in the middle. The notice after the shell reloads stays a small bar bottom left and does not land in the history.") },
            { id: "dialogs", label: Lang.t("Dialogs"), icon: "dialogs", file: "DialogsMock.qml",
              text: Lang.t("The system's three questions in the same layout: shape symbol, question, the essentials, two buttons. Password prompt (polkit), open with, pairing Bluetooth. The password field is only a picture.") },
            { id: "share", label: Lang.t("Share the screen"), icon: "screen_share", file: "ShareMock.qml",
              text: Lang.t("When an app wants the screen: screens in their real arrangement, windows as live previews, or an area. Notifications can stay hidden while sharing. Whether sound and the pointer are shared is the asking app's choice, not the picker's.") }] },
        { label: Lang.t("Windows and panels"), items: [
            { id: "switcher", label: Lang.t("Window switcher"), keys: "switcher", icon: "tab", file: "SwitcherMock.qml",
              show: () => Shell.switcher(),
              text: Lang.t("All windows of all workspaces as previews, grouped by workspace. Typing filters, Del closes, a number sends the window to that workspace.") },
            { id: "menus", label: Lang.t("Menus"), icon: "menu_open", file: "MenusMock.qml",
              text: Lang.t("The small menus at the edge: arrange the window (Super + Z), a workspace (right click on a dot), a tray icon's menu and the Wi-Fi menu of quick settings.") },
            { id: "panels", label: Lang.t("Calendar, clipboard, emoji"), icon: "calendar_month", file: "PanelsMock.qml",
              text: Lang.t("The bar's panels: calendar with events (click the clock), clipboard and emoji. All three with a search field on top and large targets.") },
            { id: "keys", label: Lang.t("Keys & keyboard"), keys: "keys", icon: "keyboard", file: "KeysMock.qml",
              show: () => Shell.toggle("keys"),
              text: Lang.t("The shortcut overview by topic in cards, keys as caps. Below it the on-screen keyboard: it never takes the focus, windows move up for it.") }] }
    ]
    readonly property var all: groups.reduce((a, gr) => a.concat(gr.items), [])
    readonly property var cur: all.find(x => x.id === Gallery.Proto.screen) || all[0]

    // ---- the picture ----
    ClippingRectangle {
        id: frame
        Layout.fillWidth: true
        Layout.preferredHeight: width * 10 / 16
        radius: M3.Md.cornerXL
        color: "#08070c"
        Loader {
            id: mock
            width: 1920; height: 1200
            scale: frame.width / 1920
            transformOrigin: Item.TopLeft
            // Only the welcome screen takes clicks (its choices stay in the picture).
            enabled: Gallery.Proto.screen === "welcome"
            source: Qt.resolvedUrl("../screens/" + page.cur.file)
            Binding { target: mock.item; property: "t"; value: page.t; when: Gallery.Proto.screen === "welcome" && mock.status === Loader.Ready }
            Connections {
                target: Gallery.Proto.screen === "welcome" ? mock.item : null
                ignoreUnknownSignals: true
                function onSkip() { page.skip() }
                function onReplay() { page.replay() }
            }
        }
        // Nothing in the other pictures reacts to the pointer.
        MouseArea { anchors.fill: parent; visible: !mock.enabled; acceptedButtons: Qt.AllButtons; hoverEnabled: true; onWheel: wheel => wheel.accepted = false }
    }

    // ---- which screen ----
    Rectangle {
        Layout.fillWidth: true
        Layout.preferredHeight: pick.height + 40
        radius: M3.Md.cornerXL
        color: M3.Md.surfaceContainerLow
        Column {
            id: pick
            x: 20; y: 20; width: parent.width - 40
            spacing: 14
            Repeater {
                model: page.groups
                Row {
                    id: group
                    required property var modelData
                    width: pick.width
                    spacing: 16
                    M3.Txt { width: 190; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: group.modelData.label; wrapMode: Text.Wrap }
                    Flow {
                        width: parent.width - 206
                        spacing: 8
                        Repeater {
                            model: group.modelData.items
                            M3.Chip {
                                required property var modelData
                                readonly property string keys: modelData.keys ? page.keysOf(modelData.keys) : ""
                                icon: modelData.icon
                                text: modelData.label + (keys.length > 0 ? "  ·  " + keys : "")
                                selected: Gallery.Proto.screen === modelData.id
                                onClicked: { Gallery.Proto.screen = modelData.id; if (modelData.id === "welcome") page.replay() }
                            }
                        }
                    }
                }
            }
        }
    }

    // ---- what the picture shows, and the real thing ----
    Flow {
        Layout.fillWidth: true
        spacing: 16
        M3.Button { visible: Gallery.Proto.screen === "welcome"; variant: "tonal"; icon: "replay"; text: Lang.t("Play the intro"); onClicked: page.replay() }
        M3.Segmented {
            visible: Gallery.Proto.screen === "walls"
            options: [{ id: "all", label: Lang.t("Choice") }, { id: "workshop", label: Lang.t("Workshop") }]
            value: Gallery.Proto.wallTab === "workshop" ? "workshop" : "all"
            onPicked: id => Gallery.Proto.wallTab = id
        }
        M3.Segmented {
            visible: Gallery.Proto.screen === "games"
            options: [{ id: "library", label: Lang.t("Library") }, { id: "art", label: Lang.t("Choose art (SteamGridDB)") }]
            value: Gallery.Proto.gameArt ? "art" : "library"
            onPicked: id => Gallery.Proto.gameArt = id === "art"
        }
        M3.Segmented {
            visible: Gallery.Proto.screen === "login"
            options: [{ id: "rest", label: Lang.t("Resting") }, { id: "ask", label: Lang.t("Signing in") }]
            value: Gallery.Proto.loginAsk ? "ask" : "rest"
            onPicked: id => Gallery.Proto.loginAsk = id === "ask"
        }
        M3.Button {
            visible: !!page.cur.show
            variant: "filled"; icon: "open_in_new"
            text: Lang.t("Show it")
            onClicked: page.cur.show()
        }
    }

    // the login screen's size, for the installed theme
    RowLayout {
        visible: Gallery.Proto.screen === "login" && page.loginInstalled
        Layout.fillWidth: true
        spacing: 16
        M3.Txt { Layout.preferredWidth: 90; role: "labelLarge"; text: Lang.t("Size") }
        M3.Slider {
            Layout.fillWidth: true
            // 50 to 150 %, in steps of 5
            value: ((page.loginPick >= 0 ? page.loginPick : page.loginScale) - 0.5)
            step: 0.05
            labelOf: v => Math.round((0.5 + v) * 100) + " %"
            onMoved: v => page.loginPick = Math.round((0.5 + v) * 20) / 20
        }
        M3.Button {
            variant: "filled"; icon: "check"
            text: Lang.t("Apply")
            enabled: page.loginPick >= 0 && Math.abs(page.loginPick - page.loginScale) > 0.001 && !loginApply.running
            onClicked: page.applyLogin()
        }
    }
    M3.Txt {
        visible: Gallery.Proto.screen === "login" && page.loginNote.length > 0
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        role: "bodyMedium"; color: M3.Md.surfaceVariantInk
        text: page.loginNote
    }

    // the intro's timeline, to scrub through it
    RowLayout {
        visible: Gallery.Proto.screen === "welcome"
        Layout.fillWidth: true
        spacing: 16
        M3.Txt { Layout.preferredWidth: 90; role: "labelLarge"; text: page.t.toFixed(1) + " s" }
        M3.Slider {
            Layout.fillWidth: true
            value: Math.min(1, page.t / 6.2)
            step: 0.01
            labelOf: v => (v * 6.2).toFixed(1) + " s"
            onMoved: v => { play.stop(); page.playT = v * 6.2 }
        }
    }

    M3.Txt {
        Layout.fillWidth: true
        wrapMode: Text.WordWrap
        role: "bodyMedium"; color: M3.Md.surfaceVariantInk
        text: page.cur.text
    }
}
