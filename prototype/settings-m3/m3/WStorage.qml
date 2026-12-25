import Quickshell.Io
import QtQuick
import qs.widgets

// Storage, three variants. pill: filled up to the share used, free space on
// the fill. ring: a ring gauge around a cookie. drives: every drive as a
// row with a bar. Read from df.
WSurface {
    id: w
    property string variant: "pill"
    property var opts: ({})
    function on(k, d) { return opts[k] !== undefined ? opts[k] : (d === undefined ? true : d) }
    property var drives: []          // [{ path, size, used }]
    readonly property var root: drives.find(d => d.path === "/") || { size: 0, used: 0 }
    readonly property real share: root.size > 0 ? root.used / root.size : 0
    function gb(b) { return b >= 1e12 ? (b / 1e12).toFixed(1).replace(".", ",") + " TB" : Math.round(b / 1e9) + " GB" }
    implicitWidth: ({ pill: 420, ring: 250, drives: 380 })[variant] || 420
    implicitHeight: ({ pill: 104, ring: 250, drives: 72 + drives.length * 58 })[variant] || 104
    radius: variant === "pill" ? height / 2 : Md.cornerXXL
    Process {
        running: true
        command: ["df", "-B1", "--output=target,size,used", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "overlay"]
        stdout: StdioCollector { onStreamFinished: {
            w.drives = text.trim().split("\n").slice(1).map(l => l.trim().split(/\s+/)).filter(p => p.length === 3 && Number(p[1]) > 2e10)
                .map(p => ({ path: p[0], size: Number(p[1]), used: Number(p[2]) }))
        } }
    }
    function nameOf(p) { return p === "/" ? "System" : p.split("/").pop().replace(/^./, c => c.toUpperCase()) }

    // ---- pill ----
    Item {
        visible: w.variant === "pill"
        anchors.fill: parent
        Rectangle {
            x: 12; y: 12; width: parent.width - 24; height: parent.height - 24
            radius: height / 2
            color: Md.surfaceContainerHighest
            Txt { anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } role: "titleMedium"; visible: w.on("percent"); text: Math.round(w.share * 100) + "%"; color: Md.surfaceVariantInk }
        }
        Rectangle {
            x: 12; y: 12
            width: Math.max(250, (parent.width - 24) * w.share)
            height: parent.height - 24
            radius: height / 2
            color: Md.primaryContainer
            Column {
                x: 26; anchors.verticalCenter: parent.verticalCenter
                Txt { role: "titleLarge"; text: w.gb(w.root.size - w.root.used) + " frei"; color: Md.primaryContainerInk }
                Txt { role: "bodySmall"; visible: w.on("used"); text: w.gb(w.root.used) + " von " + w.gb(w.root.size) + " belegt"; color: Md.primaryContainerInk; opacity: 0.8 }
            }
            Rectangle {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: parent.height - 16; height: width; radius: width / 2
                color: Md.alpha(Md.primaryContainerInk, 0.12)
                Icon { anchors.centerIn: parent; name: "hard_drive"; filled: true; color: Md.primaryContainerInk }
            }
        }
    }
    // ---- ring ----
    Item {
        visible: w.variant === "ring"
        anchors.fill: parent
        Arc { anchors.fill: parent; anchors.margins: 18; thickness: 16; value: w.share; ink: w.share > 0.9 ? Md.error : Md.primary }
        Blob {
            anchors.centerIn: parent; size: 150; lobes: 9; fill: Md.primaryContainer
            Column { anchors.centerIn: parent
                Num { anchors.horizontalCenter: parent.horizontalCenter; px: 44; text: Math.round(w.share * 100) + "%"; color: Md.primaryContainerInk }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; text: w.gb(w.root.size - w.root.used) + " frei"; color: Md.primaryContainerInk } }
        }
    }
    // ---- drives ----
    Column {
        visible: w.variant === "drives"
        x: 20; y: 18; width: parent.width - 40
        spacing: 10
        Row { spacing: 8
            Icon { name: "hard_drive"; filled: true; color: Md.primary; anchors.verticalCenter: parent.verticalCenter }
            Txt { role: "titleMedium"; text: "Laufwerke"; anchors.verticalCenter: parent.verticalCenter } }
        Repeater {
            model: w.drives
            Column {
                required property var modelData
                readonly property real s: modelData.used / modelData.size
                width: parent.width; spacing: 6
                Item { width: parent.width; height: 20
                    Txt { role: "labelLarge"; text: w.nameOf(modelData.path) }
                    Txt { anchors.right: parent.right; role: "labelMedium"; color: parent.parent.s > 0.9 ? Md.error : Md.surfaceVariantInk; text: w.gb(modelData.size - modelData.used) + " frei" } }
                Item { width: parent.width; height: 14
                    Rectangle { width: Math.max(14, parent.width * parent.parent.s); height: 14; radius: 7; color: parent.parent.s > 0.9 ? Md.error : Md.primary }
                    Rectangle { x: parent.width * parent.parent.s + 4; width: Math.max(0, parent.width - x); height: 14; radius: 7; color: Md.surfaceContainerHighest } }
            }
        }
    }
}
