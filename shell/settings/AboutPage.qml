import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// About: a short header, then this computer and Voidline as plain rows like
// every other page. Everything is read once when the page opens; what cannot
// be found reads "Not detected" instead of disappearing.
ColumnLayout {
    id: page
    spacing: 24

    property var facts: ({})
    Process {
        running: true
        command: ["sh", "-c", `
echo "host=$(cat /etc/hostname 2>/dev/null || uname -n)"
. /etc/os-release 2>/dev/null; echo "os=$PRETTY_NAME"
echo "kernel=$(uname -r)"
echo "cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ //')"
echo "cores=$(grep -c '^processor' /proc/cpuinfo)"
echo "physical=$(grep -m1 'cpu cores' /proc/cpuinfo | cut -d: -f2 | tr -d ' ')"
echo "mem=$(awk '/MemTotal/ {printf "%.1f", $2/1048576}' /proc/meminfo)"
echo "gpu=$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed -E 's/.*: //; s/ \\(rev.*//' | paste -sd '|')"
echo "vendor=$(cat /sys/class/dmi/id/sys_vendor 2>/dev/null)"
echo "model=$(cat /sys/class/dmi/id/product_version 2>/dev/null)"
echo "product=$(cat /sys/class/dmi/id/product_name 2>/dev/null)"
echo "board=$(cat /sys/class/dmi/id/board_name 2>/dev/null)"
echo "uptime=$(cut -d. -f1 /proc/uptime)"
echo "disk=$(df -B1 / 2>/dev/null | awk 'NR==2 {print $2" "$3}')"
echo "qt=$(/usr/lib/qt6/bin/qtpaths6 --qt-version 2>/dev/null || qtpaths6 --qt-version 2>/dev/null)"
echo "qs=$(qs --version 2>/dev/null | head -n1 | awk '{print $2}')"
if command -v hyprctl >/dev/null && [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then echo "wmversion=$(hyprctl version -j 2>/dev/null | sed -n 's/.*"version": *"\\([^"]*\\)".*/\\1/p' | head -n1)"
elif command -v niri >/dev/null && [ -n "$NIRI_SOCKET" ]; then echo "wmversion=$(niri --version 2>/dev/null | awk '{print $2}')"; fi`]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i > 0) out[line.slice(0, i)] = line.slice(i + 1).trim()
                }
                page.facts = out
            }
        }
    }
    readonly property string unknown: Lang.t("Not detected")
    readonly property var disk: (facts.disk || "").split(" ").map(Number)
    readonly property real diskUsed: disk.length === 2 && disk[0] > 0 ? disk[1] / disk[0] : 0
    function gb(b) { return b >= 1e12 ? (b / 1e12).toFixed(1) + " TB" : Math.round(b / 1e9) + " GB" }
    property bool copied: false
    Timer { id: copiedTimer; interval: 2500; onTriggered: page.copied = false }
    // What a bug report needs, in plain text.
    function summary() {
        return ["Voidline " + Shell.version + " " + Shell.codename, facts.os, "Linux " + (facts.kernel || ""),
                facts.wmversion ? (Compositor.name === "niri" ? "Niri " : "Hyprland ") + facts.wmversion : "", facts.qs ? "Quickshell " + facts.qs : "",
                "CPU: " + cpuName, "GPU: " + String(facts.gpu || "").replace(/\|/g, ", "), facts.mem ? "RAM: " + facts.mem + " GB" : ""].filter(x => x).join("\n")
    }
    // Firmware placeholders are no model name.
    function real(v) { return v && !/^(to be filled.*|default string|system (product name|version)|not applicable|none|o\.?e\.?m\.?.*|0+)$/i.test(v) ? v : "" }
    readonly property string machine: {
        const v = real(facts.vendor), m = real(facts.model) || real(facts.product) || real(facts.board)
        return m ? (v && !m.startsWith(v.split(" ")[0]) ? v.split(" ")[0] + " " + m : m) : ""
    }
    readonly property string cpuName: String(facts.cpu || "").replace(/\((R|TM)\)/g, "").replace(/ with Radeon.*$/, "").replace(/\s+\d+-Core Processor$/, "").replace(/ CPU @.*$/, "").trim()
    readonly property string cpuCores: {
        const t = parseInt(facts.cores) || 0, c = parseInt(facts.physical) || 0
        return t === 0 ? "" : (c > 0 && c !== t ? Lang.t("%1 cores, %2 threads", c, t) : Lang.t("%1 threads", t))
    }
    function since(seconds) {
        const s = parseInt(seconds) || 0
        if (s <= 0) return ""
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return d > 0 ? Lang.t("%1 d %2 h", d, h) : (h > 0 ? Lang.t("%1 h %2 min", h, m) : Lang.t("%1 min", m))
    }

    // "Advanced Micro Devices, Inc. [AMD/ATI] Phoenix1" -> "AMD Radeon 780M Graphics":
    // the maker's short name, the product name in brackets where lspci has one,
    // and for graphics built into the processor the name the processor gives.
    readonly property string graphics: String(page.facts.gpu || "").split("|").filter(g => g.length > 0).map(g => {
        const maker = /^Advanced Micro Devices|\[AMD/.test(g) ? "AMD" : (/^NVIDIA/.test(g) ? "NVIDIA" : (/^Intel/.test(g) ? "Intel" : ""))
        const builtIn = String(page.facts.cpu || "").match(/with (Radeon [^,]*Graphics)/)
        if (maker === "AMD" && builtIn) return "AMD " + builtIn[1]
        const product = g.match(/\[([^\]]+)\]\s*$/)
        const rest = g.replace(/^.*?(Corporation|Inc\.( \[AMD\/ATI\])?)\s*/, "")
        return maker.length > 0 ? maker + " " + (product && product[1] !== "AMD/ATI" ? product[1] : rest) : g
    }).join("\n")

    // Counts pending updates without changing anything (pacman-contrib).
    property string updates: ""
    property bool checking: false
    Process {
        id: check
        command: ["sh", "-c", `
command -v checkupdates >/dev/null || { echo missing; exit 0; }
updates=$(timeout 45 checkupdates 2>/dev/null)
case $? in
    0) printf '%s\\n' "$updates" | grep -c . ;;
    2) echo 0 ;;
    *) echo unknown ;;
esac`]
        onStarted: page.checking = true
        stdout: StdioCollector { onStreamFinished: { page.updates = text.trim(); page.checking = false } }
    }
    // ---- Voidline itself ------------------------------------------------------------
    // install.sh notes the folder it was run from. When that is a git
    // checkout, new versions are fetched from there and installed the same way.
    property string vlState: ""
    property int vlBehind: 0
    property bool vlChanged: false
    property string vlCommit: ""
    property var vlNews: []
    property bool vlUpdating: false
    property string vlPackage: ""
    function checkVoidline() { if (!vlCheck.running) { vlState = "checking"; vlCheck.running = true } }
    Component.onCompleted: checkVoidline()
    Process {
        id: vlCheck
        command: ["sh", Quickshell.shellDir + "/update-check.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text
                page.vlCommit = (t.match(/@@commit (\w+)/) || ["", ""])[1]
                page.vlChanged = /^@@changed$/m.test(t)
                page.vlBehind = parseInt((t.match(/@@behind (\d+)/) || ["", "0"])[1]) || 0
                page.vlNews = t.split("\n").filter(l => l.startsWith("@@news ")).map(l => l.slice(7))
                page.vlPackage = (t.match(/@@package (\S+)/) || ["", ""])[1]
                const state = t.match(/^@@(ready|detached|noupstream|offline|local|missing|copied|nogit|unknown)$/m)
                page.vlState = page.vlPackage ? "package" : state ? state[1] : "unknown"
            }
        }
    }
    Process {
        id: updater
        command: ["setsid", "--fork", "--wait", "sh", Quickshell.shellDir + "/update.sh"]
        onExited: code => { page.vlUpdating = false; page.checkVoidline() }
    }
    function updateVoidline() {
        vlUpdating = true
        // Detached: the update restarts the shell, and with it this window.
        updater.running = true
    }
    // ---- Voidline ------------------------------------------------------------------
    // The easter egg: the logo answers clicks with a little wobble, its tile
    // rounding off a step with each one, five dots below counting along;
    // five in a row start a very small game. The header opens into a play
    // field and shapes pop out of the void for 15 seconds; click them before
    // they hop away. Each catch makes the next one quicker. At the end a
    // burst of shapes and a score card with the best round and "Play again".
    // Once found, a chip with the best round sits by the release name.
    property int taps: 0
    property bool burst: false
    property bool playing: false
    property bool result: false        // the score card after a round, until dismissed
    readonly property bool gameOn: playing || result
    readonly property int roundSeconds: 15
    property int score: 0
    property int secondsLeft: 0
    property bool record: false
    // The shape to catch: { x, y (0..1), size, lobes, accent }, or null.
    property var target: null
    Timer { id: tapsReset; interval: 1600; onTriggered: page.taps = 0 }
    Timer { id: burstEnd; interval: 2800; onTriggered: page.burst = false }
    Timer { id: gameClock; interval: 1000; repeat: true; onTriggered: if (--page.secondsLeft <= 0) page.endGame() }
    Timer { id: hop; onTriggered: page.spawn() }
    function tapLogo() {
        if (gameOn) return
        taps++
        tapsReset.restart()
        wobble.restart()
        if (taps >= 5) { taps = 0; tapsReset.stop(); startGame() }
    }
    function startGame() {
        burst = false
        result = false
        score = 0
        record = false
        secondsLeft = roundSeconds
        playing = true
        if (!Config.reduceMotion) spin.restart()
        spawn()
        gameClock.restart()
    }
    function spawn() {
        target = { x: Math.random(), y: Math.random(), size: 34 + Math.round(Math.random() * 26),
            lobes: [0, 4, 5, 8, 9][Math.floor(Math.random() * 5)], accent: Math.floor(Math.random() * 6) }
        hop.interval = Math.max(520, 1200 - score * 45)
        hop.restart()
    }
    function catchIt() { score++; spawn() }
    function endGame() {
        gameClock.stop()
        hop.stop()
        playing = false
        target = null
        record = score > Config.voidBest
        if (record) Config.voidBest = score
        result = true
        burst = true
        burstEnd.restart()
    }
    // Stop mid-round: no score, back to the header.
    function stopGame() {
        gameClock.stop()
        hop.stop()
        playing = false
        target = null
        result = false
        burst = false
    }
    function closeResult() { result = false; burst = false }
    Component.onDestruction: { gameClock.stop(); hop.stop() }

    ClippingRectangle {
        id: hero
        Layout.fillWidth: true
        // At rest: logo and title, then the facts and buttons. During a round
        // and on its score card: a taller play field with the board at the
        // bottom in place of the facts.
        readonly property real restHeight: 32 + 104 + 24 + heroMore.implicitHeight + 32
        implicitHeight: page.gameOn ? Math.max(restHeight, 32 + 104 + 24 + 180 + board.height + 32) : restHeight
        Behavior on implicitHeight { enabled: !Config.reduceMotion
            NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
        radius: Theme.cornerXXL
        color: M3.Md.primaryContainer
        readonly property bool wide: width > 640
        readonly property real logoSize: 72
        // Where the shapes may land: above the board.
        readonly property real fieldBottom: board.y - 16

        Blob {   // a large decorative shape in the corner; it turns and grows into the play field
            x: hero.wide ? parent.width - 300 : parent.width - 180
            y: -60
            size: hero.wide ? 380 : 260
            lobes: 9
            turn: page.gameOn ? 0.55 : 0.3
            scale: page.gameOn ? 1.25 : 1
            Behavior on turn { enabled: !Config.reduceMotion; NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
            Behavior on scale { enabled: !Config.reduceMotion; NumberAnimation { duration: M3.Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
            fill: M3.Md.alpha(M3.Md.primary, page.gameOn ? 0.2 : 0.14)
        }

        // Shapes thrown out of the logo by the easter egg.
        Repeater {
            model: page.burst && !Config.reduceMotion ? 14 : 0
            Blob {
                id: bit
                required property int index
                readonly property real angle: index / 14 * Math.PI * 2 + 0.2
                readonly property real reach: 140 + (index % 3) * 70
                size: 18 + (index % 4) * 8
                lobes: [0, 4, 5, 8, 9][index % 5]
                fill: M3.Md.accent(index)
                x: logoHolder.x + logoHolder.width / 2 - size / 2
                y: logoHolder.y + logoHolder.height / 2 - size / 2
                ParallelAnimation {
                    running: true
                    NumberAnimation { target: bit; property: "x"; to: bit.x + Math.cos(bit.angle) * bit.reach; duration: 1400; easing.type: Easing.OutCubic }
                    NumberAnimation { target: bit; property: "y"; to: bit.y + Math.sin(bit.angle) * bit.reach; duration: 1400; easing.type: Easing.OutCubic }
                    NumberAnimation { target: bit; property: "turn"; to: 3; duration: 2600 }
                    SequentialAnimation {
                        PauseAnimation { duration: 1700 }
                        NumberAnimation { target: bit; property: "opacity"; to: 0; duration: 900 }
                    }
                }
            }
        }

        // The shape to catch.
        Item {
            id: prey
            z: 20
            visible: page.playing && !!page.target
            readonly property real size: page.target ? page.target.size : 40
            width: size
            height: size
            x: page.target ? 16 + page.target.x * (hero.width - 32 - size) : 0
            y: page.target ? 16 + page.target.y * Math.max(0, hero.fieldBottom - 16 - size) : 0
            Blob {
                id: preyShape
                anchors.centerIn: parent
                size: prey.size
                lobes: page.target ? page.target.lobes : 0
                fill: M3.Md.accentInk(page.target ? page.target.accent : 0)
                turn: 0
            }
            // Pops in where it lands.
            Connections {
                target: page
                function onTargetChanged() { if (page.target && !Config.reduceMotion) popIn.restart() }
            }
            ParallelAnimation {
                id: popIn
                NumberAnimation { target: preyShape; property: "scale"; from: 0.2; to: 1; duration: 260; easing.type: Easing.OutBack }
                NumberAnimation { target: preyShape; property: "turn"; from: 0; to: 0.25; duration: 900; easing.type: Easing.OutCubic }
            }
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                cursorShape: Qt.CrossCursor
                onPressed: page.catchIt()
            }
        }

        Item {
            id: logoHolder
            width: 104
            height: 104
            x: 32
            y: 32
            // The tile rounds off a step with every tap and is a circle while
            // the game runs: the shape says something is coming.
            Rectangle {
                anchors.fill: parent
                color: M3.Md.surfaceContainerLowest
                radius: page.playing ? width / 2 : M3.Md.cornerXL + page.taps * (width / 2 - M3.Md.cornerXL) / 5
                Behavior on radius { enabled: !Config.reduceMotion; NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.OutBack } }
            }
            LogoMark {
                id: heroLogo
                anchors.centerIn: parent
                width: hero.logoSize; height: hero.logoSize
                size: hero.logoSize
                transform: [
                    Rotation { id: tilt; origin.x: heroLogo.width / 2; origin.y: heroLogo.height / 2; angle: 0 },
                    Translate {
                        SequentialAnimation on y {
                            loops: Animation.Infinite
                            running: !Config.reduceMotion
                            NumberAnimation { from: -6; to: 6; duration: 2800; easing.type: Easing.InOutSine }
                            NumberAnimation { from: 6; to: -6; duration: 2800; easing.type: Easing.InOutSine }
                        }
                    }
                ]
            }
            SequentialAnimation {
                id: wobble
                NumberAnimation { target: tilt; property: "angle"; to: -12; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { target: tilt; property: "angle"; to: 9; duration: 120; easing.type: Easing.InOutQuad }
                NumberAnimation { target: tilt; property: "angle"; to: 0; duration: 260; easing.type: Easing.OutBack }
            }
            NumberAnimation { id: spin; target: tilt; property: "angle"; from: 0; to: 720; duration: 1300; easing.type: Easing.OutBack }
            MouseArea {
                id: logoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: page.gameOn ? Qt.ArrowCursor : Qt.PointingHandCursor
                onClicked: page.tapLogo()
            }
            M3.Tooltip { text: Lang.t("Tap five times"); shown: logoMouse.containsMouse && !page.gameOn && page.taps === 0 }
        }
        // Five dots under the logo, one more filled with each tap.
        Row {
            id: meter
            anchors.horizontalCenter: logoHolder.horizontalCenter
            y: logoHolder.y + logoHolder.height + 9
            spacing: 4
            opacity: page.gameOn ? 0 : 1
            Behavior on opacity { NumberAnimation { duration: M3.Md.short4 } }
            Repeater {
                model: 5
                Rectangle {
                    required property int index
                    readonly property bool on: index < page.taps
                    width: on ? 14 : 6; height: 6; radius: 3
                    color: on ? M3.Md.primary : M3.Md.alpha(M3.Md.primaryContainerInk, 0.25)
                    Behavior on width { enabled: !Config.reduceMotion; NumberAnimation { duration: M3.Md.short4; easing.type: Easing.OutBack } }
                    Behavior on color { ColorAnimation { duration: M3.Md.short4 } }
                }
            }
        }

        Column {
            id: heroMore
            x: 32
            y: logoHolder.y + logoHolder.height + 24
            width: parent.width - 64
            spacing: 24
            opacity: page.gameOn ? 0 : 1
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: M3.Md.short4 } }
            Flow {
                width: parent.width
                spacing: 8
                Repeater {
                    model: [page.facts.os, page.facts.wmversion ? (Compositor.name === "niri" ? "Niri " : "Hyprland ") + page.facts.wmversion : "",
                        page.facts.qs ? "Quickshell " + page.facts.qs : "", page.facts.qt ? "Qt " + page.facts.qt : ""].filter(x => x)
                    Rectangle {
                        required property string modelData
                        height: 32; width: chipT.implicitWidth + 24; radius: M3.Md.cornerS
                        color: "transparent"; border.width: 1; border.color: M3.Md.alpha(M3.Md.primaryContainerInk, 0.4)
                        M3.Txt { id: chipT; anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData; color: M3.Md.primaryContainerInk }
                    }
                }
            }
            Row {
                spacing: 12
                M3.Button {
                    enabled: page.vlState !== "checking" && !page.vlUpdating
                    icon: page.vlState === "checking" ? "sync" : (page.vlBehind > 0 ? "new_releases" : "system_update")
                    text: page.vlState === "checking" ? Lang.t("Checking…") : page.vlBehind > 0 ? Lang.t("%1 upstream changes available", page.vlBehind) : Lang.t("Check for updates")
                    onClicked: page.checkVoidline()
                }
                M3.Button {
                    variant: "outlined"
                    content: M3.Md.primaryContainerInk
                    border.color: M3.Md.alpha(M3.Md.primaryContainerInk, 0.5)
                    icon: "description"
                    text: Lang.t("Release notes")
                    onClicked: Apps.openUrl("https://github.com/ShadowOkami4/voidline/releases")
                }
            }
        }

        // The board: during a round the catches and the time left as a
        // linear progress indicator; after it, the score card.
        Rectangle {
            id: board
            x: 32
            width: hero.width - 64
            y: hero.height - 32 - height
            height: Math.max(playRow.implicitHeight, resultRow.implicitHeight) + 32
            radius: M3.Md.cornerXL
            color: M3.Md.surfaceContainerLowest
            opacity: page.gameOn ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: M3.Md.medium2 } }

            RowLayout {
                id: playRow
                visible: page.playing
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 24; rightMargin: 12 }
                spacing: 24
                Column {
                    Layout.alignment: Qt.AlignVCenter
                    M3.Txt {
                        id: scoreNum
                        anchors.horizontalCenter: parent.horizontalCenter
                        role: "displayMedium"; emphasized: true
                        font.features: ({ tnum: 1 })
                        text: page.score
                        color: M3.Md.primary
                        // A small bump with every catch.
                        Connections { target: page; function onScoreChanged() { if (page.playing && !Config.reduceMotion) bump.restart() } }
                        SequentialAnimation { id: bump
                            NumberAnimation { target: scoreNum; property: "scale"; to: 1.2; duration: 90; easing.type: Easing.OutQuad }
                            NumberAnimation { target: scoreNum; property: "scale"; to: 1; duration: 260; easing.type: Easing.OutBack } }
                    }
                    M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; text: Lang.t("caught"); color: M3.Md.surfaceVariantInk }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        M3.Txt { Layout.fillWidth: true; role: "titleMedium"; text: Lang.t("Catch the shapes!"); elide: Text.ElideRight }
                        M3.Txt { role: "labelLarge"; font.features: ({ tnum: 1 }); text: Lang.t("%1 s left", page.secondsLeft)
                            color: page.secondsLeft <= 3 ? M3.Md.error : M3.Md.surfaceVariantInk }
                    }
                    // Time left: indicator, a gap, the track and its stop dot.
                    Item {
                        id: timeBar
                        Layout.fillWidth: true
                        implicitHeight: 8
                        readonly property real share: page.secondsLeft / page.roundSeconds
                        Rectangle {
                            id: indicator
                            width: Math.max(8, timeBar.width * timeBar.share); height: 8; radius: 4
                            color: page.secondsLeft <= 3 ? M3.Md.error : M3.Md.primary
                            Behavior on width { enabled: !Config.reduceMotion; NumberAnimation { duration: 1000 } }
                            Behavior on color { ColorAnimation { duration: M3.Md.medium2 } }
                        }
                        Rectangle {
                            x: indicator.width + 4; width: Math.max(0, timeBar.width - x); height: 8; radius: 4
                            visible: width > 8
                            color: M3.Md.secondaryContainer
                            Rectangle { anchors { right: parent.right; rightMargin: 2; verticalCenter: parent.verticalCenter } width: 4; height: 4; radius: 2; color: M3.Md.primary }
                        }
                    }
                }
                M3.Button { Layout.alignment: Qt.AlignVCenter; variant: "text"; icon: "close"; text: Lang.t("Stop"); onClicked: page.stopGame() }
            }

            RowLayout {
                id: resultRow
                visible: page.result
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: 16; rightMargin: 16 }
                spacing: 16
                Blob {
                    Layout.alignment: Qt.AlignVCenter
                    size: 64; lobes: 9
                    fill: page.record ? M3.Md.tertiaryContainer : M3.Md.primaryContainer
                    M3.Icon { anchors.centerIn: parent; name: "emoji_events"; size: 30; filled: true
                        color: page.record ? M3.Md.tertiaryContainerInk : M3.Md.primaryContainerInk }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    spacing: 2
                    M3.Txt { Layout.fillWidth: true; role: "headlineSmall"; emphasized: true; wrapMode: Text.Wrap
                        text: Lang.t("You caught %1.", page.score) }
                    M3.Txt { Layout.fillWidth: true; role: "bodyMedium"; wrapMode: Text.Wrap; color: M3.Md.surfaceVariantInk
                        text: (page.record ? Lang.t("A new best!") : Lang.t("Best: %1.", Config.voidBest)) + " " + Lang.t("Thanks for using Voidline!") }
                }
                M3.Button { Layout.alignment: Qt.AlignVCenter; variant: "text"; text: Lang.t("Done"); onClicked: page.closeResult() }
                M3.Button { Layout.alignment: Qt.AlignVCenter; icon: "replay"; text: Lang.t("Play again"); onClicked: page.startGame() }
            }
        }

        ColumnLayout {
            id: heroText
            x: logoHolder.x + logoHolder.width + 24
            anchors.verticalCenter: logoHolder.verticalCenter
            width: parent.width - x - 32
            spacing: 4
            M3.Txt { role: "displaySmall"; emphasized: true; text: "Voidline"; color: M3.Md.primaryContainerInk }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                M3.Txt {
                    height: 30
                    verticalAlignment: Text.AlignVCenter
                    role: "titleMedium"
                    color: M3.Md.primaryContainerInk
                    text: Lang.t("Version %1", Shell.version) + (page.vlCommit ? "  ·  " + page.vlCommit : "")
                }
                // The release name as a small chip with a sparkle.
                Rectangle {
                    width: codenameRow.implicitWidth + 24
                    height: 30
                    radius: 15
                    color: M3.Md.primary
                    Row {
                        id: codenameRow
                        anchors.centerIn: parent
                        spacing: 6
                        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "auto_awesome"; size: 16; filled: true; color: M3.Md.primaryInk }
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            text: Shell.codename
                            font.pixelSize: Theme.textLabel
                            font.weight: Font.Bold
                            color: M3.Md.primaryInk
                        }
                    }
                }
                // Once the game has been found: the best round, a click plays one.
                M3.Interactive {
                    visible: Config.voidBest > 0
                    enabled: !page.gameOn
                    width: bestRow.implicitWidth + 24
                    height: 30
                    restRadius: 15; pressedRadius: M3.Md.cornerS
                    color: M3.Md.tertiaryContainer
                    ink: M3.Md.tertiaryContainerInk
                    onClicked: page.startGame()
                    Row {
                        id: bestRow
                        anchors.centerIn: parent
                        spacing: 6
                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "emoji_events"; size: 16; filled: true; color: M3.Md.tertiaryContainerInk }
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; font.features: ({ tnum: 1 })
                            text: Lang.t("Best %1", Config.voidBest); color: M3.Md.tertiaryContainerInk }
                    }
                    M3.Tooltip { text: Lang.t("Play a round"); shown: parent.hovered }
                }
            }
        }
    }

    // Two columns in wide windows: the computer on the left, Voidline and
    // updates on the right.
    GridLayout {
        Layout.fillWidth: true
        columns: page.width >= 860 ? 2 : 1
        columnSpacing: 24; rowSpacing: 24
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 24
            // ---- this computer -------------------------------------------------------------
            SegGroup {
                title: Lang.t("This computer")
                SegItem { icon: "computer"; hue: 0; lobes: 8; title: page.facts.host || Lang.t("Computer"); description: page.machine || page.unknown }
                SegItem {
                    icon: "deployed_code"; hue: 1; lobes: 4; title: Lang.t("Operating system")
                    description: [page.facts.os || page.unknown, page.facts.kernel ? "Linux " + page.facts.kernel : "",
                        page.since(page.facts.uptime) ? Lang.t("Up for %1", page.since(page.facts.uptime)) : ""].filter(x => x).join("  ·  ")
                }
                SegItem { icon: "memory"; hue: 2; lobes: 0; title: Lang.t("Processor"); description: [page.cpuName || page.unknown, page.cpuCores].filter(x => x).join("  ·  ") }
                SegItem { icon: "memory_alt"; hue: 3; lobes: 5; title: Lang.t("Memory"); description: page.facts.mem ? page.facts.mem.replace(/\.0$/, "") + " GB" : page.unknown }
                SegItem { icon: "developer_board"; hue: 4; lobes: 8; title: Lang.t("Graphics"); description: page.graphics.replace(/\n/g, "  ·  ") || page.unknown }
                SegItem {
                    icon: "monitor"; hue: 5; lobes: 4; title: Lang.t("Displays")
                    description: Quickshell.screens.map(s => s.name + " " + s.width + " × " + s.height).join("  ·  ") || page.unknown
                }
                SegItem {
                    icon: "window"; hue: 1; lobes: 9; title: Lang.t("Window manager")
                    description: (Compositor.name === "hyprland" ? "Hyprland" : (Compositor.name === "niri" ? "Niri" : page.unknown))
                        + (page.facts.wmversion ? " " + page.facts.wmversion : "")
                }
            }
            // Storage of the system drive, as a linear indicator.
            Rectangle {
                visible: page.disk.length === 2 && page.disk[0] > 0
                Layout.fillWidth: true
                implicitHeight: 112
                radius: M3.Md.cornerL
                color: M3.Md.surfaceContainer
                Column {
                    x: 24; y: 20
                    width: parent.width - 48
                    spacing: 12
                    Item {
                        width: parent.width; height: 24
                        M3.Txt { role: "titleMedium"; text: Lang.t("Storage"); anchors.verticalCenter: parent.verticalCenter }
                        M3.Txt { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: M3.Md.surfaceVariantInk
                            text: page.disk.length === 2 ? Lang.t("%1 free of %2", page.gb(page.disk[0] - page.disk[1]), page.gb(page.disk[0])) : "" }
                    }
                    Item {
                        width: parent.width; height: 8
                        readonly property real split: Math.max(0.02, page.diskUsed) * width
                        Rectangle { width: parent.split; height: 8; radius: 4; color: M3.Md.primary }
                        Rectangle { x: parent.split + 4; width: Math.max(0, parent.width - x); height: 8; radius: 4; color: M3.Md.secondaryContainer }
                        Rectangle { x: parent.width - 6; y: 2; width: 4; height: 4; radius: 2; color: M3.Md.primary }
                    }
                    M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("%1 % used · system drive /", Math.round(page.diskUsed * 100)) }
                }
            }
            M3.Button {
                variant: "tonal"
                icon: page.copied ? "check" : "content_copy"
                text: page.copied ? Lang.t("Copied") : Lang.t("Copy system info")
                onClicked: { Quickshell.clipboardText = page.summary(); page.copied = true; copiedTimer.restart() }
            }
        }
        ColumnLayout {
            Layout.fillWidth: true
            Layout.preferredWidth: 1
            Layout.alignment: Qt.AlignTop
            spacing: 24
            // ---- Voidline ------------------------------------------------------------------
            SegGroup {
                title: "Voidline"
                SegItem {
                    icon: page.vlBehind > 0 ? "new_releases" : "verified"
                    hue: 5
                    lobes: 9
                    title: page.vlUpdating ? Lang.t("Updating Voidline…")
                        : page.vlState === "checking" ? Lang.t("Checking…")
                        : page.vlState === "package" && page.vlBehind > 0 ? Lang.t("A new version of Voidline is installed")
                        : page.vlState === "package" ? Lang.t("Voidline matches the installed package")
                        : page.vlState === "ready" && page.vlBehind > 0 ? Lang.t("%1 upstream changes available", page.vlBehind)
                        : page.vlState === "ready" ? Lang.t("No new upstream commits")
                        : Lang.t("Voidline updates")
                    description: page.vlUpdating ? Lang.t("Downloading and installing. The shell restarts by itself when it is done.")
                        : page.vlState === "package" && page.vlBehind > 0 ? Lang.t("pacman installed version %1. Click Update to switch to it; the shell restarts.", page.vlPackage)
                        : page.vlState === "package" ? Lang.t("Version %1, installed with pacman. New versions come with your system updates.", page.vlPackage)
                        : page.vlState === "copied" ? Lang.t("No installation source recorded. Check published releases or reinstall from a trusted checkout.")
                        : page.vlState === "missing" ? Lang.t("The original installation folder is missing. Restore it or reinstall from its new location.")
                        : page.vlState === "local" ? Lang.t("This branch has local commits. Review its history before updating manually.")
                        : page.vlState === "unknown" ? Lang.t("Could not verify the installed version. Check Git and the installation source.")
                        : page.vlState === "nogit" ? Lang.t("Voidline was installed from a folder without git. Download it again with git clone to get updates here.")
                        : page.vlState === "detached" ? Lang.t("Detached Git checkout. Switch to a tracking branch or check published releases.")
                        : page.vlState === "noupstream" ? Lang.t("No remote tracking branch. Check git branch -vv or use the published releases link.")
                        : page.vlState === "offline" ? Lang.t("Git fetch failed. Check the network and remote access, then retry.")
                        : page.vlState === "ready" && page.vlChanged ? Lang.t("Files in the Voidline folder were changed by hand. Update in a terminal with git, so nothing of yours is lost.")
                        : page.vlState === "ready" && page.vlBehind > 0 ? Lang.t("%1 changes:", page.vlBehind) + "\n" + page.vlNews.map(n => "•  " + n).join("\n")
                        : page.vlState === "ready" ? Lang.t("Installed version: %1", Shell.version) + (page.vlCommit ? "  ·  Git " + page.vlCommit : "")
                        : ""
                    clickable: page.vlState !== "checking" && !page.vlUpdating
                    onClicked: page.checkVoidline()
                    Row {
                        spacing: 8
                        Pressable {
                            visible: (page.vlState === "ready" || page.vlState === "package") && page.vlBehind > 0 && !page.vlChanged && !page.vlUpdating
                            anchors.verticalCenter: parent.verticalCenter
                            width: 120
                            height: 42
                            color: M3.Md.primary
                            tint: M3.Md.primaryInk
                            onClicked: page.updateVoidline()
                            Label { anchors.centerIn: parent; text: Lang.t("Update"); font.weight: Font.Bold; color: M3.Md.primaryInk }
                        }
                        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "refresh"; size: 22; color: M3.Md.surfaceVariantInk; visible: !page.vlUpdating }
                    }
                }
                SegItem {
                    icon: "widgets"
                    hue: 2
                    lobes: 8
                    title: Lang.t("Built with")
                    description: Lang.t("Quickshell %1 and Material 3 Expressive", page.facts.qs || "")
                }
                SegItem {
                    icon: "new_releases"
                    hue: 0
                    lobes: 0
                    title: Lang.t("Releases")
                    description: "github.com/ShadowOkami4/voidline/releases"
                    clickable: true
                    onClicked: Apps.openUrl("https://github.com/ShadowOkami4/voidline/releases")
                    MIcon { icon: "arrow_outward"; size: 22; color: M3.Md.surfaceVariantInk }
                }
                SegItem {
                    icon: "code"
                    hue: 4
                    lobes: 5
                    title: Lang.t("Source code")
                    description: "github.com/ShadowOkami4/voidline"
                    clickable: true
                    onClicked: Apps.openUrl("https://github.com/ShadowOkami4/voidline")
                    MIcon { icon: "arrow_outward"; size: 22; color: M3.Md.surfaceVariantInk }
                }
                SegItem {
                    icon: "public"
                    hue: 5
                    lobes: 8
                    title: Lang.t("Website")
                    description: "shadowokami.com/Voidline"
                    clickable: true
                    onClicked: Apps.openUrl("https://shadowokami.com/Voidline")
                    MIcon { icon: "arrow_outward"; size: 22; color: M3.Md.surfaceVariantInk }
                }
            }

            SegGroup {
                title: Lang.t("System updates")
                SegItem {
                    icon: "system_update_alt"
                    hue: 0
                    lobes: 5
                    title: page.checking ? Lang.t("Checking…") : (page.updates === "" ? "Updates"
                        : (page.updates === "missing" || page.updates === "unknown" ? "Updates" : (page.updates === "0" ? Lang.t("Up to date") : page.updates + Lang.t(" updates available"))))
                    description: page.updates === "unknown" ? Lang.t("Package check failed. Check your connection and retry.")
                        : page.updates === "missing" ? Lang.t("Checking needs the package “pacman-contrib”.")
                        : (parseInt(page.updates) > 0 ? Lang.t("Install them in a terminal with:  sudo pacman -Syu") : Lang.t("Looks for new package versions. Nothing is installed."))
                    clickable: !page.checking
                    onClicked: check.running = true
                    Row {
                        spacing: 8
                        Pressable {
                            visible: parseInt(page.updates) > 0
                            anchors.verticalCenter: parent.verticalCenter
                            width: 104
                            height: 42
                            color: M3.Md.primary
                            tint: M3.Md.primaryInk
                            // Runs in a terminal so you see what happens and can type the password.
                            onClicked: Quickshell.execDetached([...Apps.cleanEnv,
                                Apps.terminal, "-e", "sh", "-c", "sudo pacman -Syu; echo; echo 'Done. Press Enter to close.'; read _"])
                            Label { anchors.centerIn: parent; text: Lang.t("Install"); font.weight: Font.Bold; color: M3.Md.primaryInk }
                        }
                        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "refresh"; size: 22; color: M3.Md.surfaceVariantInk }
                    }
                }
            }
            SegGroup {
                title: Lang.t("Settings")
                SegItem {
                    icon: "description"
                    hue: 3
                    lobes: 0
                    title: Lang.t("Settings file")
                    description: Config.path.replace(Quickshell.env("HOME"), "~")
                    clickable: true
                    onClicked: Apps.openUrl("file://" + Config.dir)
                    MIcon { icon: "folder_open"; size: 22; color: M3.Md.surfaceVariantInk }
                }
            }
        }
    }
}
