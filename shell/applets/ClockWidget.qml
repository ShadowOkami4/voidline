import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// A large clock with the date, and the clocks for other places from
// Settings > Date & time underneath. Variants (options.style): "classic",
// "stacked" (hours over minutes, large) and "analog" (a dial with hands).
Item {
    id: root
    property Item backdrop: null
    property rect sampleArea
    property bool live: true
    readonly property bool glass: options.liquidGlass === true
    readonly property var pal: Widgets.palette(options.accent)
    property var options: ({})
    readonly property string look: ["stacked", "analog", "split"].includes(options.style) ? options.style : "classic"

    implicitWidth: look === "split" ? split.implicitWidth : look === "classic" ? Math.max(300, timeLabel.implicitWidth) : (look === "stacked" ? stacked.implicitWidth : analog.implicitWidth)
    implicitHeight: look === "split" ? split.implicitHeight : look === "classic" ? column.implicitHeight : (look === "stacked" ? stacked.implicitHeight : analog.implicitHeight)

    SystemClock { id: clock; precision: root.options.seconds ? SystemClock.Seconds : SystemClock.Minutes }
    readonly property var zones: root.options.zones !== false ? Config.worldClocks : []

    ColumnLayout {
        id: column
        visible: root.look === "classic"
        width: parent.width
        spacing: 2

        Label {
            id: timeLabel
            horizontalAlignment: Text.AlignLeft
            Layout.fillWidth: true
            text: Qt.formatDateTime(clock.date, Config.clock24h ? (root.options.seconds ? "HH:mm:ss" : "HH:mm") : (root.options.seconds ? "h:mm:ss AP" : "h:mm AP"))
            font.pixelSize: Theme.textDisplay + 8
            layer.enabled: root.glass && column.visible && !!root.backdrop && GraphicsInfo.api !== GraphicsInfo.Software
            layer.smooth: true
            layer.textureSize: Qt.size(Math.max(1, width * 2), Math.max(1, height * 2))
            layer.samplerName: "glyph"
            layer.effect: ShaderEffect {
                fragmentShader: Qt.resolvedUrl("../assets/shaders/liquidtime.frag.qsb")
                property size dims: Qt.size(Math.max(1, width), Math.max(1, height))
                property color ink: Theme.ink
                property color accent: root.pal.accent
                property real opacityMix: ({clear: 0.09, balanced: 0.22, bold: 0.42})[root.options.glassTint] ?? 0.22
                property real pad: 16
                property var source: ShaderEffectSource {
                    sourceItem: root.backdrop
                    readonly property real scaleFactor: root.sampleArea.width / Math.max(1, root.width)
                    sourceRect: Qt.rect(root.sampleArea.x - pad * scaleFactor, root.sampleArea.y - pad * scaleFactor,
                        (timeLabel.width + 2 * pad) * scaleFactor, (timeLabel.height + 2 * pad) * scaleFactor)
                    textureSize: Qt.size(timeLabel.width + 2 * pad, timeLabel.height + 2 * pad)
                    live: root.live
                    visible: false
                }
            }
            font.weight: Font.Black
            font.letterSpacing: -2
            font.features: ({ tnum: 1 })
        }
        Label {
            horizontalAlignment: Text.AlignLeft
            Layout.fillWidth: true
            visible: root.options.date !== false
            text: Lang.date(clock.date, Lang.t("dddd, d MMMM"))
            font.pixelSize: Theme.textTitle
            font.weight: Font.DemiBold
            color: root.pal.accent
        }

        // Other places, one line each.
        ColumnLayout {
            visible: root.zones.length > 0
            Layout.fillWidth: true
            Layout.topMargin: 12
            spacing: 4
            Repeater {
                model: root.zones
                RowLayout {
                    id: zone
                    required property string modelData
                    readonly property var there: Clocks.timeIn(modelData, clock.date)
                    Layout.fillWidth: true
                    spacing: 8
                    MIcon { icon: "public"; size: 16; color: Theme.inkMuted }
                    Label { Layout.fillWidth: true; horizontalAlignment: Text.AlignLeft; elide: Text.ElideRight; text: Clocks.cityOf(zone.modelData) }
                    Label { text: Clocks.difference(zone.modelData, clock.date); font.pixelSize: Theme.textLabelS; color: Theme.inkMuted }
                    Label {
                        text: zone.there ? Qt.formatDateTime(zone.there, Config.clock24h ? "HH:mm" : "h:mm AP") : "–"
                        font.weight: Font.Bold
                        font.features: ({ tnum: 1 })
                    }
                }
            }
        }
    }

    // Two tonal tiles, with time always read hours first.
    ColumnLayout {
        id: split
        visible: root.look === "split"
        spacing: 10
        RowLayout {
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true
            spacing: 6
            Repeater {
                model: split.visible ? 2 : 0
                Rectangle {
                    required property int index
                    implicitWidth: 132
                    implicitHeight: 112
                    radius: index ? 56 : Theme.cornerXL
                    color: index ? root.pal.accent : root.pal.soft
                    Label {
                        anchors.centerIn: parent
                        text: Qt.formatDateTime(clock.date, index ? "mm" : (Config.clock24h ? "HH" : "hh"))
                        font.pixelSize: 66
                        font.weight: Font.Black
                        font.features: ({ tnum: 1 })
                        color: index ? root.pal.onAccent : root.pal.onSoft
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            visible: root.options.date !== false || root.options.seconds || !Config.clock24h
            Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignLeft
                text: root.options.date !== false ? Lang.date(clock.date, Lang.t("dddd, d MMMM")) : ""
                font.weight: Font.Bold
            }
            Label {
                visible: root.options.seconds || !Config.clock24h
                text: Qt.formatDateTime(clock.date, root.options.seconds ? (Config.clock24h ? "ss" : "ss AP") : "AP")
                color: root.pal.accent
                font.weight: Font.Black
            }
        }
    }

    // ---- stacked: hours over minutes ------------------------------------------
    RowLayout {
        id: stacked
        visible: root.look === "stacked"
        spacing: 18
        ColumnLayout {
            spacing: -26
            Label {
                text: Qt.formatDateTime(clock.date, Config.clock24h ? "HH" : "hh")
                font.pixelSize: 96
                font.weight: Font.Black
                font.letterSpacing: -4
                font.features: ({ tnum: 1 })
                color: root.pal.accent
            }
            Label {
                text: Qt.formatDateTime(clock.date, "mm")
                font.pixelSize: 96
                font.weight: Font.Black
                font.letterSpacing: -4
                font.features: ({ tnum: 1 })
            }
        }
        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Label {
                visible: root.options.seconds === true
                text: Qt.formatDateTime(clock.date, "ss")
                font.pixelSize: Theme.textHeadline
                font.weight: Font.Black
                font.features: ({ tnum: 1 })
                color: Theme.tertiary
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, "dddd")
                font.pixelSize: Theme.textTitle
                font.weight: Font.Bold
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, Lang.t("d MMMM"))
                color: Theme.inkMuted
            }
            Label {
                visible: !Config.clock24h
                text: Qt.formatDateTime(clock.date, "AP")
                color: Theme.inkMuted
                font.weight: Font.Bold
            }
        }
    }

    // ---- analog: a dial with hands --------------------------------------------
    RowLayout {
        id: analog
        visible: root.look === "analog"
        spacing: 20
        Item {
            id: dial
            LayoutMirroring.enabled: false
            LayoutMirroring.childrenInherit: true
            implicitWidth: 150
            implicitHeight: 150
            readonly property real h: clock.date.getHours() % 12 + clock.date.getMinutes() / 60
            readonly property real m: clock.date.getMinutes() + clock.date.getSeconds() / 60
            Loader {
                active: root.glass && analog.visible
                anchors.fill: parent
                sourceComponent: WidgetCard {
                    readonly property real k: root.sampleArea.width / Math.max(1, root.width)
                    radius: width / 2
                    opts: ({ look: "liquid", tone: root.options.accent, outline: false })
                    backdrop: root.backdrop
                    area: Qt.rect(root.sampleArea.x + (analog.x + dial.x) * k, root.sampleArea.y + (analog.y + dial.y) * k, width * k, height * k)
                    live: root.live
                    refraction: 10
                    Rectangle {
                        anchors.fill: parent
                        radius: width / 2
                        color: Theme.alpha(Theme.surface, ({clear: 0.12, balanced: 0.32, bold: 0.56})[root.options.glassTint] ?? 0.32)
                    }
                }
            }
            Rectangle {
                visible: !root.glass
                anchors.fill: parent
                radius: width / 2
                color: Theme.alpha(Theme.ink, 0.05)
                border.width: 2
                border.color: Theme.alpha(Theme.ink, 0.1)
            }
            Repeater {
                model: 12
                Rectangle {
                    required property int index
                    readonly property bool major: index % 3 === 0
                    x: dial.width / 2 - width / 2
                    y: 8
                    width: major ? 4 : 2
                    height: major ? 12 : 7
                    radius: width / 2
                    color: major ? Theme.ink : Theme.inkMuted
                    transform: Rotation { origin.x: width / 2; origin.y: dial.height / 2 - 8; angle: index * 30 }
                }
            }
            Rectangle {
                x: dial.width / 2 - width / 2; y: dial.height / 2 - 40
                width: 6; height: 48; radius: 3; color: Theme.ink; antialiasing: true
                transform: Rotation { origin.x: 3; origin.y: 40; angle: dial.h * 30 }
            }
            Rectangle {
                x: dial.width / 2 - width / 2; y: dial.height / 2 - 58
                width: 4; height: 66; radius: 2; color: root.pal.accent; antialiasing: true
                transform: Rotation { origin.x: 2; origin.y: 58; angle: dial.m * 6 }
            }
            Rectangle {
                visible: root.options.seconds === true
                x: dial.width / 2 - width / 2; y: dial.height / 2 - 62
                width: 2; height: 74; radius: 1; color: Theme.tertiary; antialiasing: true
                transform: Rotation { origin.x: 1; origin.y: 62; angle: clock.date.getSeconds() * 6 }
            }
            Rectangle { anchors.centerIn: parent; width: 12; height: 12; radius: 6; color: root.pal.accent }
        }
        ColumnLayout {
            Layout.alignment: Qt.AlignVCenter
            spacing: 2
            Label {
                text: Qt.formatDateTime(clock.date, Config.clock24h ? "HH:mm" : "h:mm AP")
                font.pixelSize: Theme.textHeadline
                font.weight: Font.Black
                font.features: ({ tnum: 1 })
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, "dddd")
                font.weight: Font.Bold
                color: root.pal.accent
            }
            Label {
                visible: root.options.date !== false
                text: Lang.date(clock.date, Lang.t("d MMMM"))
                color: Theme.inkMuted
            }
        }
    }
}
