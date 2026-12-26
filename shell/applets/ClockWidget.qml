import Quickshell.Widgets
import QtQuick
import QtQuick.Window
import QtQuick.Effects
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Clock, four variants:
//  stacked – hours over minutes, huge black digits cut out of each other
//            (a gap where they meet), light and accent in a checkerboard;
//            the date spaced below. No card.
//  line    – hours in a solid block, minutes as an outline, the seconds as
//            a bar, the date as a tear-off calendar. No card.
//  analog  – a scalloped dial (cookie) with round hands. No card.
//  minimal – time and date in a pill.
Item {
    id: w
    property var options: ({})
    property Item backdrop: null
    property rect sampleArea
    property bool live: true

    readonly property string variant: options.style || "stacked"
    function on(k) { return options[k] !== false }
    readonly property var pal: Widgets.palette(options.accent)
    readonly property bool bare: variant !== "minimal"

    property var now: new Date()
    readonly property bool ticking: live
    // Seconds only where they show; else once a minute is enough.
    readonly property bool everySecond: variant === "line" || variant === "analog" ? on("seconds") : false
    Timer {
        interval: w.everySecond ? 1000 : 60000 - (w.now.getSeconds() * 1000)
        running: w.ticking; repeat: true; triggeredOnStart: true
        onTriggered: w.now = new Date()
    }
    readonly property string hm: Qt.formatTime(now, Config.clock24h === false ? "hhmm" : "HHmm")
    readonly property int px: 190
    // Clocks for other places (Settings > Account), under the clock.
    readonly property var zones: options.zones !== false ? Config.worldClocks : []
    // The stacked clock gives up the date's line when the date is off.
    readonly property real face: ({ stacked: on("date") ? 360 : 300, line: 190, analog: 300, minimal: 96 })[variant] || 300
    implicitWidth: Math.max(({ stacked: 360, line: 580, analog: 280, minimal: 300 })[variant] || 300, others.implicitWidth)
    implicitHeight: face + (zones.length > 0 ? 56 : 0)
    // In a pill, round at the ends only without the clocks under it.
    readonly property real cardRadius: variant === "minimal" && zones.length === 0 ? height / 2 : M3.Md.cornerXXL
    Row {
        id: others
        visible: w.zones.length > 0
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: w.bare ? 0 : 10 }
        spacing: 8
        Repeater {
            model: w.zones
            Rectangle {
                id: zone
                required property var modelData
                readonly property var there: Clocks.timeIn(modelData, w.now)
                width: zr.implicitWidth + 28; height: 40; radius: 20
                color: M3.Md.surfaceContainerHigh
                Row {
                    id: zr
                    anchors.centerIn: parent
                    spacing: 8
                    M3.Txt { role: "labelLarge"; text: Clocks.cityOf(zone.modelData); anchors.verticalCenter: parent.verticalCenter }
                    WNum { px: 18; text: zone.there ? Qt.formatDateTime(zone.there, Config.clock24h === false ? "h:mm AP" : "HH:mm") : "–"; anchors.verticalCenter: parent.verticalCenter }
                    M3.Txt { role: "labelSmall"; color: M3.Md.surfaceVariantInk; text: Clocks.difference(zone.modelData, w.now); anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }
    }

    // ---- stacked ----
    // Before a digit is drawn, its outline is erased from what is there, so
    // every overlap shows a clean gap. Later digits sit in front.
    SharpCanvas {
        id: stack
        visible: w.variant === "stacked"
        anchors.horizontalCenter: parent.horizontalCenter
        width: w.width; height: 316   // the digits; the date line (when on) sits below
        readonly property string font: digitFont.font.family
        readonly property string key: w.hm + M3.Md.surfaceInk + w.pal.accent + font + w.on("duo")
        onKeyChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onPaint: c => {
            const px = w.px, gap = px * 0.035
            c.font = "900 " + px + "px '" + font + "'"
            c.textBaseline = "alphabetic"
            c.lineJoin = "round"
            const overlap = px * 0.13, rowStep = px * 0.7, top = px * 0.8
            for (let r = 0; r < 2; r++) {
                const ds = w.hm.slice(r * 2, r * 2 + 2).split("")
                const ws = ds.map(d => c.measureText(d).width)
                let x = (width - (ws[0] + ws[1] - overlap)) / 2
                for (let i = 0; i < 2; i++) {
                    const y = top + r * rowStep
                    c.globalCompositeOperation = "destination-out"
                    c.lineWidth = gap * 2
                    c.strokeStyle = "black"; c.fillStyle = "black"
                    c.fillText(ds[i], x, y); c.strokeText(ds[i], x, y)
                    c.globalCompositeOperation = "source-over"
                    c.fillStyle = !w.on("duo") || (r + i) % 2 === 0 ? M3.Md.surfaceInk : w.pal.accent
                    c.fillText(ds[i], x, y)
                    x += ws[i] - overlap
                }
            }
        }
        layer.enabled: visible
        layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio)
        layer.smooth: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Qt.rgba(0, 0, 0, 0.45); shadowBlur: 0.6; shadowVerticalOffset: 4 }
    }
    WNum { id: digitFont; visible: false }
    // The date, drawn as text (never into a layer: text in a texture came
    // out garbled when the interface is scaled), over a blurred dark copy
    // of itself as its shadow.
    MultiEffect {
        visible: dateLine.visible
        x: dateLine.x - 12; y: dateLine.y - 12
        width: dateLine.width + 24; height: dateLine.height + 24
        source: shadeBox
        blurEnabled: true; blur: 0.5; blurMax: 16
        opacity: 0.6
    }
    Item {
        id: shadeBox
        visible: false
        x: dateLine.x - 12; y: dateLine.y - 12
        width: dateLine.width + 24; height: dateLine.height + 24
        layer.enabled: dateLine.visible
        Text { x: 12; y: 13; text: dateLine.text; font: dateLine.font; color: "#000000" }
    }
    Text {
        id: dateLine
        visible: w.variant === "stacked" && w.on("date")
        anchors.horizontalCenter: parent.horizontalCenter
        y: w.face - height
        text: Lang.date(w.now, "dddd  d MMMM").toUpperCase()
        font.family: M3.Md.font; font.pixelSize: 19; font.weight: Font.Medium; font.letterSpacing: 4
        color: M3.Md.surfaceInk
    }

    // ---- line ----
    Row {
        visible: w.variant === "line"
        anchors.centerIn: parent; anchors.verticalCenterOffset: -(w.height - w.face) / 2
        spacing: 14
        Rectangle {
            width: hh.implicitWidth + 40; height: 170
            radius: M3.Md.cornerXXL
            color: w.pal.accent
            WNum { id: hh; anchors.centerIn: parent; anchors.verticalCenterOffset: 4; px: 132; text: w.hm.slice(0, 2); color: w.pal.onAccent }
        }
        Item {
            width: mm.width; height: 170
            SharpCanvas {
                id: mm
                width: 200; height: 150
                anchors.verticalCenter: parent.verticalCenter
                readonly property string key: w.hm.slice(2) + w.pal.accent + digitFont.font.family
                onKeyChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: c => {
                    c.font = "900 132px '" + digitFont.font.family + "'"
                    c.lineJoin = "round"; c.lineWidth = 5
                    c.strokeStyle = w.pal.accent
                    const t = w.hm.slice(2)
                    c.strokeText(t, (width - c.measureText(t).width) / 2, 128)
                }
            }
            Rectangle {   // seconds
                visible: w.on("seconds")
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                height: 8; radius: 4; color: M3.Md.alpha(w.pal.accent, 0.25)
                Rectangle { width: parent.width * w.now.getSeconds() / 59; height: 8; radius: 4; color: w.pal.accent
                    Behavior on width { enabled: w.ticking; NumberAnimation { duration: 300 } } }
            }
        }
        // The sheet clips its month band: a band drawn with the same corners
        // on top of the sheet let a grey fringe show round its top corners.
        // Cut as a layer made at the size it shows, so it stays sharp enlarged.
        Rectangle {
            visible: w.on("date")
            width: 120; height: 170
            color: M3.Md.surfaceContainerHigh
            layer.enabled: visible
            layer.textureSize: Theme.layerSize(this, Screen.devicePixelRatio)
            layer.smooth: true
            layer.effect: M3.RoundMask { radius: M3.Md.cornerXL }
            Rectangle { width: parent.width; height: 40; color: M3.Md.tertiaryContainer
                M3.Txt { anchors.centerIn: parent; role: "labelLarge"; emphasized: true; color: M3.Md.tertiaryContainerInk
                    text: Lang.date(w.now, "MMM").toUpperCase().replace(".", "") } }
            WNum { anchors.horizontalCenter: parent.horizontalCenter; y: 46; px: 72; text: w.now.getDate() }
            M3.Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 } role: "labelLarge"; color: M3.Md.surfaceVariantInk
                text: Lang.date(w.now, "dddd") }
        }
    }

    // ---- analog ----
    Blob {
        visible: w.variant === "analog"
        anchors.centerIn: parent; anchors.verticalCenterOffset: -(w.height - w.face) / 2
        size: 270; lobes: 12; depth: 0.045
        fill: w.pal.soft
        Repeater {   // hour dots
            model: 12
            Rectangle {
                required property int index
                readonly property real a: index / 12 * Math.PI * 2
                x: 135 + Math.sin(a) * 104 - width / 2; y: 135 - Math.cos(a) * 104 - height / 2
                width: index % 3 === 0 ? 12 : 6; height: width; radius: width / 2
                color: M3.Md.alpha(w.pal.onSoft, index % 3 === 0 ? 0.8 : 0.35)
            }
        }
        Item {   // hour hand
            x: 135; y: 135
            rotation: (w.now.getHours() % 12 + w.now.getMinutes() / 60) * 30
            Rectangle { x: -8; y: -70; width: 16; height: 80; radius: 8; color: w.pal.onSoft }
        }
        Item {   // minute hand
            x: 135; y: 135
            rotation: w.now.getMinutes() * 6 + (w.everySecond ? w.now.getSeconds() * 0.1 : 0)
            Rectangle { x: -6; y: -100; width: 12; height: 110; radius: 6; color: w.pal.accent }
        }
        Item {   // second hand
            visible: w.on("seconds")
            x: 135; y: 135
            rotation: w.now.getSeconds() * 6
            Rectangle { x: -2; y: -112; width: 4; height: 124; radius: 2; color: M3.Md.tertiary }
        }
        Rectangle { anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: M3.Md.tertiary }
    }

    // ---- minimal ----
    Row {
        visible: w.variant === "minimal"
        anchors.centerIn: parent; anchors.verticalCenterOffset: -(w.height - w.face) / 2
        spacing: 14
        WNum { px: 52; text: Qt.formatTime(w.now, Config.clock24h === false ? "h:mm" : "HH:mm"); anchors.verticalCenter: parent.verticalCenter }
        Rectangle {
            visible: w.on("date")
            anchors.verticalCenter: parent.verticalCenter
            width: dt.implicitWidth + 24; height: 40; radius: 20; color: w.pal.soft
            M3.Txt { id: dt; anchors.centerIn: parent; role: "labelLarge"; color: w.pal.onSoft; text: Lang.date(w.now, "ddd d MMM") }
        }
    }
}
