import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// One bar widget as a compact expressive chip: a shaped symbol, a bold
// number, at most one small line. Used by the bar (BarWidgets) and the
// previews in Settings. The chip's background follows the look all widgets
// share (Settings > Widgets). Live while `live`.
Item {
    id: k
    property string kind: "media"
    // The widget's bar options, defaults filled in (Widgets.barOptions).
    property var options: Widgets.barOptions(kind)
    property real ch: 32                       // chip height
    property bool live: true
    // Picked in the bar (its panel is open).
    property bool selected: false
    // A Settings preview may show a state it is not in right now, such as
    // the recording chip mid-recording (sample time, no pulse).
    property bool sample: false
    readonly property color chipColor: selected ? M3.Md.primaryContainer
        : Widgets.look === "expressive" ? M3.Md.surfaceContainerHighest
        : M3.Md.alpha(M3.Md.surfaceContainerHighest, Widgets.look === "frosted" ? 0.7 : 0.25)
    readonly property bool rim: Widgets.look === "liquid" && !selected
    SystemClock { id: clock; precision: SystemClock.Minutes; enabled: k.live && (k.kind === "calendar" || k.kind === "weather") }
    implicitHeight: ch
    implicitWidth: loader.item ? loader.item.implicitWidth : 0
    Loader {
        id: loader
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: ({ media: media, system: system, weather: weather, record: record, storage: storage,
            power: power, phone: phone, calendar: calendar, timer: timer })[k.kind] ?? null
    }

    // ---- Media, by its bar options:
    //  look   icon (a symbol) | title (cover, text) | cover (the art alone) |
    //         player (text with back and next)
    //  artist, length (room for the text), scroll (titles that do not fit
    //  move), progress (a wave), bars (live audio bars instead).
    Component { id: media
        Rectangle {
            id: mc
            readonly property var o: k.options || ({})
            readonly property string look: ["icon", "title", "cover", "player"].includes(o.look) ? o.look : "title"
            readonly property bool texted: look === "title" || look === "player"
            readonly property real room: Number(o.length) || 150
            readonly property bool showBars: o.bars === true
            readonly property bool showWave: !showBars && o.progress === true
            // The artist gets the second line when nothing else needs it.
            readonly property bool artistLine: o.artist === true && !showBars && !showWave && Media.artist.length > 0
            readonly property string line: !Media.available ? Lang.t("Nothing playing")
                : Media.title + (o.artist === true && !artistLine && Media.artist ? " · " + Media.artist : "")
            readonly property var player: Media.player
            readonly property bool timed: !!player && player.positionSupported && player.lengthSupported && player.length > 0
            implicitWidth: row.implicitWidth + 10
            height: k.ch; radius: k.ch / 2; color: k.chipColor
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            Timer { interval: 1000; repeat: true; running: k.live && Media.playing && mc.timed && mc.showWave; onTriggered: mc.player.positionChanged() }

            Row {
                id: row
                x: 3
                anchors.verticalCenter: parent.verticalCenter
                spacing: 6
                // Cover (or the symbol).
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: k.ch - 6; height: width; radius: width / 2; color: M3.Md.tertiaryContainer
                    layer.enabled: mc.look !== "icon"; layer.effect: M3.RoundMask { radius: (k.ch - 6) / 2 }
                    Image { anchors.fill: parent; visible: mc.look !== "icon"; source: mc.look !== "icon" && Media.available ? Media.art : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 64; asynchronous: true }
                    M3.Icon { visible: mc.look === "icon" || !Media.available || !Media.art; anchors.centerIn: parent; name: "music_note"; size: 15; filled: true; color: M3.Md.tertiaryContainerInk }
                }
                Column {
                    visible: mc.texted
                    anchors.verticalCenter: parent.verticalCenter
                    width: mc.room
                    // The title, moving when it does not fit and scroll is on.
                    Item {
                        width: parent.width; height: title.implicitHeight; clip: true
                        M3.Txt {
                            id: title
                            readonly property bool moving: mc.o.scroll === true && implicitWidth > parent.width
                            width: moving ? implicitWidth : parent.width
                            role: "labelMedium"; emphasized: true; text: mc.line
                            elide: moving ? Text.ElideNone : Text.ElideRight
                            onMovingChanged: if (!moving) x = 0
                            SequentialAnimation on x {
                                running: title.moving && k.live && mc.visible
                                loops: Animation.Infinite
                                PauseAnimation { duration: 1600 }
                                NumberAnimation { to: -(title.implicitWidth - mc.room); duration: Math.max(600, (title.implicitWidth - mc.room) * 28) }
                                PauseAnimation { duration: 1200 }
                                NumberAnimation { to: 0; duration: 400; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                    M3.Txt { visible: mc.artistLine; width: parent.width; role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: Media.artist; elide: Text.ElideRight }
                    WWave { visible: mc.showWave; width: parent.width; height: 8; amp: 1.6; value: mc.timed ? Media.player.position / Media.player.length : 0; running: Media.playing && k.live && visible }
                    WBars { visible: mc.showBars; width: parent.width; height: 9; count: Math.max(10, Math.round(mc.room / 9)); gap: 2; mirror: true; live: k.live }
                }
                M3.Icon {
                    visible: mc.look === "player"
                    anchors.verticalCenter: parent.verticalCenter
                    size: 18; name: "skip_previous"; filled: true; color: M3.Md.surfaceVariantInk
                    MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: Media.previous() }
                }
                M3.Icon {
                    anchors.verticalCenter: parent.verticalCenter
                    size: 20; name: Media.playing ? "pause" : "play_arrow"; filled: true; color: M3.Md.primary
                    MouseArea { anchors.fill: parent; anchors.margins: -6; cursorShape: Qt.PointingHandCursor; onClicked: Media.toggle() }
                }
                M3.Icon {
                    visible: mc.look === "player"
                    anchors.verticalCenter: parent.verticalCenter
                    size: 18; name: "skip_next"; filled: true; color: M3.Md.surfaceVariantInk
                    MouseArea { anchors.fill: parent; anchors.margins: -5; cursorShape: Qt.PointingHandCursor; onClicked: Media.next() }
                }
            }
        } }
    // ---- System: a four-lobed cookie with the chip, the load bold, the heat small.
    Component { id: system
        Rectangle {
            id: sysChip
            implicitWidth: sr.implicitWidth + 14; height: k.ch; radius: k.ch / 2; color: k.chipColor
            property real cpuV: Sys.cpu
            Behavior on cpuV { NumberAnimation { duration: Math.max(90, Math.min(900, Sys.interval * 0.9)); easing.type: Easing.OutCubic } }
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            property bool counted: false
            readonly property bool reading: k.live && visible
            onReadingChanged: count()
            Component.onCompleted: count()
            // As often as its "Update every" says.
            readonly property string key: "chip-system-" + Math.random().toString(36).slice(2)
            readonly property int rate: Math.max(100, Number(k.options.rate) || 2000)
            onRateChanged: if (counted) Sys.rate(key, rate)
            Component.onDestruction: if (counted) { Sys.users -= 1; Sys.rate(key, 0) }
            function count() { if (reading !== counted) { Sys.users += reading ? 1 : -1; Sys.rate(key, reading ? rate : 0); counted = reading } }
            Row { id: sr; x: 3; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Blob { size: k.ch - 6; lobes: 4; depth: 0.12; fill: M3.Md.primaryContainer; anchors.verticalCenter: parent.verticalCenter
                    M3.Icon { anchors.centerIn: parent; name: "memory"; size: 15; filled: true; color: M3.Md.primaryContainerInk } }
                WNum { px: 17; text: Math.round(sysChip.cpuV * 100) + "%"; anchors.verticalCenter: parent.verticalCenter }
                M3.Txt { role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: Sys.temperature > 0 ? Sys.temperature + "°" : ""; anchors.verticalCenter: parent.verticalCenter } }
        } }
    // ---- Weather: the symbol in a scalloped cookie, the temperature bold,
    // high and low stacked small.
    Component { id: weather
        Rectangle {
            implicitWidth: wr.implicitWidth + 16; height: k.ch; radius: k.ch / 2; color: k.chipColor
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            readonly property var d: Weather.days.length ? Weather.days[0] : null
            readonly property int hour: clock.date.getHours()
            Row { id: wr; x: 3; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Blob { size: k.ch - 6; lobes: 9; fill: M3.Md.secondaryContainer; anchors.verticalCenter: parent.verticalCenter
                    M3.Icon { anchors.centerIn: parent; size: 15; filled: true; color: M3.Md.secondaryContainerInk
                        name: !Weather.ready ? "partly_cloudy_day" : (parent.parent.parent.hour >= 18 || parent.parent.parent.hour < 7) && Weather.code <= 2 ? "bedtime" : Weather.icon(Weather.code) } }
                WNum { px: 17; text: Weather.ready ? Weather.temperature + "°" : "–"; anchors.verticalCenter: parent.verticalCenter }
                Column { visible: !!parent.parent.d; anchors.verticalCenter: parent.verticalCenter
                    M3.Txt { role: "labelSmall"; font.pixelSize: 9; color: M3.Md.surfaceVariantInk; text: parent.parent.parent.d ? "↑" + parent.parent.parent.d.max + "°" : "" }
                    M3.Txt { role: "labelSmall"; font.pixelSize: 9; color: M3.Md.surfaceVariantInk; text: parent.parent.parent.d ? "↓" + parent.parent.parent.d.min + "°" : "" } } }
        } }
    // ---- Recording: idle a small red record button; running a red pill –
    // pulsing dot, time, source, stop. A click starts or stops.
    Component { id: record
        Rectangle {
            id: rc
            readonly property bool real: Capture.recording
            readonly property bool rec: real || k.sample
            property var now: new Date()
            Timer { interval: 1000; repeat: true; running: rc.real && k.live; triggeredOnStart: true; onTriggered: rc.now = new Date() }
            readonly property int secs: real ? Math.max(0, Math.floor((now - Capture.since) / 1000)) : rec ? 774 : 0
            implicitWidth: rec ? rr.implicitWidth + 18 : k.ch; height: k.ch; radius: k.ch / 2
            color: rec ? M3.Md.errorContainer : k.chipColor
            border.width: k.rim && !rec ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            Behavior on implicitWidth { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.OutCubic } }
            Rectangle { visible: !rc.rec; anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: M3.Md.error }
            Row { id: rr; visible: rc.rec; x: 9; anchors.verticalCenter: parent.verticalCenter; spacing: 7
                WRecDot { width: 9; height: 9; radius: 4.5; running: rc.real && k.live; anchors.verticalCenter: parent.verticalCenter }
                WNum { px: 16; color: M3.Md.errorContainerInk; anchors.verticalCenter: parent.verticalCenter
                    text: Math.floor(rc.secs / 60).toString().padStart(2, "0") + ":" + (rc.secs % 60).toString().padStart(2, "0") }
                M3.Icon { name: Capture.recSource === "obs" ? "videocam" : "desktop_windows"; size: 15; color: M3.Md.errorContainerInk; anchors.verticalCenter: parent.verticalCenter }
                Rectangle { width: k.ch - 10; height: width; radius: width / 2; color: M3.Md.error; anchors.verticalCenter: parent.verticalCenter
                    Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 2; color: M3.Md.errorInk } }
            }
        } }
    // ---- Storage: a small bar filling up, the free space bold.
    Component { id: storage
        Rectangle {
            id: st
            implicitWidth: 132; height: k.ch; radius: k.ch / 2; color: k.chipColor
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            property real size: 0
            property real used: 0
            Process {
                id: df
                command: ["df", "-B1", "--output=size,used", "/"]
                stdout: StdioCollector { onStreamFinished: { const p = text.trim().split("\n").pop().trim().split(/\s+/); st.size = Number(p[0]) || 0; st.used = Number(p[1]) || 0 } }
            }
            Timer { running: k.live; interval: 300000; repeat: true; triggeredOnStart: true; onTriggered: df.running = true }
            M3.Icon { x: 10; anchors.verticalCenter: parent.verticalCenter; name: "hard_drive"; size: 17; filled: true; color: M3.Md.primary }
            Column { x: 34; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                WNum { px: 13; text: Lang.t("%1 free").arg(Lang.t("%1 GB").arg(Math.round((st.size - st.used) / 1e9))) }
                Rectangle { width: 84; height: 4; radius: 2; color: M3.Md.surfaceContainer
                    Rectangle { width: parent.width * (st.size > 0 ? st.used / st.size : 0); height: 4; radius: 2; color: st.size > 0 && st.used / st.size > 0.9 ? M3.Md.error : M3.Md.primary } } }
        } }
    // ---- Power mode: three tiny buttons, the chosen one a wide primary pill.
    Component { id: power
        Rectangle {
            id: pw
            implicitWidth: pr.implicitWidth + 6; height: k.ch; radius: k.ch / 2; color: k.chipColor
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            property bool ready: false
            Process {
                running: true
                command: ["sh", "-c", "busctl --system --no-pager list 2>/dev/null | grep -qE '^(net[.]hadess[.]PowerProfiles|org[.]freedesktop[.]UPower[.]PowerProfiles) ' && echo yes"]
                stdout: StdioCollector { onStreamFinished: pw.ready = text.includes("yes") }
            }
            Row { id: pr; anchors.centerIn: parent; spacing: 2
                Repeater {
                    model: [{ i: "eco", m: PowerProfile.PowerSaver }, { i: "balance", m: PowerProfile.Balanced }, { i: "speed", m: PowerProfile.Performance }]
                        .filter(o => o.m !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
                    Rectangle {
                        id: pb
                        required property var modelData
                        readonly property bool on: pw.ready && PowerProfiles.profile === modelData.m
                        width: on ? 40 : 26; height: k.ch - 6; radius: height / 2
                        color: on ? M3.Md.primary : "transparent"
                        opacity: pw.ready ? 1 : 0.4
                        Behavior on width { NumberAnimation { duration: M3.Md.medium2 } }
                        M3.Icon { anchors.centerIn: parent; name: pb.modelData.i; size: 16; filled: pb.on; color: pb.on ? M3.Md.primaryInk : M3.Md.surfaceVariantInk }
                        MouseArea { anchors.fill: parent; enabled: pw.ready; cursorShape: Qt.PointingHandCursor; onClicked: PowerProfiles.profile = pb.modelData.m }
                    }
                }
            }
        } }
    // ---- Phone: the phone in a soft square, its battery as a short bar.
    // Out of reach (or none paired): a crossed-out phone in a muted cookie
    // and its name dimmed, no bar.
    Component { id: phone
        Rectangle {
            id: ph
            readonly property var dev: Phone.main
            readonly property bool near: !!dev && dev.reachable === true
            readonly property int charge: near && dev.charge >= 0 ? dev.charge : -1
            implicitWidth: near ? 104 : k.ch + 2 + Math.min(110, away.implicitWidth) + 14
            height: k.ch; radius: k.ch / 2; color: k.chipColor
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            Behavior on implicitWidth { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.OutCubic } }
            Blob { x: 3; anchors.verticalCenter: parent.verticalCenter; size: k.ch - 6; lobes: 5
                fill: ph.near ? M3.Md.tertiaryContainer : M3.Md.surfaceContainer
                M3.Icon { anchors.centerIn: parent; name: ph.near ? "smartphone" : "phonelink_off"; size: 15; filled: ph.near
                    color: ph.near ? M3.Md.tertiaryContainerInk : M3.Md.surfaceVariantInk } }
            Column { visible: ph.near; x: k.ch + 2; anchors.verticalCenter: parent.verticalCenter; spacing: 3
                WNum { px: 13; text: ph.charge >= 0 ? ph.charge + "%" : "–" }
                Rectangle { visible: ph.charge >= 0; width: 44; height: 4; radius: 2; color: M3.Md.surfaceContainer
                    Rectangle { width: parent.width * Math.max(0, ph.charge) / 100; height: 4; radius: 2; color: M3.Md.tertiary } } }
            M3.Txt { id: away; visible: !ph.near; x: k.ch + 2; width: Math.min(110, implicitWidth); anchors.verticalCenter: parent.verticalCenter
                role: "labelMedium"; elide: Text.ElideRight; color: M3.Md.surfaceVariantInk
                text: ph.dev ? (ph.dev.name || Lang.t("Out of reach")) : Lang.t("Not paired") }
        } }
    // ---- Calendar: today's date in a cookie, the next event beside it.
    Component { id: calendar
        Rectangle {
            implicitWidth: 170; height: k.ch; radius: k.ch / 2; color: k.chipColor
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            readonly property var next: {
                void Events.all
                const t = clock.date
                for (let i = 0; i < 7; ++i) {
                    const on = Events.on(new Date(t.getFullYear(), t.getMonth(), t.getDate() + i))
                    if (on.length) return on[0]
                }
                return null
            }
            Blob { x: 3; anchors.verticalCenter: parent.verticalCenter; size: k.ch - 6; lobes: 8; fill: M3.Md.primary
                WNum { anchors.centerIn: parent; px: 13; text: clock.date.getDate(); color: M3.Md.primaryInk } }
            M3.Txt { x: k.ch + 4; anchors.verticalCenter: parent.verticalCenter; width: parent.width - k.ch - 12; role: "labelMedium"; elide: Text.ElideRight
                text: parent.next ? parent.next.title : Lang.t("No events") }
        } }
    // ---- Timer: the time left bold; idle the timer symbol.
    Component { id: timer
        Rectangle {
            implicitWidth: tr.implicitWidth + 14; height: k.ch; radius: k.ch / 2; color: k.chipColor
            border.width: k.rim ? 1 : 0; border.color: Qt.rgba(1, 1, 1, 0.45)
            Row { id: tr; x: 3; anchors.verticalCenter: parent.verticalCenter; spacing: 6
                Blob { size: k.ch - 6; lobes: 4; fill: M3.Md.secondaryContainer; anchors.verticalCenter: parent.verticalCenter
                    M3.Icon { anchors.centerIn: parent; name: "timer"; size: 15; filled: true; color: M3.Md.secondaryContainerInk } }
                WNum { px: 17; text: Countdown.running ? Countdown.text : Lang.t("Timer"); anchors.verticalCenter: parent.verticalCenter } }
        } }
}
