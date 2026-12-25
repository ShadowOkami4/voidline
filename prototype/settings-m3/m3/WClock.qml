import QtQuick
import QtQuick.Effects
import qs.widgets

// Clock, four variants:
//  stacked – hours over minutes, huge black digits cut out of each other
//            (a gap where they meet), light and primary in a checkerboard;
//            the date spaced below.
//  line    – hours in a solid block, minutes as an outline, date as a
//            tear-off calendar.
//  analog  – a scalloped dial (cookie) with round hands.
//  minimal – time and date in a small pill.
Item {
    id: w
    property string variant: "stacked"
    property var opts: ({})
    function on(k, d) { return opts[k] !== undefined ? opts[k] : (d === undefined ? true : d) }
    property var now: new Date()
    Timer { interval: 1000; running: true; repeat: true; onTriggered: w.now = new Date() }
    readonly property string hm: Qt.formatTime(now, "HHmm")
    readonly property int px: 190
    implicitWidth: ({ stacked: 360, line: 580, analog: 280, minimal: 300 })[variant] || 300
    implicitHeight: ({ stacked: 360, line: 190, analog: 300, minimal: 96 })[variant] || 300

    // ---- stacked: the reference look ----
    // Each digit is cut out of the ones before it: before a digit is drawn,
    // its outline (a thick stroke) is erased from what is already there, so
    // every overlap shows a clean gap instead of one digit lying on another.
    // Later digits sit in front: 2 over 1, the bottom row over the top.
    Canvas {
        id: stack
        visible: w.variant === "stacked"
        anchors.horizontalCenter: parent.horizontalCenter
        width: w.width; height: w.height - 44
        readonly property string key: w.hm + Md.surfaceInk + Md.primary + Proto.displayFont + w.on("duo")
        onKeyChanged: requestPaint()
        onVisibleChanged: if (visible) requestPaint()
        onWidthChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"); c.reset()
            const px = w.px, gap = px * 0.035
            c.font = "900 " + px + "px '" + Proto.displayFont + "'"
            c.textBaseline = "alphabetic"
            c.lineJoin = "round"
            const overlap = px * 0.13, rowStep = px * 0.7
            const top = px * 0.8
            for (let r = 0; r < 2; r++) {
                const ds = w.hm.slice(r * 2, r * 2 + 2).split("")
                const ws = ds.map(d => c.measureText(d).width)
                const total = ws[0] + ws[1] - overlap
                let x = (width - total) / 2
                for (let i = 0; i < 2; i++) {
                    const y = top + r * rowStep
                    // cut: erase this digit's grown shape from what is there
                    c.globalCompositeOperation = "destination-out"
                    c.lineWidth = gap * 2
                    c.strokeStyle = "black"; c.fillStyle = "black"
                    c.fillText(ds[i], x, y); c.strokeText(ds[i], x, y)
                    // then draw it
                    c.globalCompositeOperation = "source-over"
                    c.fillStyle = !w.on("duo") || (r + i) % 2 === 0 ? Md.surfaceInk : Md.primary
                    c.fillText(ds[i], x, y)
                    x += ws[i] - overlap
                }
            }
        }
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Qt.rgba(0, 0, 0, 0.45); shadowBlur: 0.6; shadowVerticalOffset: 4 }
    }
    Text {
        visible: w.variant === "stacked" && w.on("date")
        anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom }
        text: w.now.toLocaleDateString(Qt.locale("de_DE"), "dddd  d. MMMM").toUpperCase()
        font.family: Md.font; font.pixelSize: 19; font.weight: Font.Medium; font.letterSpacing: 4
        color: Md.surfaceInk
        layer.enabled: true
        layer.effect: MultiEffect { shadowEnabled: true; shadowColor: Qt.rgba(0, 0, 0, 0.5); shadowBlur: 0.4 }
    }

    // ---- line: its own design ----
    // The hours solid in a tall primary block, the minutes only drawn as an
    // outline beside it, the seconds as a thin bar along the bottom, the date
    // stacked on the right like a tear-off calendar.
    Row {
        visible: w.variant === "line"
        anchors.centerIn: parent
        spacing: 14
        Rectangle {
            width: hh.implicitWidth + 40; height: 170
            radius: Md.cornerXXL
            color: Md.primary
            Num { id: hh; anchors.centerIn: parent; anchors.verticalCenterOffset: 4; px: 132; text: Qt.formatTime(w.now, "HH"); color: Md.primaryInk }
        }
        Item {
            width: mm.width; height: 170
            Canvas {
                id: mm
                width: 200; height: 150
                anchors.verticalCenter: parent.verticalCenter
                readonly property string key: Qt.formatTime(w.now, "mm") + Md.primary + Proto.displayFont
                onKeyChanged: requestPaint()
                onVisibleChanged: if (visible) requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    c.font = "900 132px '" + Proto.displayFont + "'"
                    c.lineJoin = "round"; c.lineWidth = 5
                    c.strokeStyle = Md.primary
                    const t = Qt.formatTime(w.now, "mm")
                    c.strokeText(t, (width - c.measureText(t).width) / 2, 128)
                }
            }
            Rectangle {   // seconds
                visible: w.on("seconds")
                anchors { bottom: parent.bottom; left: parent.left; right: parent.right; leftMargin: 14; rightMargin: 14 }
                height: 8; radius: 4; color: Md.alpha(Md.primary, 0.25)
                Rectangle { width: parent.width * w.now.getSeconds() / 59; height: 8; radius: 4; color: Md.primary
                    Behavior on width { NumberAnimation { duration: 300 } } }
            }
        }
        Rectangle {
            visible: w.on("date")
            width: 120; height: 170
            radius: Md.cornerXL
            color: Md.surfaceContainerHigh
            Rectangle { width: parent.width; height: 40; radius: Md.cornerXL; color: Md.tertiaryContainer
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: Md.cornerXL; color: parent.color }
                Txt { anchors.centerIn: parent; role: "labelLarge"; emphasized: true; color: Md.tertiaryContainerInk
                    text: w.now.toLocaleDateString(Qt.locale("de_DE"), "MMM").toUpperCase().replace(".", "") } }
            Num { anchors.horizontalCenter: parent.horizontalCenter; y: 46; px: 72; text: w.now.getDate() }
            Txt { anchors { horizontalCenter: parent.horizontalCenter; bottom: parent.bottom; bottomMargin: 10 } role: "labelLarge"; color: Md.surfaceVariantInk
                text: w.now.toLocaleDateString(Qt.locale("de_DE"), "dddd") }
        }
    }

    // ---- analog ----
    Blob {
        visible: w.variant === "analog"
        anchors.centerIn: parent
        size: 270; lobes: 12; depth: 0.045
        fill: Md.primaryContainer
        Repeater {   // hour dots
            model: 12
            Rectangle {
                required property int index
                readonly property real a: index / 12 * Math.PI * 2
                x: 135 + Math.sin(a) * 104 - width / 2; y: 135 - Math.cos(a) * 104 - height / 2
                width: index % 3 === 0 ? 12 : 6; height: width; radius: width / 2
                color: Md.alpha(Md.primaryContainerInk, index % 3 === 0 ? 0.8 : 0.35)
            }
        }
        Item {   // hour hand
            x: 135; y: 135
            rotation: (w.now.getHours() % 12 + w.now.getMinutes() / 60) * 30
            Rectangle { x: -8; y: -70; width: 16; height: 80; radius: 8; color: Md.primaryContainerInk }
        }
        Item {   // minute hand
            x: 135; y: 135
            rotation: w.now.getMinutes() * 6 + w.now.getSeconds() * 0.1
            Rectangle { x: -6; y: -100; width: 12; height: 110; radius: 6; color: Md.primary }
        }
        Item {   // second hand
            visible: w.on("seconds")
            x: 135; y: 135
            rotation: w.now.getSeconds() * 6
            Rectangle { x: -2; y: -112; width: 4; height: 124; radius: 2; color: Md.tertiary }
        }
        Rectangle { anchors.centerIn: parent; width: 22; height: 22; radius: 11; color: Md.tertiary }
    }

    // ---- minimal ----
    WSurface {
        visible: w.variant === "minimal"
        anchors.fill: parent
        radius: height / 2
        Row {
            anchors.centerIn: parent
            spacing: 14
            Num { px: 52; text: Qt.formatTime(w.now, "HH:mm"); anchors.verticalCenter: parent.verticalCenter }
            Rectangle {
                visible: w.on("date")
                anchors.verticalCenter: parent.verticalCenter
                width: dt.implicitWidth + 24; height: 40; radius: 20; color: Md.primaryContainer
                Txt { id: dt; anchors.centerIn: parent; role: "labelLarge"; color: Md.primaryContainerInk; text: w.now.toLocaleDateString(Qt.locale("de_DE"), "ddd d. MMM") }
            }
        }
    }
}
