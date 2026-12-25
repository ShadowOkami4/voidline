import Quickshell.Io
import QtQuick
import qs.core
import qs.widgets

// Energie & Sperre. Top: the battery as a large expressive card beside the
// energy mode. Middle: one timeline for "when you do nothing" — lock, screen
// off, sleep — whose markers move as the steps are set. Bottom: the lock
// screen (a live preview and its options) and the battery care options.
// On a PC (no battery) the top card shows live readings instead — CPU load
// and temperature, the graphics card's draw — and the battery care becomes
// waking, power button and the batteries of wireless devices. Readings are
// real and read-only; every setting is simulated, "Jetzt sperren" does not
// lock this session.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    readonly property var steps: [
        { key: "lockAfter", icon: "lock", name: "Sperren", accent: 0 },
        { key: "screenOffAfter", icon: "desktop_access_disabled", name: "Bildschirm aus", accent: 2 },
        { key: "sleepAfter", icon: "bedtime", name: Proto.laptop ? "Ruhezustand" : "Bereitschaft", accent: 4 }
    ]
    // Set one step; the others keep their order (lock ≤ screen off ≤ sleep).
    function setStep(i, m) {
        const keys = steps.map(s => s.key)
        Proto[keys[i]] = m
        if (m === 0) return
        for (let j = i + 1; j < 3; j++) if (Proto[keys[j]] !== 0 && Proto[keys[j]] < m) Proto[keys[j]] = m
        for (let j = 0; j < i; j++) if (Proto[keys[j]] > m) Proto[keys[j]] = m
    }
    // ---- live readings (PC) ----
    property var live: ({})
    property var cpuPrev: null
    property real cpuLoad: 0
    property var cpuHist: []
    property var gpuHist: []
    property bool wakeInput: true
    property bool wakeLan: false
    readonly property var devices: (live.devices || [])
    Timer {
        interval: 2000; repeat: true; triggeredOnStart: true
        running: !Proto.laptop && page.visible
        onTriggered: if (!reader.running) reader.running = true
    }
    Process {
        id: reader
        command: ["sh", "-c", `
head -n1 /proc/stat | awk '{print "cpu=" $2+$3+$4+$5+$6+$7+$8 " " $5+$6}'
for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name)" = coretemp ] && echo "ctemp=$(cat $h/temp1_input)"; done
command -v nvidia-smi >/dev/null && echo "gpu=$(nvidia-smi --query-gpu=temperature.gpu,power.draw,utilization.gpu,power.limit --format=csv,noheader,nounits | head -n1)"
for p in /sys/class/power_supply/*; do [ "$(cat $p/scope 2>/dev/null)" = Device ] && echo "dev=$(cat $p/model_name 2>/dev/null)|$(cat $p/capacity 2>/dev/null)|$(cat $p/status 2>/dev/null)"; done
echo "swap=$(($(wc -l < /proc/swaps) - 1))"
echo "sleep=$(cat /sys/power/mem_sleep 2>/dev/null)"`]
        stdout: StdioCollector {
            onStreamFinished: {
                const o = { devices: [] }
                for (const line of text.split("\n")) {
                    const i = line.indexOf("="); if (i < 0) continue
                    const k = line.slice(0, i), v = line.slice(i + 1).trim()
                    if (k === "dev") { const f = v.split("|"); o.devices.push({ name: f[0], percent: Number(f[1]), status: f[2] }) }
                    else o[k] = v
                }
                const c = (o.cpu || "").split(" ").map(Number)
                if (c.length === 2 && page.cpuPrev) {
                    const dt = c[0] - page.cpuPrev[0], di = c[1] - page.cpuPrev[1]
                    page.cpuLoad = dt > 0 ? Math.max(0, Math.min(1, 1 - di / dt)) : 0
                    page.cpuHist = page.cpuHist.concat([page.cpuLoad]).slice(-40)
                }
                if (c.length === 2) page.cpuPrev = c
                const g = (o.gpu || "").split(",").map(x => Number(x))
                o.gpuTemp = g[0]; o.gpuWatt = g[1]; o.gpuLoad = g[2]; o.gpuLimit = g[3]
                if (!isNaN(g[1])) page.gpuHist = page.gpuHist.concat([g[1] / (g[3] || 220)]).slice(-40)
                page.live = o
            }
        }
    }
    readonly property string leftText: {
        const h = Math.floor(Proto.battery.left / 60), m = Proto.battery.left % 60
        return Proto.battery.charging ? "Lädt · voll in ca. 40 Min" : "Noch ca. " + h + " Std " + m + " Min"
    }

    Column {
        width: parent.width
        spacing: 32

        // ---- battery + energy mode ----
        Grid {
            id: top
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 16; rowSpacing: 16
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            Card {
                id: bat
                visible: Proto.laptop
                width: top.colW
                height: 248
                variant: Proto.laptop && Proto.battery.percent <= 20 && !Proto.battery.charging ? "tertiary" : "primary"
                radius: Md.cornerXXL
                clip: true
                Column {
                    x: 28; y: 24
                    width: parent.width - 56
                    spacing: 4
                    Row {
                        spacing: 8
                        Icon { name: Proto.laptop ? (Proto.battery.charging ? "battery_charging_full" : "battery_horiz_075") : "power"; filled: true; color: bat.ink; anchors.verticalCenter: parent.verticalCenter }
                        Txt { role: "titleMedium"; text: Proto.laptop ? "Akku" : "Netzbetrieb"; color: bat.ink; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row {
                        spacing: 4
                        visible: Proto.laptop
                        Txt { role: "displayLarge"; emphasized: true; text: Proto.battery.percent; color: bat.ink }
                        Txt { role: "headlineSmall"; text: "%"; color: bat.ink; anchors.baseline: parent.children[0].baseline }
                    }
                    Txt { visible: !Proto.laptop; role: "headlineMedium"; emphasized: true; text: "Kein Akku"; color: bat.ink; topPadding: 12; bottomPadding: 8 }
                    Txt { role: "bodyMedium"; color: bat.ink; opacity: 0.85
                        text: Proto.laptop ? page.leftText + (Proto.chargeLimit ? " · Ladegrenze 80 %" : "") : "Dieser PC hängt direkt am Netz. Energiemodus und Ruhezustand gelten trotzdem." ; width: parent.width; wrapMode: Text.WordWrap }
                }
                // The battery drawn as an expressive bar: fill, gap, rest, cap.
                Item {
                    visible: Proto.laptop
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 28 }
                    height: 40
                    readonly property real usable: width - 12
                    readonly property real split: usable * Proto.battery.percent / 100
                    Rectangle { width: parent.split; height: 40; radius: 14; color: bat.ink
                        Behavior on width { NumberAnimation { duration: Md.long2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                        Icon { visible: Proto.battery.charging; anchors.centerIn: parent; name: "bolt"; filled: true; color: bat.color } }
                    Rectangle { x: parent.split + 4; width: Math.max(0, parent.usable - parent.split - 4); height: 40; radius: 14; color: Md.alpha(bat.ink, 0.18) }
                    Rectangle { x: parent.usable + 4; y: 12; width: 8; height: 16; radius: 4; color: Md.alpha(bat.ink, 0.18) }
                    // The charge limit as a notch.
                    Rectangle { visible: Proto.chargeLimit; x: parent.usable * 0.8 - 1; y: -6; width: 2; height: 52; radius: 1; color: bat.ink; opacity: 0.6 }
                }
                Chip {   // prototype only: preview laptop / desktop
                    anchors { right: parent.right; top: parent.top; margins: 20 }
                    text: Proto.laptop ? "Vorschau: Laptop" : "Vorschau: PC"
                    icon: Proto.laptop ? "laptop" : "desktop_windows"
                    selected: false
                    onClicked: Proto.laptop = !Proto.laptop
                }
            }


            // ---- PC: live readings instead of a battery ----
            Card {
                id: pcCard
                visible: !Proto.laptop
                width: top.colW
                height: 248
                variant: "primary"
                radius: Md.cornerXXL
                clip: true
                Column {
                    x: 28; y: 24
                    width: parent.width - 56
                    spacing: 2
                    Row {
                        spacing: 8
                        Icon { name: "desktop_windows"; filled: true; color: pcCard.ink; anchors.verticalCenter: parent.verticalCenter }
                        Txt { role: "titleMedium"; text: "Dieser PC · am Netz"; color: pcCard.ink; anchors.verticalCenter: parent.verticalCenter }
                    }
                    Row {
                        spacing: 6
                        Txt { id: watt; role: "displayLarge"; emphasized: true; text: isNaN(page.live.gpuWatt) || page.live.gpuWatt === undefined ? "–" : Math.round(page.live.gpuWatt); color: pcCard.ink }
                        Txt { role: "headlineSmall"; text: "W"; color: pcCard.ink; anchors.baseline: watt.baseline }
                    }
                    Txt { role: "bodyMedium"; color: pcCard.ink; opacity: 0.85; width: parent.width; elide: Text.ElideRight
                        text: "zieht die Grafikkarte gerade" + (page.live.gpuLimit ? " · bis " + Math.round(page.live.gpuLimit) + " W möglich" : "") }
                }
                // Three readings as tonal tiles, each with a short history.
                Row {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 20 }
                    height: 64
                    spacing: 8
                    Repeater {
                        model: [
                            { label: "CPU-Last", value: Math.round(page.cpuLoad * 100) + " %", hist: page.cpuHist },
                            { label: "CPU", value: page.live.ctemp ? Math.round(page.live.ctemp / 1000) + " °C" : "–", hist: [] },
                            { label: "Grafik", value: page.live.gpuTemp ? Math.round(page.live.gpuTemp) + " °C · " + Math.round(page.live.gpuLoad) + " %" : "–", hist: page.gpuHist }
                        ]
                        Rectangle {
                            id: tile
                            required property var modelData
                            width: (parent.width - 16) / 3; height: 64
                            radius: Md.cornerL
                            color: Md.alpha(pcCard.ink, 0.12)
                            Canvas {   // sparkline
                                anchors.fill: parent
                                property var hist: tile.modelData.hist
                                property color ink: pcCard.ink
                                onHistChanged: requestPaint()
                                onPaint: {
                                    const c = getContext("2d"); c.reset()
                                    if (!hist || hist.length < 2) return
                                    const w = width, h = height, n = hist.length
                                    c.beginPath(); c.moveTo(0, h)
                                    for (let i = 0; i < n; i++) c.lineTo(w - (n - 1 - i) * (w / 39), h - 6 - hist[i] * (h - 16))
                                    c.lineTo(w, h); c.closePath()
                                    c.fillStyle = Qt.rgba(ink.r, ink.g, ink.b, 0.16); c.fill()
                                }
                            }
                            Column {
                                x: 12; anchors.verticalCenter: parent.verticalCenter
                                Txt { role: "labelMedium"; text: tile.modelData.label; color: pcCard.ink; opacity: 0.8 }
                                Txt { role: "titleMedium"; emphasized: true; text: tile.modelData.value; color: pcCard.ink }
                            }
                        }
                    }
                }
                Chip {   // prototype only: preview laptop / desktop
                    anchors { right: parent.right; top: parent.top; margins: 20 }
                    text: "Vorschau: PC"
                    icon: "desktop_windows"
                    selected: false
                    onClicked: Proto.laptop = true
                }
            }

            Card {
                id: modeCard
                width: top.colW
                height: page.wide ? 248 : modeCol.height + 48
                variant: "low"
                radius: Md.cornerXXL
                Column {
                    id: modeCol
                    x: 24; y: 24
                    width: parent.width - 48
                    spacing: 16
                    Column {
                        id: modeHead
                        width: parent.width
                        Txt { role: "titleMedium"; text: "Energiemodus" }
                        Txt { width: parent.width; wrapMode: Text.WordWrap; role: "bodyMedium"; color: Md.surfaceVariantInk
                            text: ({ saver: "Leiser und länger: Prozessor gedrosselt, Animationen reduziert.",
                                     balanced: "Leistung, wenn du sie brauchst, sonst sparsam.",
                                     performance: "Volle Leistung, auch im Leerlauf. Lüfter und Verbrauch steigen." })[Proto.powerMode] }
                    }
                    // Connected button group (Expressive): the chosen one grows.
                    Row {
                        id: modes
                        width: parent.width
                        spacing: 4
                        Repeater {
                            model: [{ id: "saver", icon: "eco", label: "Sparen" }, { id: "balanced", icon: "balance", label: "Ausgewogen" }, { id: "performance", icon: "speed", label: "Leistung" }]
                            Interactive {
                                id: mb
                                required property var modelData
                                required property int index
                                readonly property bool on: Proto.powerMode === modelData.id
                                width: on ? modes.width * 0.44 - 4 : modes.width * 0.28 - 2
                                height: page.wide ? modeCard.height - 48 - modeHead.height - 16 : 96
                                restRadius: on ? Md.cornerXL : Md.cornerM
                                pressedRadius: Md.cornerS
                                topLeftRadius: index === 0 || on ? restRadius : Md.cornerS
                                bottomLeftRadius: index === 0 || on ? restRadius : Md.cornerS
                                topRightRadius: index === 2 || on ? restRadius : Md.cornerS
                                bottomRightRadius: index === 2 || on ? restRadius : Md.cornerS
                                color: on ? Md.primary : Md.surfaceContainerHighest
                                ink: on ? Md.primaryInk : Md.surfaceInk
                                Behavior on width { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                                onClicked: Proto.powerMode = modelData.id
                                Keys.onLeftPressed: if (index > 0) modes.children[index - 1].forceActiveFocus()
                                Keys.onRightPressed: if (index < 2) modes.children[index + 1].forceActiveFocus()
                                Column {
                                    anchors.centerIn: parent
                                    spacing: 6
                                    Icon { anchors.horizontalCenter: parent.horizontalCenter; name: mb.modelData.icon; size: 28; filled: mb.on; color: mb.ink }
                                    Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; emphasized: mb.on; text: mb.modelData.label; color: mb.ink }
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---- when idle: one timeline ----
        Column {
            width: parent.width
            spacing: 8
            Txt { x: 16; role: "titleSmall"; text: "Wenn du nichts tust"; color: Md.primary }
            Rectangle {
                width: parent.width
                height: tl.height + 48
                radius: Md.cornerXL
                color: Md.surfaceContainer
                Column {
                    id: tl
                    x: 24; y: 24
                    width: parent.width - 48
                    spacing: 24

                    // The track: markers where each step happens.
                    Item {
                        id: track
                        width: parent.width
                        height: 88
                        function at(m) { return Proto.minuteSteps.indexOf(m) / (Proto.minuteSteps.length - 1) * (width - 48) + 24 }
                        readonly property real reach: Math.max(...page.steps.map(s => Proto[s.key] ? at(Proto[s.key]) : 24))
                        Rectangle { x: 24; y: 62; width: track.width - 48; height: 8; radius: 4; color: Md.surfaceContainerHighest }
                        Rectangle { x: 24; y: 62; width: track.reach - 24; height: 8; radius: 4; color: Md.primary
                            Behavior on width { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } } }
                        Repeater {
                            model: Proto.minuteSteps
                            Txt { required property int modelData; required property int index
                                x: track.at(modelData) - width / 2; y: 76; role: "labelSmall"; color: Md.surfaceVariantInk
                                text: modelData === 0 ? "jetzt" : Proto.minutesName(modelData) }
                        }
                        Repeater {
                            model: page.steps
                            Item {
                                id: mk
                                required property var modelData
                                required property int index
                                readonly property int minutes: Proto[modelData.key]
                                // Steps on the same minute stack upwards.
                                readonly property int stack: page.steps.slice(0, index).filter(s => Proto[s.key] === minutes).length
                                visible: minutes > 0
                                x: track.at(minutes) - 22 + stack * 14
                                y: 8 - stack * 4
                                width: 44; height: 44
                                z: 3 - index
                                Behavior on x { NumberAnimation { duration: Md.medium4; easing.type: Easing.OutBack; easing.overshoot: 1.3 } }
                                Blob { anchors.centerIn: parent; size: 44; lobes: [4, 8, 5][mk.index]; fill: Md.accent(mk.modelData.accent) }
                                Icon { anchors.centerIn: parent; name: mk.modelData.icon; size: 22; filled: true; color: Md.accentInk(mk.modelData.accent) }
                                Rectangle { x: 21; y: 44; width: 2; height: 10; color: Md.accent(mk.modelData.accent) }
                            }
                        }
                    }

                    // One row per step: name, value, slider over the same stops.
                    Repeater {
                        model: page.steps
                        Row {
                            id: st
                            required property var modelData
                            required property int index
                            width: tl.width
                            spacing: 16
                            Blob { size: 40; lobes: [4, 8, 5][st.index]; fill: Md.accent(st.modelData.accent); anchors.verticalCenter: parent.verticalCenter
                                Icon { anchors.centerIn: parent; name: st.modelData.icon; size: 20; filled: true; color: Md.accentInk(st.modelData.accent) } }
                            Column {
                                width: 150
                                anchors.verticalCenter: parent.verticalCenter
                                Txt { role: "bodyLarge"; text: st.modelData.name }
                                Txt { role: "bodyMedium"; color: Md.surfaceVariantInk; text: Proto[st.modelData.key] ? "nach " + Proto.minutesName(Proto[st.modelData.key]) : "nie" }
                            }
                            Slider {
                                width: st.width - 40 - 150 - 32
                                anchors.verticalCenter: parent.verticalCenter
                                trackHeight: 24
                                stops: Proto.minuteSteps.length
                                step: 1 / (Proto.minuteSteps.length - 1)
                                value: Proto.minuteSteps.indexOf(Proto[st.modelData.key]) / (Proto.minuteSteps.length - 1)
                                labelOf: v => Proto.minutesName(Proto.minuteSteps[Math.round(v * (Proto.minuteSteps.length - 1))])
                                onMoved: v => page.setStep(st.index, Proto.minuteSteps[Math.round(v * (Proto.minuteSteps.length - 1))])
                            }
                        }
                    }
                }
            }
        }

        // ---- lock screen | battery care ----
        Grid {
            id: low
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 32
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            Column {
                width: low.colW
                spacing: 8
                Item {
                    width: parent.width; height: 40
                    Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: "Sperrbildschirm"; color: Md.primary }
                    Button { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; variant: "tonal"; icon: "fullscreen"; text: "Groß ansehen"
                        onClicked: { Proto.screen = "lock"; Proto.page = "screens" } }
                }
                // Live preview: wallpaper, clock, two widgets, the password pill.
                Rectangle {
                    id: lockPrev
                    width: parent.width
                    height: width * 9 / 16
                    radius: Md.cornerXL
                    color: "#000000"
                    layer.enabled: true
                    layer.effect: RoundMask { radius: lockPrev.radius }
                    Image {
                        anchors.fill: parent
                        source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 900
                        asynchronous: true
                    }
                    Rectangle { anchors.fill: parent; color: Md.alpha(Md.scrim, 0.35) }
                    readonly property real u: width / 100
                    Column {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: lockPrev.height * 0.14
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.formatTime(new Date(), "HH:mm"); color: "#FFFFFF"
                            font.pixelSize: lockPrev.u * 13; font.weight: Font.Light; lineHeightMode: Text.ProportionalHeight; lineHeight: 1 }
                        Txt { anchors.horizontalCenter: parent.horizontalCenter; text: Qt.locale("de_DE").toString(new Date(), "dddd, d. MMMM"); color: "#FFFFFF"; font.pixelSize: lockPrev.u * 2.8; lineHeightMode: Text.ProportionalHeight; lineHeight: 1 }
                    }
                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: lockPrev.height * 0.56
                        spacing: lockPrev.u * 1.5
                        Repeater {
                            model: [{ i: "music_note", t: "Wiedergabe" }, { i: "partly_cloudy_day", t: "4 °C" }, { i: "event", t: "2 Termine" }]
                            Rectangle {
                                required property var modelData
                                width: lockPrev.u * 17; height: lockPrev.u * 6; radius: height / 2
                                color: Md.alpha(Md.surfaceContainerHigh, 0.75)
                                Row { anchors.centerIn: parent; spacing: lockPrev.u
                                    Icon { name: modelData.i; size: lockPrev.u * 3; filled: true; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
                                    Txt { text: modelData.t; font.pixelSize: lockPrev.u * 2.2; color: Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter; lineHeightMode: Text.ProportionalHeight; lineHeight: 1 } }
                            }
                        }
                    }
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        y: lockPrev.height * 0.8
                        width: lockPrev.u * 30; height: lockPrev.u * 6.5; radius: height / 2
                        color: Md.alpha(Md.surfaceContainerHighest, 0.85)
                        Txt { x: lockPrev.u * 2.5; anchors.verticalCenter: parent.verticalCenter; text: "Passwort"; font.pixelSize: lockPrev.u * 2.2; color: Md.surfaceVariantInk; lineHeightMode: Text.ProportionalHeight; lineHeight: 1 }
                        Rectangle { anchors.right: parent.right; anchors.rightMargin: lockPrev.u * 0.8; anchors.verticalCenter: parent.verticalCenter
                            width: lockPrev.u * 5; height: width; radius: width / 2; color: Md.primary
                            Icon { anchors.centerIn: parent; name: "arrow_forward"; size: lockPrev.u * 2.8; color: Md.primaryInk } }
                    }
                    Rectangle {   // what the preview stands for
                        anchors { left: parent.left; top: parent.top; margins: 12 }
                        width: pv.implicitWidth + 20; height: 28; radius: Md.cornerS
                        color: Md.alpha(Md.inverseSurface, 0.85)
                        Row { id: pv; anchors.centerIn: parent; spacing: 6
                            Icon { name: Proto.lockLive ? "motion_photos_on" : "image"; size: 16; filled: true; color: Md.inverseSurfaceInk; anchors.verticalCenter: parent.verticalCenter }
                            Txt { role: "labelMedium"; color: Md.inverseSurfaceInk; anchors.verticalCenter: parent.verticalCenter
                                text: Proto.lockLive ? "Hintergrund läuft weiter · " + (Proto.lockFps ? Proto.lockFps + " fps" : "volle Bildrate") : "Standbild" } }
                    }
                }
                Item { width: 1; height: 8 }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "motion_photos_on"; accent: 1; lobes: 8; headline: "Bewegter Hintergrund"; supporting: "Das Hintergrundvideo läuft im Sperrbildschirm weiter"; toggle: true; checked: Proto.lockLive; onClicked: Proto.lockLive = !Proto.lockLive }
                    ListItem {
                        visible: Proto.lockLive
                        icon: "speed"; accent: 2; lobes: 5; headline: "Bildrate"; supporting: "Weniger spart Strom"
                        trailing: Component { Segmented {
                            options: [{ id: 30, label: "30" }, { id: 60, label: "60" }, { id: 0, label: "Voll" }]
                            value: Proto.lockFps
                            onPicked: id => Proto.lockFps = id } }
                    }
                    ListItem { icon: "bedtime"; accent: 4; lobes: 5; headline: Proto.laptop ? "Beim Ruhezustand sperren" : "Nach der Bereitschaft sperren"; supporting: Proto.laptop ? "Auch beim Zuklappen" : "Beim Aufwachen Passwort verlangen"; toggle: true; checked: Proto.lockOnSleep; onClicked: Proto.lockOnSleep = !Proto.lockOnSleep }
                    ListItem { icon: "widgets"; accent: 0; lobes: 4; headline: "Widgets im Sperrbildschirm"; supporting: "Wiedergabe, Wetter, Termine"; chevron: true; onClicked: Proto.page = "widgets" }
                }
            }

            Column {
                width: low.colW
                spacing: 8
                Item { width: parent.width; height: 40
                    Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: Proto.laptop ? "Akku schonen" : "Ein/Aus und Aufwachen"; color: Md.primary } }
                ListGroup {
                    width: parent.width
                    ListItem { visible: Proto.laptop; icon: "battery_profile"; accent: 3; lobes: 0; headline: "Ladegrenze 80 %"; supporting: "Hält den Akku länger gesund, wenn der Laptop meist am Netz hängt"; toggle: true; checked: Proto.chargeLimit; onClicked: Proto.chargeLimit = !Proto.chargeLimit }
                    ListItem { visible: Proto.laptop; icon: "battery_alert"; accent: 5; lobes: 9; headline: "Warnung bei wenig Akku"; supporting: "Bei 20 % und 10 %, bei 5 % Ruhezustand"; toggle: true; checked: Proto.batteryWarnings; onClicked: Proto.batteryWarnings = !Proto.batteryWarnings }
                    ListItem { visible: Proto.laptop; icon: "percent"; accent: 1; lobes: 8; headline: "Prozent in der Leiste"; toggle: true; checked: true }
                    ListItem { visible: !Proto.laptop; icon: "bedtime"; accent: 4; lobes: 5; headline: "Schlafmodus"
                        value: "Bereitschaft"; chevron: true
                        supporting: page.live.swap === "0" ? "Ruhezustand auf Festplatte braucht Swap – nicht eingerichtet" : "Bereitschaft (RAM) oder Ruhezustand (Festplatte)" }
                    ListItem { visible: !Proto.laptop; icon: "mouse"; accent: 1; lobes: 8; headline: "Mit Maus und Tastatur aufwecken"; supporting: "Aus: nur die Ein/Aus-Taste weckt den PC"; toggle: true; checked: page.wakeInput; onClicked: page.wakeInput = !page.wakeInput }
                    ListItem { visible: !Proto.laptop; icon: "lan"; accent: 2; lobes: 4; headline: "Über das Netzwerk einschalten"; supporting: "Wake-on-LAN, z. B. vom Handy aus"; toggle: true; checked: page.wakeLan; onClicked: page.wakeLan = !page.wakeLan }
                    ListItem { icon: "power_settings_new"; accent: 4; lobes: 5; headline: "Ein/Aus-Taste"; value: "Menü zeigen"; chevron: true }
                    ListItem { icon: "keyboard_lock"; accent: 2; lobes: 4; headline: "Sperren per Tastenkürzel"; value: "Super + L" }
                }
                // PC: batteries of wireless devices (read from the system).
                Card {
                    visible: !Proto.laptop
                    width: parent.width
                    height: devCol.height + 40
                    variant: "low"
                    radius: Md.cornerXL
                    Column {
                        id: devCol
                        x: 20; y: 20
                        width: parent.width - 40
                        spacing: 12
                        Txt { role: "titleMedium"; text: "Akkus deiner Geräte" }
                        Txt { visible: page.devices.length === 0; role: "bodyMedium"; color: Md.surfaceVariantInk; text: "Keine kabellosen Geräte mit Akku verbunden." }
                        Repeater {
                            model: page.devices
                            Item {
                                id: dv
                                required property var modelData
                                readonly property bool low: modelData.percent <= 15 && modelData.status !== "Charging"
                                width: devCol.width; height: 40
                                Rectangle { width: 40; height: 40; radius: 20; color: dv.low ? Md.errorContainer : Md.secondaryContainer
                                    Icon { anchors.centerIn: parent; name: /mouse|g\d{3}|mx /i.test(dv.modelData.name) ? "mouse" : /head|buds|wear/i.test(dv.modelData.name) ? "headphones" : /key/i.test(dv.modelData.name) ? "keyboard" : "battery_full"
                                        size: 20; filled: true; color: dv.low ? Md.errorContainerInk : Md.secondaryContainerInk } }
                                Column {
                                    x: 52; anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - 52 - 60
                                    Txt { role: "bodyLarge"; text: dv.modelData.name; elide: Text.ElideRight; width: parent.width }
                                    // percentage bar
                                    Item { width: parent.width; height: 6
                                        Rectangle { width: parent.width * Math.max(0.03, dv.modelData.percent / 100); height: 6; radius: 3; color: dv.low ? Md.error : Md.primary }
                                        Rectangle { x: parent.width * Math.max(0.03, dv.modelData.percent / 100) + 3; width: Math.max(0, parent.width - x); height: 6; radius: 3; color: Md.surfaceContainerHighest } }
                                }
                                Column {
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    Txt { anchors.right: parent.right; role: "titleMedium"; emphasized: true; text: dv.modelData.percent + " %"; color: dv.low ? Md.error : Md.surfaceInk }
                                    Txt { anchors.right: parent.right; role: "labelSmall"; color: dv.low ? Md.error : Md.surfaceVariantInk; text: dv.modelData.status === "Charging" ? "lädt" : dv.low ? "fast leer" : "" ; visible: text !== "" }
                                }
                            }
                        }
                    }
                }
                // PC: the power actions themselves (simulated).
                Row {
                    visible: !Proto.laptop
                    spacing: 8
                    Button { variant: "tonal"; icon: "logout"; text: "Abmelden"; onClicked: page.Window.window.snack("Im Prototyp wird nicht abgemeldet") }
                    Button { variant: "tonal"; icon: "restart_alt"; text: "Neu starten"; onClicked: page.Window.window.snack("Im Prototyp wird nicht neu gestartet") }
                    Button { variant: "filled"; icon: "power_settings_new"; text: "Ausschalten"; onClicked: page.Window.window.snack("Im Prototyp wird nicht ausgeschaltet") }
                }
                // Today's use as a small summary card (expressive numbers).
                Card {
                    visible: Proto.laptop
                    width: parent.width
                    height: 120
                    variant: "secondary"
                    radius: Md.cornerXL
                    Row {
                        anchors.centerIn: parent
                        spacing: 40
                        Repeater {
                            model: [{ n: "5:12", l: "Std am Akku heute" }, { n: "94 %", l: "Akku-Zustand" }, { n: "312", l: "Ladezyklen" }]
                            Column {
                                required property var modelData
                                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "headlineMedium"; emphasized: true; text: modelData.n; color: Md.secondaryContainerInk }
                                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; text: modelData.l; color: Md.secondaryContainerInk }
                            }
                        }
                    }
                }
            }
        }
    }
}
