import QtQuick
import qs.services
import qs.widgets

// Weather: today's high in a large scalloped cookie, the low in a smaller
// dark one overlapping it; now and the place along the top. "highlow" or
// "days" (the next three days as cookies). Read from the Weather service.
WSurface {
    id: w
    property string variant: "highlow"
    property var opts: ({})
    function on(k, d) { return opts[k] !== undefined ? opts[k] : (d === undefined ? true : d) }
    readonly property var today: Weather.days.length ? Weather.days[0] : { min: 8, max: 19, code: 2 }
    implicitWidth: ({ days: 420, now: 270, pill: 330 })[variant] || 270
    implicitHeight: variant === "pill" ? 100 : 250
    radius: variant === "pill" ? height / 2 : Md.cornerXXL
    readonly property int temp: Weather.ready ? Weather.temperature : 10
    readonly property string sym: Weather.ready ? Weather.icon(Weather.code) : "partly_cloudy_day"
    Row {
        visible: w.variant !== "pill"
        x: 20; y: 16; spacing: 6
        Icon { name: Weather.ready ? Weather.icon(Weather.code) : "partly_cloudy_day"; size: 18; filled: true; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
        Txt { role: "labelLarge"; color: Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter
            text: (Weather.ready ? Weather.temperature : 12) + "°" + (w.on("place") ? " · " + (Weather.where || "Gelsenkirchen") : "") }
    }
    Item {
        visible: w.variant === "highlow"
        anchors.fill: parent
        Blob {
            id: hi
            x: 16; y: 40; size: 170; lobes: 12; depth: 0.05
            fill: Md.primaryContainer
            Column { anchors.centerIn: parent; anchors.verticalCenterOffset: 4
                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; text: Proto.t("Hoch"); color: Md.primaryContainerInk }
                Num { anchors.horizontalCenter: parent.horizontalCenter; px: 60; text: w.today.max + "°"; color: Md.primaryContainerInk } }
        }
        Blob {   // ring in the surface colour, then the low
            x: 140; y: 122; size: 124; lobes: 10; depth: 0.06
            fill: Proto.widgetLook === "expressive" ? Md.surfaceContainer : "transparent"
            Blob {
                anchors.centerIn: parent; size: 110; lobes: 10; depth: 0.06
                fill: Md.surfaceContainerHighest
                Column { anchors.centerIn: parent
                    Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelMedium"; text: Proto.t("Tief"); color: Md.surfaceVariantInk }
                    Num { anchors.horizontalCenter: parent.horizontalCenter; px: 38; text: w.today.min + "°" } }
            }
        }
    }
    Row {
        visible: w.variant === "days"
        x: 20; y: 52; spacing: 14
        Repeater {
            model: (Weather.days.length ? Weather.days : [{ day: "", min: 8, max: 19, code: 2 }, { min: 6, max: 14, code: 61 }, { min: 3, max: 9, code: 3 }]).slice(0, 3)
            Column {
                required property var modelData
                required property int index
                spacing: 6
                Blob { size: 116; lobes: [12, 8, 5][index]; fill: index === 0 ? Md.primaryContainer : Md.surfaceContainerHighest
                    Column { anchors.centerIn: parent
                        Icon { anchors.horizontalCenter: parent.horizontalCenter; name: Weather.icon(modelData.code); filled: true; color: index === 0 ? Md.primaryContainerInk : Md.surfaceInk }
                        Num { anchors.horizontalCenter: parent.horizontalCenter; px: 34; text: modelData.max + "°"; color: index === 0 ? Md.primaryContainerInk : Md.surfaceInk } } }
                Txt { anchors.horizontalCenter: parent.horizontalCenter; role: "labelLarge"; color: Md.surfaceVariantInk; text: [Proto.t("Heute"), Proto.t("Morgen"), Proto.t("Danach")][index] + " · " + modelData.min + "°" }
            }
        }
    }
    // now: the symbol huge in a cookie, the temperature beside it
    Item {
        visible: w.variant === "now"
        anchors.fill: parent
        Blob { x: 18; y: 50; size: 150; lobes: 12; depth: 0.05; fill: Md.primaryContainer
            Icon { anchors.centerIn: parent; size: 76; name: w.sym; filled: true; color: Md.primaryContainerInk } }
        Num { anchors { right: parent.right; rightMargin: 20; bottom: parent.bottom; bottomMargin: 30 } px: 84; text: w.temp + "°" }
        Txt { anchors { right: parent.right; rightMargin: 24; bottom: parent.bottom; bottomMargin: 14 } role: "labelMedium"; color: Md.surfaceVariantInk; visible: w.on("range"); text: "↑" + w.today.max + "°  ↓" + w.today.min + "°" }
    }
    // pill: compact row
    Row {
        visible: w.variant === "pill"
        x: 10; anchors.verticalCenter: parent.verticalCenter
        spacing: 14
        Blob { size: 80; lobes: 9; fill: Md.primaryContainer; anchors.verticalCenter: parent.verticalCenter
            Icon { anchors.centerIn: parent; size: 36; name: w.sym; filled: true; color: Md.primaryContainerInk } }
        Num { px: 54; text: w.temp + "°"; anchors.verticalCenter: parent.verticalCenter }
        Column { anchors.verticalCenter: parent.verticalCenter
            Txt { role: "titleMedium"; visible: w.on("place"); text: Weather.where || "Gelsenkirchen" }
            Txt { role: "bodySmall"; color: Md.surfaceVariantInk; visible: w.on("range"); text: "↑" + w.today.max + "°  ↓" + w.today.min + "°" } }
    }
}
