import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Games (Starlight). One idea per band:
//  1. The game you played last as a hero, ready to start.
//  2. Game mode as three choices, with what it does spelled out.
//  3. The library as cover art beside a supporting pane: the chosen game
//     with a start profile built into Steam launch options to copy.
//  4. The tools on this computer as status tiles, and Lossless Scaling.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860

    readonly property var steam: Games.steam
    readonly property var latest: steam.length > 0 && steam[0].last > 0 ? steam[0] : null
    readonly property var games: steam.map(g => Object.assign({ kind: "steam" }, g))
        .concat(Games.apps.map(a => ({ kind: "app", id: "app:" + a.id, name: a.name, icon: a.icon, size: 0, last: 0, entry: a })))
    property string source: "all"
    readonly property var shown: games.filter(g => source === "all" || g.kind === source)
    property bool expanded: false
    property var chosen: latest
    Component.onCompleted: Games.refresh()

    function ago(seconds) {
        if (!seconds) return Lang.t("Not played yet")
        const days = Math.floor((Date.now() / 1000 - seconds) / 86400)
        return days <= 0 ? Lang.t("Played today") : (days === 1 ? Lang.t("Played yesterday") : Lang.t("Played %1 days ago").arg(days))
    }
    function play(g) {
        if (!g) return
        if (g.kind === "app") Apps.launch(g.entry)
        else Apps.openUrl("steam://rungameid/" + g.id)
    }

    // Start profile → Steam launch options (as the generator did).
    // Kept in the config, so the game screen (Super + G) shows the same.
    readonly property bool useGamemode: Config.gameProfile.includes("gamemode")
    readonly property bool useMangohud: Config.gameProfile.includes("mangohud")
    readonly property bool useGamescope: Config.gameProfile.includes("gamescope")
    readonly property bool useLsfg: Config.gameProfile.includes("lsfg")
    readonly property int multiplier: Config.gameMultiplier
    function flip(tool) { Config.gameProfile = Config.gameProfile.includes(tool) ? Config.gameProfile.filter(t => t !== tool) : Config.gameProfile.concat([tool]) }
    readonly property bool lsfgReady: Games.lsfgReady
    readonly property string options: Games.profileOptions
    property bool copied: false
    Timer { id: copiedTimer; interval: 2500; onTriggered: page.copied = false }

    // ---- 1. hero: last played ----
    Rectangle {
        id: hero
        visible: page.latest !== null
        Layout.fillWidth: true
        implicitHeight: page.wide ? 320 : 260
        radius: M3.Md.cornerXXL
        color: M3.Md.surfaceContainerHigh
        layer.enabled: true
        layer.effect: M3.RoundMask { radius: hero.radius }
        Image {
            anchors.fill: parent
            source: page.latest && page.latest.hero ? "file://" + page.latest.hero : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize.width: 1600
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: M3.Md.alpha(M3.Md.scrim, 0.82) }
                GradientStop { position: 0.6; color: M3.Md.alpha(M3.Md.scrim, 0.25) }
                GradientStop { position: 1; color: "transparent" }
            }
        }
        Column {
            anchors { left: parent.left; bottom: parent.bottom; margins: 32 }
            width: Math.min(parent.width * 0.6, 560)
            spacing: 14
            Row {
                spacing: 8
                M3.Icon { name: "history"; size: 18; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
                M3.Txt { role: "labelLarge"; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter
                    text: Lang.t("Last played") + " · " + (page.latest ? page.ago(page.latest.last) : "") }
            }
            Image {
                id: heroLogo
                visible: status === Image.Ready
                source: page.latest && page.latest.logo ? "file://" + page.latest.logo : ""
                width: Math.min(parent.width, 360); height: 110
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                sourceSize.height: 220
                asynchronous: true
            }
            M3.Txt { visible: !heroLogo.visible; width: parent.width; role: "displaySmall"; emphasized: true; wrapMode: Text.WordWrap; color: "#FFFFFF"
                text: page.latest ? page.latest.name : "" }
            Row {
                spacing: 16
                M3.Interactive {
                    width: playRow.implicitWidth + 48; height: 56
                    restRadius: M3.Md.cornerL; pressedRadius: M3.Md.cornerM
                    color: M3.Md.primary; ink: M3.Md.primaryInk
                    onClicked: page.play(Object.assign({ kind: "steam" }, page.latest))
                    Row { id: playRow; anchors.centerIn: parent; spacing: 10
                        M3.Icon { name: "play_arrow"; size: 28; filled: true; color: M3.Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                        M3.Txt { role: "titleMedium"; emphasized: true; text: Lang.t("Play"); color: M3.Md.primaryInk; anchors.verticalCenter: parent.verticalCenter } }
                }
                // What game mode does with it, as a small chip.
                Rectangle {
                    visible: GamingMode.policy !== "off"
                    anchors.verticalCenter: parent.verticalCenter
                    height: 28; width: gmChip.implicitWidth + 16; radius: 14
                    color: M3.Md.alpha("#000000", 0.45); border.width: 1; border.color: M3.Md.alpha("#FFFFFF", 0.3)
                    Row { id: gmChip; anchors.centerIn: parent; spacing: 4
                        M3.Icon { name: "rocket_launch"; size: 14; filled: true; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter }
                        M3.Txt { role: "labelMedium"; color: "#FFFFFF"; anchors.verticalCenter: parent.verticalCenter
                            text: Lang.t("Game mode") + (GamingMode.active ? " · " + Lang.t("On") : "") } }
                }
            }
        }
    }

    // ---- 2. game mode ----
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: gm.height + 48
        radius: M3.Md.cornerXL
        color: M3.Md.surfaceContainer
        readonly property string policy: GamingMode.policy
        Grid {
            id: gm
            x: 24; y: 24
            width: parent.width - 48
            columns: page.wide ? 2 : 1
            columnSpacing: 32; rowSpacing: 20
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width
            Column {
                width: gm.colW
                spacing: 16
                Row {
                    spacing: 12
                    width: parent.width
                    Blob { size: 48; lobes: 8; fill: GamingMode.policy === "off" ? M3.Md.surfaceContainerHighest : M3.Md.tertiaryContainer
                        M3.Icon { anchors.centerIn: parent; name: "sports_esports"; filled: true; color: GamingMode.policy === "off" ? M3.Md.surfaceVariantInk : M3.Md.tertiaryContainerInk } }
                    Column {
                        width: parent.width - 60
                        anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { role: "titleLarge"; text: Lang.t("Game mode") + (GamingMode.active ? " · " + Lang.t("On") : "") }
                        M3.Txt { width: parent.width; role: "bodyMedium"; color: M3.Md.surfaceVariantInk; wrapMode: Text.WordWrap
                            text: ({ off: Lang.t("Off – everything stays as it is"), fullscreen: Lang.t("Turns on while a fullscreen app is open"), always: Lang.t("Always on, even without a game") })[GamingMode.policy] ?? "" }
                    }
                }
                M3.Segmented {
                    width: parent.width; fill: true
                    options: [{ id: "off", label: Lang.t("Off"), icon: "block" }, { id: "fullscreen", label: Lang.t("Fullscreen app"), icon: "fullscreen" }, { id: "always", label: Lang.t("Always on"), icon: "bolt" }]
                    value: GamingMode.policy
                    onPicked: id => GamingMode.choose(id)
                }
                M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("Fullscreen app stays active while a fullscreen window remains open, so switching to another app does not disrupt the game. If you move a game out of fullscreen, refocus it and press Super+Shift+F11 to reapply fullscreen. Game mode turns off when all fullscreen windows leave fullscreen or close.") }
            }
            Column {
                width: gm.colW
                spacing: 12
                M3.Txt { role: "titleSmall"; text: Lang.t("What game mode does"); color: M3.Md.primary }
                Flow {
                    width: parent.width
                    spacing: 8
                    opacity: GamingMode.policy === "off" ? 0.5 : 1
                    Repeater {
                        model: [
                            { i: "blur_off", t: Lang.t("Blur and shadows off") },
                            { i: "animation", t: Lang.t("Window animations off") },
                            { i: "pause_circle", t: Lang.t("Live wallpaper paused") },
                            Config.quietInGames ? { i: "notifications_paused", t: Lang.t("Notification popups held back") } : null
                        ].filter(x => x)
                        M3.Chip { required property var modelData; text: modelData.t; icon: modelData.i; selected: true; interactive: false }
                    }
                }
                M3.Txt { role: "titleSmall"; text: Lang.t("During fullscreen apps"); color: M3.Md.primary }
                M3.ListItem {
                    width: parent.width
                    color: M3.Md.surfaceContainerHigh
                    icon: "motion_photos_paused"; accent: 2; lobes: 5
                    headline: Lang.t("Still widgets during fullscreen apps")
                    supporting: Lang.t("While a fullscreen app is open, desktop widgets on every screen stop their animations and live effects, leaving the graphics card to the app.")
                    implicitHeight: 96
                    toggle: true; checked: Config.gameStillWidgets
                    onClicked: Config.gameStillWidgets = !Config.gameStillWidgets
                }
            }
        }
    }

    // ---- 3. library + start profile ----
    GridLayout {
        id: lib
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 24

        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 12
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                M3.Txt { role: "titleLarge"; text: Lang.t("Library") }
                M3.Txt { Layout.fillWidth: true; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                    text: page.games.length > 0 ? Lang.t("%1 games", page.games.length) + (page.steam.length ? " · " + Format.bytes(page.steam.reduce((a, g) => a + g.size, 0)) : "") : "" }
                M3.Chip { text: Lang.t("All"); selected: page.source === "all"; onClicked: page.source = "all" }
                M3.Chip { text: "Steam"; icon: "cloud"; selected: page.source === "steam"; onClicked: page.source = "steam" }
                M3.Chip { visible: Games.apps.length > 0; text: Lang.t("Other") + " " + Games.apps.length; icon: "apps"; selected: page.source === "app"; onClicked: page.source = "app" }
            }
            Flow {
                id: covers
                Layout.fillWidth: true
                spacing: 12
                readonly property int cols: Math.max(3, Math.floor((width + spacing) / (150 + spacing)))
                readonly property real cw: (width - spacing * (cols - 1)) / cols
                Repeater {
                    model: page.expanded ? page.shown : page.shown.slice(0, covers.cols * 2)
                    M3.Interactive {
                        id: cv
                        required property var modelData
                        readonly property bool on: !!page.chosen && page.chosen.id === modelData.id
                        width: covers.cw; height: width * 1.5
                        restRadius: on ? M3.Md.cornerXL : M3.Md.cornerL
                        pressedRadius: M3.Md.cornerM
                        color: M3.Md.surfaceContainerHigh
                        tip: modelData.name
                        Behavior on restRadius { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                        onClicked: page.chosen = modelData
                        Item {
                            anchors.fill: parent
                            layer.enabled: true
                            layer.effect: M3.RoundMask { radius: cv.radius }
                            Image {
                                id: poster
                                anchors.fill: parent
                                source: cv.modelData.poster ? "file://" + cv.modelData.poster : ""
                                fillMode: Image.PreserveAspectCrop
                                sourceSize.width: 300
                                asynchronous: true
                                scale: cv.hovered ? 1.05 : 1
                                Behavior on scale { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                            }
                            Column {   // no poster: icon and name
                                visible: poster.status !== Image.Ready
                                anchors.centerIn: parent
                                width: parent.width - 24
                                spacing: 10
                                AppIcon { anchors.horizontalCenter: parent.horizontalCenter; size: 56
                                    icon: cv.modelData.kind === "steam" ? "steam_icon_" + cv.modelData.id : (cv.modelData.icon ?? ""); name: cv.modelData.name }
                                M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; maximumLineCount: 3; role: "titleSmall"; text: cv.modelData.name }
                            }
                            Rectangle {   // hover: when played
                                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                                height: 40
                                opacity: cv.hovered || cv.on ? 1 : 0
                                Behavior on opacity { NumberAnimation { duration: M3.Md.short4 } }
                                gradient: Gradient { GradientStop { position: 0; color: "transparent" } GradientStop { position: 1; color: M3.Md.alpha(M3.Md.scrim, 0.85) } }
                                M3.Txt { x: 10; anchors.bottom: parent.bottom; anchors.bottomMargin: 8; role: "labelSmall"; color: "#FFFFFF"; text: page.ago(cv.modelData.last) }
                            }
                        }
                        Rectangle {   // selection ring
                            anchors.fill: parent
                            radius: cv.radius
                            color: "transparent"
                            border.width: cv.on ? 3 : 0
                            border.color: M3.Md.primary
                        }
                    }
                }
            }
            M3.Button {
                visible: !page.expanded && page.shown.length > covers.cols * 2
                Layout.alignment: Qt.AlignHCenter
                variant: "tonal"; icon: "expand_more"
                text: Lang.t("Show all %1 games", page.shown.length)
                onClicked: page.expanded = true
            }
            M3.Txt {
                visible: Games.scanned && page.games.length === 0
                Layout.fillWidth: true
                leftPadding: 4
                wrapMode: Text.WordWrap
                role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                text: Lang.t("No games found. Games from Steam and installed game apps show up here.")
            }
        }

        // ---- supporting pane: the chosen game and its start profile ----
        M3.Card {
            Layout.preferredWidth: page.wide ? 380 : -1
            Layout.fillWidth: !page.wide
            Layout.alignment: Qt.AlignTop
            implicitHeight: prof.height + 48
            variant: "low"
            Column {
                id: prof
                x: 24; y: 24
                width: parent.width - 48
                spacing: 16
                Row {
                    spacing: 14
                    Rectangle {
                        width: 64; height: 96; radius: M3.Md.cornerS
                        color: M3.Md.surfaceContainerHighest
                        layer.enabled: true
                        layer.effect: M3.RoundMask { radius: M3.Md.cornerS }
                        Image { anchors.fill: parent; source: page.chosen && page.chosen.poster ? "file://" + page.chosen.poster : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 128; asynchronous: true }
                    }
                    Column {
                        width: prof.width - 78
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        M3.Txt { width: parent.width; role: "titleLarge"; wrapMode: Text.WordWrap; maximumLineCount: 2
                            text: page.chosen ? page.chosen.name : Lang.t("Pick a game") }
                        M3.Txt { visible: !!page.chosen; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                            text: page.chosen ? page.ago(page.chosen.last) + (page.chosen.size ? " · " + Format.bytes(page.chosen.size) : "") : "" }
                        M3.Button { visible: !!page.chosen; variant: "filled"; icon: "play_arrow"; text: Lang.t("Play"); onClicked: page.play(page.chosen) }
                    }
                }
                M3.Txt { role: "titleSmall"; text: Lang.t("Launch options"); color: M3.Md.primary }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: [
                            { k: 0, i: "rocket_launch", t: "GameMode", s: Lang.t("Full processor speed"), ok: Games.tools.gamemode === true },
                            { k: 1, i: "monitoring", t: "MangoHud", s: Lang.t("Frame rate and temperatures in the game"), ok: Games.tools.mangohud === true },
                            { k: 2, i: "fit_screen", t: "Gamescope", s: Lang.t("Own resolution, frame limit"), ok: Games.tools.gamescope === true },
                            { k: 3, i: "animation", t: Lang.t("Frame generation"), s: page.lsfgReady ? "Lossless Scaling (LSFG-VK 2)" : Lang.t("Requires LSFG-VK 2 and a compatible Lossless Scaling DLL."), ok: page.lsfgReady }
                        ]
                        M3.ListItem {
                            required property var modelData
                            required property int index
                            width: prof.width
                            first: index === 0; last: index === 3
                            color: M3.Md.surfaceContainerHigh
                            icon: modelData.i; accent: index; lobes: [8, 4, 5, 9][index]
                            headline: modelData.t; supporting: modelData.ok ? modelData.s : Lang.t("Not installed")
                            enabled: modelData.ok
                            toggle: true
                            checked: modelData.ok && [page.useGamemode, page.useMangohud, page.useGamescope, page.useLsfg][index]
                            onClicked: {
                                page.flip(["gamemode", "mangohud", "gamescope", "lsfg"][index])
                            }
                        }
                    }
                }
                M3.Segmented {
                    visible: page.useLsfg && page.lsfgReady
                    width: parent.width; fill: true
                    options: [2, 3, 4].map(m => ({ id: m, label: m + "×" }))
                    value: page.multiplier
                    onPicked: id => Config.gameMultiplier = id
                }
                // The resulting Steam launch options, ready to copy.
                Rectangle {
                    width: parent.width
                    height: opt.implicitHeight + 24
                    radius: M3.Md.cornerM
                    color: M3.Md.surface
                    border.width: 1; border.color: M3.Md.outlineVariant
                    Text {
                        id: opt
                        x: 12; y: 12
                        width: parent.width - 24 - 40
                        text: page.options
                        wrapMode: Text.WrapAnywhere
                        font.family: "monospace"; font.pixelSize: 12
                        color: M3.Md.surfaceInk
                    }
                    M3.IconButton {
                        anchors { right: parent.right; top: parent.top; margins: 4 }
                        icon: page.copied ? "check" : "content_copy"
                        tip: Lang.t("Copy launch options")
                        onClicked: { Quickshell.clipboardText = page.options; page.copied = true; copiedTimer.restart() }
                    }
                }
                M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("Copy into the game's Steam Properties → Launch Options. These tools were detected on the host. Flatpak Steam needs tools inside its sandbox. Gamescope opens fullscreen.") }
            }
        }
    }

    // ---- 4. tools on this computer ----
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12
        M3.Txt { Layout.leftMargin: 4; role: "titleMedium"; text: Lang.t("Tools for games") }
        Grid {
            id: tools
            Layout.fillWidth: true
            columns: page.wide ? 4 : 2
            spacing: 8
            Repeater {
                model: [
                    { k: "gamemode", pkg: "gamemode", i: "rocket_launch", t: "GameMode", s: Lang.t("Full processor speed") },
                    { k: "mangohud", pkg: "mangohud", i: "monitoring", t: "MangoHud", s: Lang.t("Frame rate and temperatures in the game") },
                    { k: "gamescope", pkg: "gamescope", i: "fit_screen", t: "Gamescope", s: Lang.t("Own resolution, frame limit") },
                    { k: "lsfg", pkg: "lsfg-vk", i: "animation", t: "LSFG-VK " + (Games.lsfgVersion || ""), s: Lang.t("Vulkan frame generation using your copy of Lossless Scaling.") }
                ]
                M3.Interactive {
                    id: tt
                    required property var modelData
                    required property int index
                    readonly property bool ok: Games.tools[modelData.k] === true
                    width: (tools.width - tools.spacing * (tools.columns - 1)) / tools.columns
                    height: 132
                    restRadius: M3.Md.cornerL
                    interactive: Games.toolsScanned && !ok
                    color: ok ? M3.Md.surfaceContainer : M3.Md.errorContainer
                    ink: ok ? M3.Md.surfaceInk : M3.Md.errorContainerInk
                    tip: interactive ? Lang.t("Install") : ""
                    onClicked: Shell.findApp(modelData.pkg)
                    Blob { x: 16; y: 16; size: 40; lobes: [8, 4, 5, 9][tt.index]; fill: tt.ok ? M3.Md.accent(tt.index) : M3.Md.error
                        M3.Icon { anchors.centerIn: parent; name: tt.modelData.i; size: 20; filled: true; color: tt.ok ? M3.Md.accentInk(tt.index) : M3.Md.errorInk } }
                    M3.Icon { anchors { right: parent.right; top: parent.top; margins: 16 } name: tt.ok ? "check_circle" : "download"; size: 20; filled: true; color: tt.ok ? M3.Md.primary : M3.Md.error }
                    Column {
                        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 16; rightMargin: 16; bottomMargin: 14 }
                        M3.Txt { width: parent.width; role: "titleSmall"; text: tt.modelData.t; color: tt.ok ? M3.Md.surfaceInk : M3.Md.errorContainerInk }
                        M3.Txt { width: parent.width; role: "bodySmall"; wrapMode: Text.WordWrap; maximumLineCount: 2
                            text: tt.ok ? tt.modelData.s : Lang.t("Not installed") + " · " + Lang.t("Install"); color: tt.ok ? M3.Md.surfaceVariantInk : M3.Md.errorContainerInk }
                    }
                }
            }
        }
    }

    // ---- 5. pictures for the game screen (Super + G) ----
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 12
        M3.Txt { Layout.leftMargin: 4; role: "titleMedium"; text: Lang.t("Pictures for the game screen") }
        Column {
            Layout.fillWidth: true
            KeyField {
                name: "steamgriddb"
                headline: Lang.t("SteamGridDB API key")
                link: "steamgriddb.com › Profile › Preferences › API"
            }
        }
        M3.Txt { Layout.fillWidth: true; Layout.leftMargin: 4; wrapMode: Text.WordWrap; role: "bodySmall"; color: M3.Md.surfaceVariantInk
            text: Lang.t("Super + G opens the game screen. Its picture button finds covers, backgrounds, logos and icons there; chosen ones go into Steam's grid folder.") }
        Row {
            spacing: 8
            M3.Button { variant: "tonal"; icon: "fullscreen"; text: Lang.t("Game screen · Super + G"); onClicked: Shell.toggle("games") }
            M3.Button { variant: "text"; icon: "web_stories"; text: Lang.t("How it looks"); onClicked: Shell.showScreen("games") }
        }
    }

    // Lossless Scaling: where the DLL is (for frame generation).
    GameLaunch { Layout.fillWidth: true; showGenerator: false }
}
