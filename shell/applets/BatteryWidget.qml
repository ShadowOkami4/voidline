import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The battery: charge as a ring, charging or how long it lasts.
// Variants (options.style): "ring", "bar" (a battery shape that fills) and
// "big" (the number, large).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["bar", "big", "segments"].includes(options.style) ? options.style : "ring"

    implicitWidth: 280
    implicitHeight: look === "segments" ? segments.implicitHeight : look === "ring" ? row.implicitHeight : (look === "bar" ? barLook.implicitHeight : bigLook.implicitHeight)
    readonly property color tone: Battery.percent <= 15 && !Battery.charging ? Theme.error : (Battery.charging ? Theme.tertiary : root.pal.accent)
    readonly property string status: !Battery.available ? Lang.t("Runs on mains power")
        : Battery.charging ? (Battery.percent >= 100 ? Lang.t("Full") : (seconds > 0 ? Lang.t("Full in %1", span(seconds)) : Lang.t("charging")))
        : (seconds > 0 ? Lang.t("%1 left", span(seconds)) : Lang.t("On battery"))

    readonly property var device: Battery.device
    // Seconds until empty or full, 0 when not known.
    readonly property real seconds: !Battery.available ? 0 : (Battery.charging ? device.timeToFull : device.timeToEmpty)
    function span(s) {
        const m = Math.round(s / 60)
        return m >= 60 ? Lang.t("%1 h %2 min", Math.floor(m / 60), m % 60) : Lang.t("%1 min", m)
    }

    RowLayout {
        id: row
        visible: root.look === "ring"
        width: parent.width
        spacing: 16

        Ring {
            size: 64
            thickness: 6
            level: Battery.percent / 100
            tone: Battery.percent <= 15 && !Battery.charging ? Theme.error : (Battery.charging ? Theme.tertiary : root.pal.accent)
            icon: Battery.available ? Battery.icon : "power"
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            Label {
                text: Battery.available ? Battery.percent + " %" : Lang.t("No battery")
                font.pixelSize: Theme.textHeadline
                font.weight: Font.Black
            }
            Label {
                horizontalAlignment: Text.AlignLeft
                Layout.fillWidth: true
                elide: Text.ElideRight
                font.pixelSize: Theme.textLabel
                color: Theme.inkMuted
                text: !Battery.available ? Lang.t("Runs on mains power")
                    : Battery.charging ? (Battery.percent >= 100 ? Lang.t("Full") : (root.seconds > 0 ? Lang.t("Full in %1", root.span(root.seconds)) : Lang.t("charging")))
                    : (root.seconds > 0 ? Lang.t("%1 left", root.span(root.seconds)) : Lang.t("On battery"))
            }
        }
    }

    ColumnLayout {
        id: segments
        visible: root.look === "segments"
        width: parent.width
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            MIcon { icon: Battery.available ? Battery.icon : "power"; size: 26; color: root.tone }
            Label {
                visible: Battery.available
                text: Battery.percent + "%"
                font.weight: Font.Black
                font.pixelSize: Theme.textHeadline
            }
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignRight
                text: root.status
                color: Theme.inkMuted
                font.pixelSize: Theme.textLabel
            }
        }
        RowLayout {
            visible: Battery.available
            Layout.fillWidth: true
            spacing: 4
            Repeater {
                model: segments.visible ? 20 : 0
                Rectangle {
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 30
                    radius: width / 2
                    color: Theme.alpha(root.tone, 0.18)
                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: parent.height * Math.max(0, Math.min(1, Battery.percent / 5 - index))
                        radius: parent.radius
                        color: root.tone
                    }
                }
            }
        }
    }

    // ---- bar: a battery that fills ----------------------------------------------
    ColumnLayout {
        id: barLook
        visible: root.look === "bar"
        width: parent.width
        spacing: 10
        RowLayout {
            Layout.fillWidth: true
            spacing: 4
            Rectangle {
                id: cell
                Layout.fillWidth: true
                implicitHeight: 54
                radius: 14
                color: "transparent"
                border.width: 3
                border.color: Theme.alpha(Theme.ink, 0.35)
                Rectangle {
                    x: 6; y: 6
                    height: parent.height - 12
                    width: Math.max(height / 2, (parent.width - 12) * Math.max(0, Math.min(1, Battery.percent / 100)))
                    radius: 9
                    color: root.tone
                    Behavior on width { Spring {} }
                }
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    MIcon { visible: Battery.charging; anchors.verticalCenter: parent.verticalCenter; icon: "bolt"; filled: true; size: 20; color: Theme.ink }
                    Label {
                        anchors.verticalCenter: parent.verticalCenter
                        text: Battery.available ? Battery.percent + " %" : "–"
                        font.pixelSize: Theme.textTitle + 2
                        font.weight: Font.Black
                        style: Text.Outline
                        styleColor: Theme.alpha(Theme.surface, 0.35)
                    }
                }
            }
            Rectangle { implicitWidth: 6; implicitHeight: 20; radius: 3; color: Theme.alpha(Theme.ink, 0.35) }
        }
        Label {
            horizontalAlignment: Text.AlignLeft
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.status
            font.pixelSize: Theme.textLabel
            color: Theme.inkMuted
        }
    }

    // ---- big: the number --------------------------------------------------------------
    ColumnLayout {
        id: bigLook
        visible: root.look === "big"
        width: parent.width
        spacing: -4
        RowLayout {
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true
            spacing: 6
            Label {
                text: Battery.available ? Battery.percent : "–"
                font.pixelSize: 84
                font.weight: Font.Black
                font.letterSpacing: -4
                font.features: ({ tnum: 1 })
                color: root.tone
            }
            ColumnLayout {
                Layout.alignment: Qt.AlignBottom
                Layout.bottomMargin: 16
                spacing: 0
                MIcon { icon: Battery.available ? Battery.icon : "power"; size: 26; filled: true; color: root.tone }
                Label { text: "%"; font.pixelSize: Theme.textHeadline; font.weight: Font.Black }
            }
        }
        Label {
            horizontalAlignment: Text.AlignLeft
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: root.status
            color: Theme.inkMuted
        }
    }
}
