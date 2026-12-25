import QtQuick
import qs.widgets

// Barrierefreiheit. Grouped by need: Sehen, Hören, Bedienen, each a large
// tile that says how many aids are on. Text size has a live sample; colour
// filters show their effect on a strip of colours. Simulated; helpers that
// are missing say which package they need.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property real text: 0.33
    property bool contrast: false
    property bool calm: false
    property bool magnifier: false
    property string filter: "none"
    property bool longer: false
    property bool osk: false
    readonly property int seeOn: (text > 0.4 ? 1 : 0) + (contrast ? 1 : 0) + (magnifier ? 1 : 0) + (filter !== "none" ? 1 : 0)
    readonly property real textScale: 0.85 + text * 0.75

    Column {
        width: parent.width
        spacing: 32

        Grid {
            id: needs
            width: parent.width
            columns: page.wide ? 3 : 1
            spacing: 12
            Repeater {
                model: [
                    { t: "Sehen", i: "visibility", n: page.seeOn, v: "primary" },
                    { t: "Hören", i: "hearing", n: page.longer ? 1 : 0, v: "secondary" },
                    { t: "Bedienen", i: "touch_app", n: (page.calm ? 1 : 0) + (page.osk ? 1 : 0), v: "tertiary" }
                ]
                Card {
                    id: nc
                    required property var modelData
                    required property int index
                    width: (needs.width - needs.spacing * (needs.columns - 1)) / needs.columns
                    height: 148
                    variant: modelData.v
                    radius: index === 0 ? Md.cornerXXL : Md.cornerXL
                    Blob { x: 20; y: 20; size: 52; lobes: [9, 5, 8][nc.index]; fill: Md.alpha(nc.ink, 0.15)
                        Icon { anchors.centerIn: parent; size: 26; name: nc.modelData.i; filled: true; color: nc.ink } }
                    Column {
                        x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 18
                        Txt { role: "headlineSmall"; emphasized: true; text: nc.modelData.t; color: nc.ink }
                        Txt { role: "bodyMedium"; text: nc.modelData.n === 0 ? "Nichts an" : nc.modelData.n === 1 ? "1 Hilfe an" : nc.modelData.n + " Hilfen an"; color: nc.ink; opacity: 0.85 }
                    }
                }
            }
        }

        Grid {
            id: g
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 32
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            Column {
                width: g.colW
                spacing: 8
                Section { title: "Sehen" }
                Rectangle {
                    width: parent.width; height: sample.height + 108
                    radius: Md.cornerXL; color: Md.surfaceContainer
                    Txt {
                        id: sample
                        x: 20; y: 18; width: parent.width - 40
                        wrapMode: Text.WordWrap
                        font.pixelSize: 16 * page.textScale
                        text: "So groß ist Text in der Leiste, in Menüs und hier in den Einstellungen."
                        color: page.contrast ? "#FFFFFF" : Md.surfaceInk
                    }
                    Slider { x: 20; y: sample.height + 36; width: parent.width - 40; trackHeight: 32; stops: 4; step: 1 / 3; value: page.text
                        labelOf: v => ["Normal", "Größer", "Groß", "Am größten"][Math.round(v * 3)]; onMoved: v => page.text = v }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "contrast"; accent: 0; lobes: 8; headline: "Hoher Kontrast"; toggle: true; checked: page.contrast; onClicked: page.contrast = !page.contrast }
                    ListItem { icon: "zoom_in"; accent: 2; lobes: 5; headline: "Lupe"; supporting: "Super + Plus vergrößert um den Zeiger"; toggle: true; checked: page.magnifier; onClicked: page.magnifier = !page.magnifier }
                    ListItem { icon: "record_voice_over"; accent: 4; lobes: 4; headline: "Bildschirmleser"; supporting: "Braucht das Paket „orca“"; trailing: Component { Button { variant: "tonal"; text: "Installieren" } } }
                }
                Section { title: "Farbfilter" }
                Rectangle {
                    width: parent.width; height: 132
                    radius: Md.cornerXL; color: Md.surfaceContainer
                    // a strip of colours as the filter would show them
                    Row {
                        x: 20; y: 18
                        spacing: 4
                        Repeater {
                            model: ["#E53935", "#FB8C00", "#FDD835", "#43A047", "#1E88E5", "#8E24AA"]
                            Rectangle {
                                required property string modelData
                                readonly property color c: Qt.color(modelData)
                                readonly property real grey: 0.3 * c.r + 0.59 * c.g + 0.11 * c.b
                                width: (g.colW - 40 - 20) / 6; height: 32; radius: 8
                                color: page.filter === "grey" ? Qt.rgba(grey, grey, grey, 1)
                                     : page.filter === "invert" ? Qt.rgba(1 - c.r, 1 - c.g, 1 - c.b, 1)
                                     : page.filter === "deut" ? Qt.rgba((c.r + c.g) / 2, (c.r + c.g) / 2, c.b, 1) : c
                                Behavior on color { ColorAnimation { duration: Md.medium2 } }
                            }
                        }
                    }
                    Segmented { x: 20; y: 72; width: parent.width - 40; fill: true; value: page.filter; onPicked: id => page.filter = id
                        options: [{ id: "none", label: "Aus" }, { id: "deut", label: "Rot-Grün" }, { id: "grey", label: "Grau" }, { id: "invert", label: "Umkehren" }] }
                }
            }

            Column {
                width: g.colW
                spacing: 8
                Section { title: "Hören" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "timer"; accent: 1; lobes: 9; headline: "Benachrichtigungen länger zeigen"; supporting: "15 Sekunden statt 5"; toggle: true; checked: page.longer; onClicked: page.longer = !page.longer }
                    ListItem { icon: "graphic_eq"; accent: 3; lobes: 5; headline: "Mono-Ton"; supporting: "Beide Ohren hören alles"; toggle: true; checked: false }
                    ListItem { icon: "flash_on"; accent: 5; lobes: 8; headline: "Bildschirm blinkt bei Signaltönen"; toggle: true; checked: false }
                }
                Section { title: "Bedienen" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "animation"; accent: 2; lobes: 4; headline: "Ruhige Fenster"; supporting: "Keine Animationen, kein Wackeln"; toggle: true; checked: page.calm; onClicked: page.calm = !page.calm }
                    ListItem { icon: "keyboard"; accent: 0; lobes: 9; headline: "Bildschirmtastatur"; supporting: "Braucht das Paket „wtype“"; toggle: true; checked: page.osk; onClicked: page.osk = !page.osk }
                    ListItem { icon: "arrow_selector_tool"; accent: 4; lobes: 8; headline: "Großer Mauszeiger"; value: "Normal"; chevron: true }
                    ListItem { icon: "tablet"; accent: 1; lobes: 5; headline: "Tablet-Modus"; supporting: "Größere Ziele zum Tippen"; toggle: true; checked: false }
                }
            }
        }
    }
}
