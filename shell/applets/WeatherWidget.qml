import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// The weather now and for the next days, for the town set in
// Settings > Date & time (open-meteo.com).
// Variants (options.style): "card", "big" (the temperature, large, with
// today's high and low) and "list" (the next days one per line).
Item {
    id: root
    // Its accent colour (option "accent"): the theme's or one of its own.
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: Weather.ready && ["big", "list"].includes(options.style) ? options.style : "card"
    readonly property var today: Weather.days.length > 0 ? Weather.days[0] : null
    readonly property bool range: options.style === "range" && !!today && Weather.ready

    implicitWidth: 300
    implicitHeight: look === "card" ? column.implicitHeight : (look === "big" ? bigLook.implicitHeight : listLook.implicitHeight)

    ColumnLayout {
        id: column
        visible: root.look === "card"
        width: parent.width
        spacing: 12

        // No town yet, or no answer.
        RowLayout {
            visible: !Weather.ready
            Layout.fillWidth: true
            spacing: 12
            MIcon { icon: "partly_cloudy_day"; size: 30; color: Theme.inkMuted }
            Label {
                horizontalAlignment: Text.AlignLeft
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.inkMuted
                text: !Weather.wanted ? Lang.t("Type your town in Settings > Date & time.") : (Weather.problem || Lang.t("Getting the weather…"))
            }
            IconBtn {
                visible: !Weather.wanted
                icon: "settings"
                size: 40
                tonal: true
                label: Lang.t("Date & time")
                onClicked: Shell.openSettings("datetime")
            }
        }

        RowLayout {
            visible: Weather.ready
            Layout.fillWidth: true
            spacing: 14
            Blob {
                visible: root.range
                size: 72
                lobes: 9
                fill: root.pal.soft
                MIcon { anchors.centerIn: parent; icon: Weather.icon(Weather.code); filled: true; size: 38; color: root.pal.onSoft }
            }
            MIcon { visible: !root.range; icon: Weather.icon(Weather.code); filled: true; size: 46; color: root.pal.accent }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0
                Label { text: Weather.temperature + "°"; font.pixelSize: Theme.textDisplay - 8; font.weight: Font.Black; font.letterSpacing: -1 }
                Label {
                    horizontalAlignment: Text.AlignLeft
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: Weather.words(Weather.code) + ", " + Weather.where
                    font.pixelSize: Theme.textLabel
                    color: Theme.inkMuted
                }
            }
        }

        // Today's temperature on a low-to-high scale, independent of text alignment.
        RowLayout {
            visible: root.range
            Layout.fillWidth: true
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true
            spacing: 12
            Label { text: root.today ? root.today.min + "°" : ""; font.weight: Font.Bold }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 10
                radius: 5
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: root.pal.accent }
                    GradientStop { position: 1; color: Theme.tertiary }
                }
                Rectangle {
                    readonly property real fraction: !root.today || root.today.max === root.today.min ? 0.5
                        : Math.max(0, Math.min(1, (Weather.temperature - root.today.min) / (root.today.max - root.today.min)))
                    x: (parent.width - width) * fraction
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18; radius: 9
                    color: Theme.ink
                    border.width: 3
                    border.color: Theme.surface
                }
            }
            Label { text: root.today ? root.today.max + "°" : ""; font.weight: Font.Bold }
        }

        // The next days.
        RowLayout {
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true
            visible: Weather.ready && root.options.forecast !== false && Weather.days.length > 1
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: Weather.days.slice(1)
                Rectangle {
                    id: day
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: dayColumn.implicitHeight + 16
                    radius: Theme.cornerL
                    color: Theme.alpha(Theme.ink, 0.06)
                    ColumnLayout {
                        id: dayColumn
                        anchors.centerIn: parent
                        spacing: 2
                        Label { Layout.alignment: Qt.AlignHCenter; text: day.modelData.day; font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                        MIcon { Layout.alignment: Qt.AlignHCenter; icon: Weather.icon(day.modelData.code); size: 22; color: Theme.ink }
                        Label { Layout.alignment: Qt.AlignHCenter; text: day.modelData.max + "° " + day.modelData.min + "°"; font.pixelSize: Theme.textLabel; font.weight: Font.DemiBold }
                    }
                }
            }
        }
    }

    // ---- big ---------------------------------------------------------------------------
    ColumnLayout {
        id: bigLook
        visible: root.look === "big"
        width: parent.width
        spacing: 0
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Label {
                text: Weather.temperature + "°"
                font.pixelSize: 88
                font.weight: Font.Black
                font.letterSpacing: -4
                color: root.pal.accent
            }
            Item { Layout.fillWidth: true }
            MIcon { icon: Weather.icon(Weather.code); filled: true; size: 72; color: Theme.tertiary }
        }
        Label {
            horizontalAlignment: Text.AlignLeft
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: Weather.words(Weather.code)
            font.pixelSize: Theme.textTitle
            font.weight: Font.Bold
        }
        Label {
            horizontalAlignment: Text.AlignLeft
            Layout.fillWidth: true
            elide: Text.ElideRight
            text: Weather.where + (root.today ? "  ·  ↑ " + root.today.max + "°  ↓ " + root.today.min + "°" : "")
            color: Theme.inkMuted
        }
    }

    // ---- list ------------------------------------------------------------------------
    ColumnLayout {
        id: listLook
        visible: root.look === "list"
        width: parent.width
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            MIcon { icon: Weather.icon(Weather.code); filled: true; size: 30; color: root.pal.accent }
            Label { text: Weather.temperature + "°"; font.pixelSize: Theme.textHeadline; font.weight: Font.Black }
            Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; elide: Text.ElideRight; text: Weather.where; color: Theme.inkMuted }
        }
        Repeater {
            model: root.options.forecast !== false ? Weather.days.slice(1) : []
            RowLayout {
                id: line
                required property var modelData
                Layout.fillWidth: true
                spacing: 10
                Label { Layout.preferredWidth: 44; text: line.modelData.day; font.weight: Font.DemiBold }
                MIcon { icon: Weather.icon(line.modelData.code); size: 20 }
                Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; elide: Text.ElideRight; text: Weather.words(line.modelData.code); color: Theme.inkMuted; font.pixelSize: Theme.textLabel }
                Label { text: line.modelData.max + "°"; font.weight: Font.Black }
                Label { text: line.modelData.min + "°"; color: Theme.inkMuted }
            }
        }
    }
}
