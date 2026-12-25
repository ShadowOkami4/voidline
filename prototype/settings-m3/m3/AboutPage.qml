import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.compositor
import qs.widgets

// Info: who Voidline is (hero with version and update check), this device
// (hardware as a list, storage with a progress bar) and the software stack.
// Two columns in wide windows, one below. Facts are read once, read-only.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property var facts: ({})
    property string update: "idle"     // idle | checking | current
    readonly property string unknown: "Unbekannt"

    Process {
        running: true
        command: ["sh", "-c", `
echo "host=$(cat /etc/hostname 2>/dev/null || uname -n)"
. /etc/os-release 2>/dev/null; echo "os=$PRETTY_NAME"
echo "kernel=$(uname -r)"
echo "cpu=$(grep -m1 'model name' /proc/cpuinfo | cut -d: -f2- | sed 's/^ //')"
echo "cores=$(grep -c '^processor' /proc/cpuinfo)"
echo "mem=$(awk '/MemTotal/ {printf "%.1f", $2/1048576}' /proc/meminfo)"
echo "memfree=$(awk '/MemAvailable/ {printf "%.1f", $2/1048576}' /proc/meminfo)"
echo "gpu=$(lspci 2>/dev/null | grep -iE 'vga|3d|display' | sed -E 's/.*: //; s/ \\(rev.*//' | head -n1)"
echo "board=$(cat /sys/class/dmi/id/board_name 2>/dev/null)"
echo "uptime=$(cut -d. -f1 /proc/uptime)"
echo "disk=$(df -B1 / 2>/dev/null | awk 'NR==2 {print $2" "$3}')"
echo "pkgs=$(pacman -Qq 2>/dev/null | wc -l)"
echo "qs=$(qs --version 2>/dev/null | head -n1 | awk '{print $2}')"
echo "qt=$(pacman -Q qt6-base 2>/dev/null | awk '{print $2}' | cut -d- -f1)"
if command -v hyprctl >/dev/null && [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then echo "wm=Hyprland $(hyprctl version -j 2>/dev/null | sed -n 's/.*"version": *"\\([^"]*\\)".*/\\1/p' | head -n1)"
elif command -v niri >/dev/null && [ -n "$NIRI_SOCKET" ]; then echo "wm=Niri $(niri --version 2>/dev/null | awk '{print $2}')"; fi`]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {}
                for (const line of text.split("\n")) { const i = line.indexOf("="); if (i > 0) out[line.slice(0, i)] = line.slice(i + 1).trim() }
                page.facts = out
            }
        }
    }
    readonly property string cpu: String(facts.cpu || "").replace(/\((R|TM)\)/g, "").replace(/\s+\d+-Core Processor$/, "").replace(/ CPU @.*$/, "").trim()
    readonly property var disk: (facts.disk || "").split(" ").map(Number)
    readonly property real diskUsed: disk.length === 2 && disk[0] > 0 ? disk[1] / disk[0] : 0
    readonly property string uptime: {
        const s = Number(facts.uptime || 0), d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return s ? (d ? d + " T " : "") + h + " Std " + m + " Min" : ""
    }
    function gb(b) { return b >= 1e12 ? (b / 1e12).toFixed(1) + " TB" : Math.round(b / 1e9) + " GB" }
    function summary() {
        return ["Voidline " + Proto.version + " " + Proto.codename, facts.os, "Kernel " + facts.kernel, facts.wm, "Quickshell " + facts.qs, "Qt " + facts.qt,
                "CPU: " + cpu + " (" + facts.cores + " Threads)", "GPU: " + facts.gpu, "RAM: " + facts.mem + " GB"].filter(x => x).join("\n")
    }
    Timer { id: checking; interval: 1800; onTriggered: page.update = "current" }

    Column {
        width: parent.width
        spacing: 24

        // ---- hero ----
        Card {
            width: parent.width
            height: hero.height + 64
            variant: "primary"
            radius: Md.cornerXXL
            clip: true
            Blob {   // a large decorative shape behind the logo
                x: page.wide ? parent.width - 300 : parent.width - 180
                y: -60
                size: page.wide ? 380 : 260
                lobes: 9
                fill: Md.alpha(Md.primary, 0.14)
                turn: 0.3
            }
            Column {
                id: hero
                x: 32; y: 32
                width: parent.width - 64
                spacing: 24
                Row {
                    spacing: 24
                    Rectangle {
                        width: 104; height: 104; radius: Md.cornerXL
                        color: Md.surfaceContainerLowest
                        LogoMark { anchors.centerIn: parent; size: 72 }
                    }
                    Column {
                        anchors.verticalCenter: parent.verticalCenter
                        Txt { role: "displaySmall"; emphasized: true; text: "Voidline"; color: Md.primaryContainerInk }
                        Row {
                            spacing: 8
                            Txt { role: "titleMedium"; text: "Version " + Proto.version; color: Md.primaryContainerInk; anchors.verticalCenter: parent.verticalCenter }
                            // The codename as a small chip with a sparkle.
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: cn.implicitWidth + 20; height: 28; radius: 14
                                color: Md.primary
                                Row { id: cn; anchors.centerIn: parent; spacing: 4
                                    Icon { name: "auto_awesome"; size: 16; filled: true; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter }
                                    Txt { role: "labelLarge"; emphasized: true; text: Proto.codename; color: Md.primaryInk; anchors.verticalCenter: parent.verticalCenter } }
                            }
                        }
                    }
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: [page.facts.os, page.facts.wm, page.facts.qs ? "Quickshell " + page.facts.qs : "", page.facts.qt ? "Qt " + page.facts.qt : ""].filter(x => x)
                        Rectangle {   // assist chips (static)
                            required property string modelData
                            height: 32; width: chipT.implicitWidth + 24; radius: Md.cornerS
                            color: "transparent"; border.width: 1; border.color: Md.alpha(Md.primaryContainerInk, 0.4)
                            Txt { id: chipT; anchors.centerIn: parent; role: "labelLarge"; text: modelData; color: Md.primaryContainerInk }
                        }
                    }
                }
                Row {
                    spacing: 12
                    Button {
                        size: "medium"
                        enabled: page.update !== "checking"
                        icon: page.update === "current" ? "check_circle" : "system_update"
                        text: page.update === "checking" ? "Suche …" : page.update === "current" ? "Voidline ist aktuell" : "Nach Updates suchen"
                        onClicked: { page.update = "checking"; checking.restart() }
                    }
                    Button { size: "medium"; variant: "outlined"; content: Md.primaryContainerInk; border.color: Md.alpha(Md.primaryContainerInk, 0.5); icon: "description"; text: "Versionshinweise"; onClicked: page.Window.window.snack("Versionshinweise öffnen (im Prototyp nicht verbunden)") }
                }
                // Linear progress while checking (indeterminate).
                Item {
                    width: parent.width; height: 4
                    visible: page.update === "checking"
                    clip: true
                    Rectangle { anchors.fill: parent; radius: 2; color: Md.alpha(Md.primary, 0.25) }
                    Rectangle {
                        height: 4; radius: 2; width: parent.width * 0.3; color: Md.primary
                        NumberAnimation on x { running: page.update === "checking"; loops: Animation.Infinite; from: -page.width * 0.3; to: page.width; duration: 1200; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized }
                    }
                }
            }
        }

        Grid {
            id: cols
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24
            rowSpacing: 24
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            Column {
                width: cols.colW
                spacing: 24
                ListGroup {
                    width: parent.width
                    title: "Dieses Gerät"
                    action: "Kopieren"
                    onActionClicked: { Quickshell.clipboardText = page.summary(); page.Window.window.snack("Systeminformationen kopiert") }
                    ListItem { icon: "computer"; accent: 0; lobes: 4; headline: page.facts.host || page.unknown; supporting: page.facts.board ? "Mainboard " + page.facts.board : "Gerätename" }
                    ListItem { icon: "memory"; accent: 1; lobes: 8; headline: page.cpu || page.unknown; supporting: page.facts.cores ? page.facts.cores + " Threads · Prozessor" : "Prozessor" }
                    ListItem { icon: "developer_board"; accent: 2; lobes: 5; headline: page.facts.gpu || page.unknown; supporting: "Grafik" }
                    ListItem { icon: "memory_alt"; accent: 3; lobes: 0; headline: page.facts.mem ? page.facts.mem + " GB" : page.unknown; supporting: page.facts.memfree ? page.facts.memfree + " GB verfügbar · Arbeitsspeicher" : "Arbeitsspeicher" }
                }
                // Storage, with a linear progress indicator.
                Card {
                    width: parent.width
                    height: 112
                    variant: "low"
                    radius: Md.cornerL
                    Column {
                        x: 24; y: 20
                        width: parent.width - 48
                        spacing: 12
                        Item {
                            width: parent.width; height: 24
                            Txt { role: "titleMedium"; text: "Speicher"; anchors.verticalCenter: parent.verticalCenter }
                            Txt { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: Md.surfaceVariantInk
                                text: page.disk.length === 2 ? page.gb(page.disk[0] - page.disk[1]) + " frei von " + page.gb(page.disk[0]) : "" }
                        }
                        Item {
                            width: parent.width; height: 8
                            readonly property real split: Math.max(0.02, page.diskUsed) * width
                            Rectangle { width: parent.split; height: 8; radius: 4; color: Md.primary
                                Behavior on width { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } } }
                            Rectangle { x: parent.split + 4; width: Math.max(0, parent.width - x); height: 8; radius: 4; color: Md.secondaryContainer }
                            Rectangle { x: parent.width - 6; y: 2; width: 4; height: 4; radius: 2; color: Md.primary }
                        }
                        Txt { role: "bodySmall"; color: Md.surfaceVariantInk; text: Math.round(page.diskUsed * 100) + " % belegt · Systemlaufwerk /" }
                    }
                }
            }

            Column {
                width: cols.colW
                spacing: 24
                ListGroup {
                    width: parent.width
                    title: "Software"
                    ListItem { icon: "deployed_code"; accent: 4; lobes: 9; headline: page.facts.os || page.unknown; supporting: page.facts.pkgs ? page.facts.pkgs + " Pakete installiert" : "Betriebssystem" }
                    ListItem { icon: "terminal"; accent: 5; lobes: 4; headline: page.facts.kernel || page.unknown; supporting: "Kernel" }
                    ListItem { icon: "select_window"; accent: 0; lobes: 5; headline: page.facts.wm || page.unknown; supporting: "Fenstermanager" }
                    ListItem { icon: "widgets"; accent: 1; lobes: 8; headline: "Quickshell " + (page.facts.qs || "?") + " · Qt " + (page.facts.qt || "?"); supporting: "Grundlage der Shell" }
                    ListItem { icon: "schedule"; accent: 2; lobes: 0; headline: page.uptime || page.unknown; supporting: "Laufzeit seit dem Start" }
                }
                ListGroup {
                    width: parent.width
                    title: "Voidline"
                    ListItem { icon: "monitor"; accent: 3; lobes: 4; headline: Proto.monitors.length + " Bildschirme"; supporting: "Anordnung und Skalierung"; chevron: true; onClicked: Proto.page = "displays" }
                    ListItem { icon: "dashboard_customize"; accent: 1; lobes: 8; headline: "Style " + Proto.styleNames[Proto.style]; supporting: "Intensität " + Proto.intensityName(Proto.intensity); chevron: true; onClicked: Proto.page = "styles" }
                    ListItem { icon: "code"; accent: 5; lobes: 5; headline: "Quelltext und Lizenz"; supporting: "Voidline ist freie Software"; chevron: true; onClicked: page.Window.window.snack("Projektseite öffnen (im Prototyp nicht verbunden)") }
                }
            }
        }
    }
}
