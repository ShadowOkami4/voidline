import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The battery: charge as a ring, charging or how long it lasts.
Item {
    id: root
    property var options: ({})

    implicitWidth: 280
    implicitHeight: row.implicitHeight

    readonly property var device: Battery.device
    // Seconds until empty or full, 0 when not known.
    readonly property real seconds: !Battery.available ? 0 : (Battery.charging ? device.timeToFull : device.timeToEmpty)
    function span(s) {
        const m = Math.round(s / 60)
        return m >= 60 ? Lang.t("%1 h %2 min", Math.floor(m / 60), m % 60) : Lang.t("%1 min", m)
    }

    RowLayout {
        id: row
        width: parent.width
        spacing: 16

        Ring {
            size: 64
            thickness: 6
            level: Battery.percent / 100
            tone: Battery.percent <= 15 && !Battery.charging ? Theme.error : (Battery.charging ? Theme.tertiary : Theme.primary)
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
}
