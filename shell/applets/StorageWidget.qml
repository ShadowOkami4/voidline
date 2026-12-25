import Quickshell.Io
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Storage, three variants. pill: filled up to the share used, the free
// space on the fill. ring: a gauge around a cookie. drives: every drive
// (over 20 GB) as a row with a bar. Read from df, every few minutes while
// it can be seen.
Item {
    id: w
    property var options: ({})
    property bool live: true
    readonly property string variant: ["pill", "ring", "drives"].includes(options.style) ? options.style : "pill"
    function on(k) { return options[k] !== false }
    property var drives: []          // [{ path, size, used }]
    readonly property var sys: drives.find(d => d.path === "/") || { size: 0, used: 0 }
    readonly property real share: sys.size > 0 ? sys.used / sys.size : 0
    function gb(b) { return b >= 1e12 ? Lang.t("%1 TB").arg((b / 1e12).toFixed(1)) : Lang.t("%1 GB").arg(Math.round(b / 1e9)) }
    implicitWidth: ({ pill: 420, ring: 250, drives: 380 })[variant] || 420
    implicitHeight: ({ pill: 104, ring: 250, drives: 72 + Math.max(1, drives.length) * 58 })[variant] || 104
    readonly property real cardRadius: variant === "pill" ? height / 2 : M3.Md.cornerXXL

    Process {
        id: df
        command: ["df", "-B1", "--output=target,size,used", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "overlay", "-x", "squashfs"]
        stdout: StdioCollector { onStreamFinished: {
            w.drives = text.trim().split("\n").slice(1).map(l => l.trim().split(/\s+/)).filter(p => p.length === 3 && Number(p[1]) > 2e10)
                .map(p => ({ path: p[0], size: Number(p[1]), used: Number(p[2]) }))
        } }
    }
    Timer { running: w.live; interval: 300000; repeat: true; triggeredOnStart: true; onTriggered: df.running = true }
    // A preview (not live) reads it once, so it shows the real drive.
    Component.onCompleted: if (!live) df.running = true
    function nameOf(p) { return p === "/" ? Lang.t("System") : p.split("/").pop().replace(/^./, c => c.toUpperCase()) }

    // ---- pill ----
    Item {
        visible: w.variant === "pill"
        anchors.fill: parent
        Rectangle {
            x: 12; y: 12; width: parent.width - 24; height: parent.height - 24
            radius: height / 2
            color: M3.Md.surfaceContainerHighest
            M3.Txt { anchors { right: parent.right; rightMargin: 24; verticalCenter: parent.verticalCenter } role: "titleMedium"; visible: w.on("percent"); text: Math.round(w.share * 100) + "%"; color: M3.Md.surfaceVariantInk }
        }
        Rectangle {
            x: 12; y: 12
            width: Math.max(250, (parent.width - 24) * w.share)
            height: parent.height - 24
            radius: height / 2
            color: M3.Md.primaryContainer
            Column {
                x: 26; anchors.verticalCenter: parent.verticalCenter
                M3.Txt { role: "titleLarge"; text: Lang.t("%1 free").arg(w.gb(w.sys.size - w.sys.used)); color: M3.Md.primaryContainerInk }
                M3.Txt { role: "bodySmall"; visible: w.on("used"); text: Lang.t("%1 of %2 used").arg(w.gb(w.sys.used)).arg(w.gb(w.sys.size)); color: M3.Md.primaryContainerInk; opacity: 0.8 }
            }
            Rectangle {
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                width: parent.height - 16; height: width; radius: width / 2
                color: M3.Md.alpha(M3.Md.primaryContainerInk, 0.12)
                M3.Icon { anchors.centerIn: parent; name: "hard_drive"; filled: true; color: M3.Md.primaryContainerInk }
            }
        }
    }
    // ---- ring ----
    Item {
        visible: w.variant === "ring"
        anchors.fill: parent
        WArc { anchors.fill: parent; anchors.margins: 18; thickness: 16; value: w.share; ink: w.share > 0.9 ? M3.Md.error : M3.Md.primary }
        Blob {
            anchors.centerIn: parent; size: 150; lobes: 9; fill: M3.Md.primaryContainer
            Column { anchors.centerIn: parent
                WNum { anchors.horizontalCenter: parent.horizontalCenter; px: 44; text: Math.round(w.share * 100) + "%"; color: M3.Md.primaryContainerInk }
                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; text: Lang.t("%1 free").arg(w.gb(w.sys.size - w.sys.used)); color: M3.Md.primaryContainerInk } }
        }
    }
    // ---- drives ----
    Column {
        visible: w.variant === "drives"
        x: 20; y: 18; width: parent.width - 40
        spacing: 10
        Row { spacing: 8
            M3.Icon { name: "hard_drive"; filled: true; color: M3.Md.primary; anchors.verticalCenter: parent.verticalCenter }
            M3.Txt { role: "titleMedium"; text: Lang.t("Drives"); anchors.verticalCenter: parent.verticalCenter } }
        Repeater {
            model: w.drives
            Column {
                id: dr
                required property var modelData
                readonly property real s: modelData.used / modelData.size
                width: parent.width; spacing: 6
                Item { width: parent.width; height: 20
                    M3.Txt { role: "labelLarge"; text: w.nameOf(dr.modelData.path) }
                    M3.Txt { anchors.right: parent.right; role: "labelMedium"; color: dr.s > 0.9 ? M3.Md.error : M3.Md.surfaceVariantInk; text: Lang.t("%1 free").arg(w.gb(dr.modelData.size - dr.modelData.used)) } }
                Item { width: parent.width; height: 14
                    Rectangle { width: Math.max(14, parent.width * dr.s); height: 14; radius: 7; color: dr.s > 0.9 ? M3.Md.error : M3.Md.primary }
                    Rectangle { x: parent.width * dr.s + 4; width: Math.max(0, parent.width - x); height: 14; radius: 7; color: M3.Md.surfaceContainerHighest } }
            }
        }
    }
}
