import QtQuick
import qs.widgets

// Fenster & Leiste: what was "Interface" (size, bar, clock, workspaces) and
// the window manager's look and motion (gaps, corners, border, blur,
// animations, tiling). A live picture on top answers every slider at once.
// Simulated: nothing is written to the compositor or Config.
Scroller {
    id: page
    maxWidth: 1200
    readonly property bool wide: bodyWidth >= 860
    property real gaps: 0.4
    property real corners: 0.6
    property real border: 0.3
    property bool blur: true
    property bool shadows: true
    property bool dim: false
    property string tiling: "dwindle"
    property string motion: "smooth"
    property string clockAt: "left"
    property string clockLayout: "split"
    property string size: "normal"
    property real barOpacity: 0.85
    readonly property real g: 4 + gaps * 20
    readonly property real r: corners * 24
    readonly property real bw: 1 + border * 4

    Column {
        width: parent.width
        spacing: 32

        // ---- live picture ----
        Rectangle {
            id: pic
            width: parent.width
            height: page.wide ? 340 : 260
            radius: Md.cornerXXL
            color: Md.surfaceContainerHigh
            layer.enabled: true
            layer.effect: RoundMask { radius: pic.radius }
            Image { anchors.fill: parent; source: Proto.wallpaper ? "file://" + Proto.wallpaper : ""; fillMode: Image.PreserveAspectCrop; sourceSize.width: 1400; asynchronous: true }
            // bar
            Rectangle {
                id: barR
                width: parent.width; height: page.size === "small" ? 26 : page.size === "big" ? 38 : 32
                color: Md.alpha(Md.surface, page.barOpacity)
                Behavior on height { NumberAnimation { duration: Md.medium2 } }
                Row {
                    x: page.clockAt === "left" ? 14 : page.clockAt === "center" ? (parent.width - width) / 2 : parent.width - width - 14
                    anchors.verticalCenter: parent.verticalCenter; spacing: 6
                    Behavior on x { NumberAnimation { duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasized } }
                    Txt { role: "labelLarge"; emphasized: true; text: "18:42"; color: Md.surfaceInk }
                    Txt { visible: page.clockLayout !== "inline"; role: "labelLarge"; text: "|"; color: Md.outline }
                    Txt { role: "labelMedium"; text: "Do 17.12."; color: Md.surfaceVariantInk }
                }
                Row {
                    visible: page.clockAt !== "center"
                    anchors.centerIn: parent; spacing: 5
                    Repeater { model: 5; Rectangle { required property int index; width: index === 1 ? 18 : 7; height: 7; radius: 3.5; color: index === 1 ? Md.primary : Md.outline } }
                }
            }
            // windows, laid out by the chosen tiling
            Item {
                id: area
                x: page.g; y: barR.height + page.g
                width: parent.width - 2 * page.g; height: parent.height - barR.height - 2 * page.g
                readonly property var rects: page.tiling === "master"
                    ? [[0, 0, 0.6, 1], [0.6, 0, 0.4, 0.5], [0.6, 0.5, 0.4, 0.5]]
                    : page.tiling === "scroll"
                    ? [[-0.25, 0, 0.5, 1], [0.25, 0, 0.5, 1], [0.75, 0, 0.5, 1]]
                    : [[0, 0, 0.5, 1], [0.5, 0, 0.5, 0.5], [0.5, 0.5, 0.5, 0.5]]
                Repeater {
                    model: 3
                    Rectangle {
                        required property int index
                        readonly property var q: area.rects[index]
                        readonly property bool focused: index === 1
                        x: q[0] * area.width + (q[0] > 0 ? page.g / 2 : 0)
                        y: q[1] * area.height + (q[1] > 0 ? page.g / 2 : 0)
                        width: q[2] * area.width - (q[0] > 0 ? page.g / 2 : 0) - (q[0] + q[2] < 1 ? page.g / 2 : 0)
                        height: q[3] * area.height - (q[1] > 0 ? page.g / 2 : 0) - (q[1] + q[3] < 1 ? page.g / 2 : 0)
                        radius: page.r
                        color: Md.alpha(Md.surfaceContainer, page.blur ? 0.82 : 0.97)
                        opacity: page.dim && !focused ? 0.7 : 1
                        border.width: page.bw
                        border.color: focused ? Md.primary : Md.outlineVariant
                        Behavior on x { NumberAnimation { duration: page.motion === "off" ? 0 : Md.long2; easing.type: page.motion === "bouncy" ? Easing.OutBack : Easing.OutCubic } }
                        Behavior on width { NumberAnimation { duration: page.motion === "off" ? 0 : Md.long2; easing.type: page.motion === "bouncy" ? Easing.OutBack : Easing.OutCubic } }
                        Behavior on height { NumberAnimation { duration: page.motion === "off" ? 0 : Md.long2; easing.type: Easing.OutCubic } }
                        Rectangle {   // shadow hint
                            visible: page.shadows; z: -1
                            anchors.fill: parent; anchors.margins: -2; anchors.topMargin: 4
                            radius: parent.radius + 2; color: Md.alpha("#000000", 0.25)
                        }
                        Row { x: 12; y: 10; spacing: 5
                            Repeater { model: 3; Rectangle { width: 8; height: 8; radius: 4; color: Md.outline } } }
                        Column {
                            x: 12; y: 30; spacing: 6
                            Repeater { model: 3; Rectangle { required property int index; width: [90, 140, 70][index]; height: 7; radius: 3.5; color: Md.surfaceContainerHighest } }
                        }
                    }
                }
            }
        }

        Grid {
            id: grid
            width: parent.width
            columns: page.wide ? 2 : 1
            columnSpacing: 24; rowSpacing: 32
            readonly property real colW: page.wide ? (width - columnSpacing) / 2 : width

            // ---- windows ----
            Column {
                width: grid.colW
                spacing: 12
                Section { title: "Fenster" }
                Segmented { width: parent.width; fill: true; value: page.tiling; onPicked: id => page.tiling = id
                    options: [{ id: "dwindle", label: "Teilen", icon: "splitscreen_right" }, { id: "master", label: "Haupt + Stapel", icon: "view_quilt" }, { id: "scroll", label: "Scrollen", icon: "view_column" }] }
                Rectangle {
                    width: parent.width; height: sl.height + 32
                    radius: Md.cornerXL; color: Md.surfaceContainer
                    Column {
                        id: sl
                        x: 20; y: 16; width: parent.width - 40
                        spacing: 10
                        Repeater {
                            model: [
                                { l: "Abstand", k: "gaps", f: v => Math.round(4 + v * 20) + " px" },
                                { l: "Ecken", k: "corners", f: v => Math.round(v * 24) + " px" },
                                { l: "Rahmen", k: "border", f: v => Math.round(1 + v * 4) + " px" }
                            ]
                            Row {
                                required property var modelData
                                spacing: 12
                                Txt { width: 72; role: "labelLarge"; text: modelData.l; anchors.verticalCenter: parent.verticalCenter }
                                Slider { width: sl.width - 84; trackHeight: 28; value: page[modelData.k]; labelOf: modelData.f; onMoved: v => page[modelData.k] = v }
                            }
                        }
                    }
                }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "blur_on"; accent: 0; lobes: 8; headline: "Unschärfe hinter Fenstern"; toggle: true; checked: page.blur; onClicked: page.blur = !page.blur }
                    ListItem { icon: "shadow"; accent: 2; lobes: 5; headline: "Schatten"; toggle: true; checked: page.shadows; onClicked: page.shadows = !page.shadows }
                    ListItem { icon: "brightness_6"; accent: 4; lobes: 4; headline: "Inaktive Fenster abdunkeln"; toggle: true; checked: page.dim; onClicked: page.dim = !page.dim }
                    ListItem { icon: "mouse"; accent: 1; lobes: 9; headline: "Fokus folgt dem Zeiger"; supporting: "Das Fenster unter der Maus bekommt die Tastatur"; toggle: true; checked: false }
                }
            }

            // ---- bar & motion ----
            Column {
                width: grid.colW
                spacing: 12
                Section { title: "Leiste" }
                ListGroup {
                    width: parent.width
                    ListItem { icon: "schedule"; accent: 3; lobes: 8; headline: "Uhr"
                        trailing: Component { Segmented { value: page.clockAt; onPicked: id => page.clockAt = id
                            options: [{ id: "left", label: "Links" }, { id: "center", label: "Mitte" }, { id: "right", label: "Rechts" }] } } }
                    ListItem { icon: "view_agenda"; accent: 5; lobes: 5; headline: "Uhr-Aufbau"
                        trailing: Component { Segmented { value: page.clockLayout; onPicked: id => page.clockLayout = id
                            options: [{ id: "inline", label: "Zeile" }, { id: "split", label: "Geteilt" }] } } }
                    ListItem { icon: "opacity"; accent: 0; lobes: 4; headline: "Deckkraft der Leiste"; value: Math.round(page.barOpacity * 100) + " %"
                        onClicked: page.barOpacity = page.barOpacity > 0.6 ? 0.5 : 0.85 }
                    ListItem { icon: "notifications"; accent: 2; lobes: 9; headline: "Glocke für Benachrichtigungen"; toggle: true; checked: true }
                }
                Section { title: "Größe und Bewegung" }
                Segmented { width: parent.width; fill: true; value: page.size; onPicked: id => page.size = id
                    options: [{ id: "small", label: "Klein" }, { id: "normal", label: "Normal" }, { id: "big", label: "Groß" }] }
                Segmented { width: parent.width; fill: true; value: page.motion; onPicked: id => { page.motion = id; page.tiling = page.tiling === "dwindle" ? "master" : "dwindle" }
                    options: [{ id: "off", label: "Keine", icon: "motion_photos_off" }, { id: "smooth", label: "Sanft", icon: "waves" }, { id: "bouncy", label: "Verspielt", icon: "sports_basketball" }] }
                Txt { x: 16; width: parent.width - 32; wrapMode: Text.WordWrap; role: "bodySmall"; color: Md.surfaceVariantInk
                    text: "Eine Bewegung wählen spielt sie oben im Bild ab. Deine eigene hyprland.lua bleibt bestimmend, wenn du sie Voidline nicht überlässt." }
            }
        }
    }
}
