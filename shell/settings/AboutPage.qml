import Quickshell
import Quickshell.Widgets
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

ColumnLayout {
    id: page
    spacing: 24

    // Read once when the page opens.
    property var facts: ({})
    Process {
        running: true
        command: ["sh", "-c", "echo \"host=$(cat /etc/hostname 2>/dev/null)\"; . /etc/os-release 2>/dev/null; echo \"os=$PRETTY_NAME\"; echo \"kernel=$(uname -r)\"; echo \"cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ //')\"; echo \"mem=$(awk '/MemTotal/ {printf \"%.0f\", $2/1048576}' /proc/meminfo)\"; echo \"gpu=$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed -E 's/.*: //; s/ \\(rev.*//' | paste -sd '|')\"; echo \"model=$(cat /sys/class/dmi/id/product_version 2>/dev/null)\""]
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
    // Hero: big type next to an oversized expressive shape.
    ClippingRectangle {
        Layout.fillWidth: true
        implicitHeight: 190
        radius: Theme.cornerXXL
        color: Theme.primaryContainer

        // A soft glow, and the Voidline logo in front of it.
        Blob {
            x: parent.width - 330
            y: -70
            size: 330
            lobes: 9
            turn: 0.3
            fill: Theme.primary
            opacity: 0.35
        }
        LogoMark {
            id: heroLogo
            x: parent.width - 268
            y: (parent.height - height) / 2
            size: 210
            // A slow, gentle float.
            transform: Translate {
                SequentialAnimation on y {
                    loops: Animation.Infinite
                    running: !Config.reduceMotion
                    NumberAnimation { from: -6; to: 6; duration: 2800; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 6; to: -6; duration: 2800; easing.type: Easing.InOutSine }
                }
            }
        }

        Column {
            anchors.verticalCenter: parent.verticalCenter
            x: 32
            spacing: 6
            Label {
                text: "Voidline"
                font.pixelSize: 56
                font.weight: Font.Black
                font.letterSpacing: -1.5
                color: Theme.inkOnPrimaryContainer
            }
            Rectangle {
                width: versionLabel.implicitWidth + 24
                height: 30
                radius: 15
                color: Theme.inkOnPrimaryContainer
                Label {
                    id: versionLabel
                    anchors.centerIn: parent
                    text: Shell.version
                    font.pixelSize: Theme.textLabel
                    font.weight: Font.Bold
                    color: Theme.primaryContainer
                }
            }
        }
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
    }).join("  ·  ")

    SegGroup {
        title: Lang.t("This computer")
        SegItem { icon: "computer"; hue: 0; lobes: 8; title: page.facts.host || "Computer"; description: page.facts.model || "" }
        SegItem { icon: "deployed_code"; hue: 1; lobes: 4; title: Lang.t("Operating system"); description: (page.facts.os || "") + (page.facts.kernel ? "  ·  Linux " + page.facts.kernel : "") }
        SegItem { icon: "memory"; hue: 2; lobes: 0; title: Lang.t("Processor"); description: page.facts.cpu || "" }
        SegItem { icon: "memory_alt"; hue: 3; lobes: 5; title: Lang.t("Memory"); description: page.facts.mem ? page.facts.mem + " GB" : "" }
        SegItem { icon: "developer_board"; hue: 4; lobes: 8; title: Lang.t("Graphics"); description: page.graphics }
    }

    // Counts pending updates without changing anything (pacman-contrib).
    property string updates: ""
    property bool checking: false
    Process {
        id: check
        command: ["sh", "-c", "command -v checkupdates >/dev/null || { echo missing; exit 0; }; checkupdates 2>/dev/null | wc -l"]
        onStarted: page.checking = true
        stdout: StdioCollector { onStreamFinished: { page.updates = text.trim(); page.checking = false } }
    }
    SegGroup {
        title: "Software"
        SegItem {
            icon: "system_update_alt"
            hue: 0
            lobes: 5
            title: page.checking ? Lang.t("Checking…") : (page.updates === "" ? "Updates"
                : (page.updates === "missing" ? "Updates" : (page.updates === "0" ? Lang.t("Up to date") : page.updates + Lang.t(" updates available"))))
            description: page.updates === "missing" ? Lang.t("Checking needs the package “pacman-contrib”.")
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
                    color: Theme.primary
                    tint: Theme.inkOnPrimary
                    // Runs in a terminal so you see what happens and can type the password.
                    onClicked: Quickshell.execDetached(["env", "-u", "QT_SCALE_FACTOR", "-u", "VOIDLINE_UI_SCALE", "-u", "MALLOC_CONF", ...Apps.appEnv,
                        Apps.terminal, "-e", "sh", "-c", "sudo pacman -Syu; echo; echo 'Done. Press Enter to close.'; read _"])
                    Label { anchors.centerIn: parent; text: Lang.t("Install"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                }
                MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "refresh"; size: 22; color: Theme.inkMuted }
            }
        }
    }

    // ---- Voidline itself ------------------------------------------------------------
    // install.sh notes the folder it was run from. When that is a git
    // checkout, new versions are fetched from there and installed the same way.
    property string vlState: ""     // "" | checking | nogit | offline | noupstream | ready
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
        command: ["sh", "-c", `
src=$(cat "$1/source.txt" 2>/dev/null)
# A pacman package: pacman brings new versions; "behind" means the shell
# still runs the files of an older one.
if [ -n "$src" ] && [ -f "$src/build.txt" ] && [ ! -e "$src/.git" ]; then
    echo "@@package $(cat "$src/build.txt")"
    [ "$(cat "$1/build.txt" 2>/dev/null)" = "$(cat "$src/build.txt")" ] && echo "@@behind 0" || echo "@@behind 1"
    exit 0
fi
[ -n "$src" ] && [ -e "$src/.git" ] || { echo "@@nogit"; exit 0; }
cd "$src" || exit 0
echo "@@commit $(git log -1 --format=%h 2>/dev/null)"
git symbolic-ref -q HEAD >/dev/null || { echo "@@detached"; exit 0; }
git rev-parse --abbrev-ref '@{u}' >/dev/null 2>&1 || { echo "@@noupstream"; exit 0; }
timeout 20 git fetch --quiet 2>/dev/null || { echo "@@offline"; exit 0; }
[ -z "$(git status --porcelain 2>/dev/null)" ] || echo "@@changed"
echo "@@behind $(git rev-list --count 'HEAD..@{u}')"
git log --format='@@news %s' 'HEAD..@{u}' | head -n 6
true`, "sh", Quickshell.shellDir]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text
                page.vlCommit = (t.match(/@@commit (\w+)/) || ["", ""])[1]
                page.vlChanged = t.includes("@@changed")
                page.vlBehind = parseInt((t.match(/@@behind (\d+)/) || ["", "0"])[1]) || 0
                page.vlNews = t.split("\n").filter(l => l.startsWith("@@news ")).map(l => l.slice(7))
                page.vlPackage = (t.match(/@@package (\S+)/) || ["", ""])[1]
                page.vlState = page.vlPackage.length > 0 ? "package" : t.includes("@@nogit") ? "nogit" : (t.includes("@@detached") ? "detached" : t.includes("@@noupstream") ? "noupstream"
                    : (t.includes("@@offline") ? "offline" : "ready"))
            }
        }
    }
    function updateVoidline() {
        vlUpdating = true
        // Detached: the update restarts the shell, and with it this window.
        Quickshell.execDetached(["setsid", "sh", Quickshell.shellDir + "/update.sh"])
    }
    SegGroup {
        title: "Voidline"
        SegItem {
            icon: page.vlBehind > 0 ? "new_releases" : "verified"
            hue: 5
            lobes: 9
            title: page.vlUpdating ? Lang.t("Updating Voidline…")
                : page.vlState === "checking" ? Lang.t("Checking…")
                : page.vlState === "package" && page.vlBehind > 0 ? Lang.t("A new version of Voidline is installed")
                : page.vlState === "package" ? Lang.t("Voidline is up to date")
                : page.vlState === "ready" && page.vlBehind > 0 ? Lang.t("A new version of Voidline is ready")
                : page.vlState === "ready" ? Lang.t("Voidline is up to date")
                : Lang.t("Voidline updates")
            description: page.vlUpdating ? Lang.t("Downloading and installing. The shell restarts by itself when it is done.")
                : page.vlState === "package" && page.vlBehind > 0 ? Lang.t("pacman installed version %1. Click Update to switch to it; the shell restarts.", page.vlPackage)
                : page.vlState === "package" ? Lang.t("Version %1, installed with pacman. New versions come with your system updates.", page.vlPackage)
                : page.vlState === "nogit" ? Lang.t("Voidline was installed from a folder without git. Download it again with git clone to get updates here.")
                : page.vlState === "detached" ? Lang.t("Detached Git checkout. Switch to a tracking branch or check published releases.")
                : page.vlState === "noupstream" ? Lang.t("The Voidline folder follows no branch on the internet, so there is nothing to compare with.")
                : page.vlState === "offline" ? Lang.t("Could not reach the internet. Try again later.")
                : page.vlState === "ready" && page.vlChanged ? Lang.t("Files in the Voidline folder were changed by hand. Update in a terminal with git, so nothing of yours is lost.")
                : page.vlState === "ready" && page.vlBehind > 0 ? Lang.t("%1 changes:", page.vlBehind) + "\n" + page.vlNews.map(n => "•  " + n).join("\n")
                : page.vlState === "ready" ? Lang.t("Installed version: %1", Shell.version + (page.vlCommit ? " (" + page.vlCommit + ")" : ""))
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
                    color: Theme.primary
                    tint: Theme.inkOnPrimary
                    onClicked: page.updateVoidline()
                    Label { anchors.centerIn: parent; text: Lang.t("Update"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
                }
                MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "refresh"; size: 22; color: Theme.inkMuted; visible: !page.vlUpdating }
            }
        }
    }

    SegGroup {
        title: "Shell"
        SegItem {
            icon: "open_in_new"
            title: Lang.t("Check published releases")
            description: "github.com/ShadowOkami4/voidline/releases"
            clickable: true
            onClicked: Apps.openUrl("https://github.com/ShadowOkami4/voidline/releases")
        }
        SegItem {
            icon: "window"
            hue: 1
            lobes: 4
            title: Lang.t("Window manager")
            description: Compositor.name === "hyprland" ? "Hyprland" : (Compositor.name === "niri" ? "Niri" : Lang.t("Not detected"))
        }
        SegItem {
            icon: "widgets"
            hue: 2
            lobes: 8
            title: Lang.t("Built with")
            description: Lang.t("Quickshell and Material 3 Expressive")
        }
        SegItem {
            icon: "description"
            hue: 3
            lobes: 0
            title: Lang.t("Settings file")
            description: Config.path.replace(Quickshell.env("HOME"), "~")
        }
    }

    SegGroup {
        title: Lang.t("Project")
        SegItem {
            icon: "code"
            hue: 4
            lobes: 5
            title: Lang.t("Source code")
            description: "github.com/ShadowOkami4/voidline"
            clickable: true
            onClicked: Apps.openUrl("https://github.com/ShadowOkami4/voidline")
            MIcon { icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
        SegItem {
            icon: "public"
            hue: 5
            lobes: 8
            title: Lang.t("Website")
            description: "shadowokami.com/Voidline"
            clickable: true
            onClicked: Apps.openUrl("https://shadowokami.com/Voidline")
            MIcon { icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
        }
    }
}
