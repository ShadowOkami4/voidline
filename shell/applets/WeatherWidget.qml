import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Weather (Open-Meteo, for the town set under Account):
//  highlow – today's high in a large scalloped cookie, the low in a smaller
//            one over it; now and the place along the top.
//  now     – the symbol huge in a cookie, the temperature beside it.
//  pill    – symbol, temperature, place in a row.
//  days    – the next three days as cookies.
Item {
    id: w
    property var options: ({})
    readonly property string variant: ["highlow", "now", "pill", "days"].includes(options.style) ? options.style : "highlow"
    function on(k) { return options[k] !== false }
    readonly property var pal: Widgets.palette(options.accent)
    readonly property bool bare: false
    readonly property var today: Weather.days.length ? Weather.days[0] : { min: 0, max: 0, code: Weather.code }
    implicitWidth: ({ days: 420, now: 270, pill: 330 })[variant] || 270
    implicitHeight: variant === "pill" ? 100 : 250
    readonly property real cardRadius: variant === "pill" ? height / 2 : M3.Md.cornerXXL
    readonly property string sym: Weather.icon(Weather.code)

    // Not set up, or nothing read yet.
    M3.Interactive {
        visible: !Weather.ready
        anchors.fill: parent
        color: "transparent"; showLayer: !Weather.wanted
        restRadius: w.cardRadius
        onClicked: if (!Weather.wanted) Shell.openSettings("users")
        Column {
            anchors.centerIn: parent
            width: parent.width - 48
            spacing: 8
            Blob { anchors.horizontalCenter: parent.horizontalCenter; visible: w.variant !== "pill"; size: 72; lobes: 9; fill: M3.Md.surfaceContainerHighest
                M3.Icon { anchors.centerIn: parent; size: 32; name: "partly_cloudy_day"; color: M3.Md.surfaceVariantInk } }
            M3.Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; wrapMode: Text.WordWrap; role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                text: !Weather.wanted ? Lang.t("Type your town in Settings > Account.") : (Weather.problem || Lang.t("Getting the weather…")) }
        }
    }

    Row {
        visible: Weather.ready && w.variant !== "pill"
        x: 20; y: 16; spacing: 6
        M3.Icon { name: w.sym; size: 18; filled: true; color: M3.Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
        M3.Txt { role: "labelLarge"; color: M3.Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, w.width - 64); elide: Text.ElideRight
            text: Weather.temperature + "°" + (w.on("place") && Weather.where ? " · " + Weather.where : "") }
    }
    Item {
        visible: Weather.ready && w.variant === "highlow"
        anchors.fill: parent
        Blob {
            x: 16; y: 40; size: 170; lobes: 12; depth: 0.05
            fill: w.pal.soft
            Column { anchors.centerIn: parent; anchors.verticalCenterOffset: 4
                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; text: Lang.t("High"); color: w.pal.onSoft }
                WNum { anchors.horizontalCenter: parent.horizontalCenter; px: 60; text: w.today.max + "°"; color: w.pal.onSoft } }
        }
        Blob {
            x: 140; y: 122; size: 110; lobes: 10; depth: 0.06
            fill: M3.Md.surfaceContainerHighest
            Column { anchors.centerIn: parent
                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; text: Lang.t("Low"); color: M3.Md.surfaceVariantInk }
                WNum { anchors.horizontalCenter: parent.horizontalCenter; px: 38; text: w.today.min + "°" } }
        }
    }
    Row {
        visible: Weather.ready && w.variant === "days"
        x: 20; y: 52; spacing: 14
        Repeater {
            model: Weather.days.slice(0, 3)
            Column {
                id: day
                required property var modelData
                required property int index
                spacing: 6
                Blob { size: 116; lobes: [12, 8, 5][day.index]; fill: day.index === 0 ? w.pal.soft : M3.Md.surfaceContainerHighest
                    Column { anchors.centerIn: parent
                        M3.Icon { anchors.horizontalCenter: parent.horizontalCenter; name: Weather.icon(day.modelData.code); filled: true; color: day.index === 0 ? w.pal.onSoft : M3.Md.surfaceInk }
                        WNum { anchors.horizontalCenter: parent.horizontalCenter; px: 34; text: day.modelData.max + "°"; color: day.index === 0 ? w.pal.onSoft : M3.Md.surfaceInk } } }
                M3.Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; color: M3.Md.surfaceVariantInk
                    text: [Lang.t("Today"), Lang.t("Tomorrow"), day.modelData.day][day.index] + " · " + day.modelData.min + "°" }
            }
        }
    }
    Item {
        visible: Weather.ready && w.variant === "now"
        anchors.fill: parent
        Blob { x: 18; y: 50; size: 150; lobes: 12; depth: 0.05; fill: w.pal.soft
            M3.Icon { anchors.centerIn: parent; size: 76; name: w.sym; filled: true; color: w.pal.onSoft } }
        WNum { anchors { right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 30 } px: 84; text: Weather.temperature + "°" }
        M3.Txt { anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 14 } role: "labelMedium"; color: M3.Md.surfaceVariantInk; visible: w.on("range"); text: "↑" + w.today.max + "°  ↓" + w.today.min + "°" }
    }
    Row {
        visible: Weather.ready && w.variant === "pill"
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 14
        Blob { size: 80; lobes: 9; fill: w.pal.soft; anchors.verticalCenter: parent.verticalCenter
            M3.Icon { anchors.centerIn: parent; size: 36; name: w.sym; filled: true; color: w.pal.onSoft } }
        WNum { px: 54; text: Weather.temperature + "°"; anchors.verticalCenter: parent.verticalCenter }
        Column { anchors.verticalCenter: parent.verticalCenter
            M3.Txt { role: "titleMedium"; visible: w.on("place"); text: Weather.where; width: Math.min(implicitWidth, 120); elide: Text.ElideRight }
            M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk; visible: w.on("range"); text: "↑" + w.today.max + "°  ↓" + w.today.min + "°" } }
    }
}
