import QtQuick
import qs.widgets

// Welcome, the first start (shell/panels/Welcome.qml), redone. The same four
// things as now – layout, dark theme, size, the shortcuts that matter – but
// it opens with the logo intro: the logo builds itself, the word slides in,
// then the lockup settles into the top and the choices rise under it.
// Any key or click skips to the end. Drawn at 1920 x 1200.
Item {
    id: w
    width: 1920; height: 1200
    property real t: 0                    // seconds into the intro
    readonly property real settle: intro.gentle(Math.max(0, Math.min(1, (t - 4.5) / 1.1)))
    readonly property real rise: intro.out(Math.max(0, Math.min(1, (t - 5.0) / .9)))
    signal skip()
    signal replay()

    // what the user picks here (only in the mock)
    property string style: Proto.style
    property bool dark: Proto.dark
    property string size: "default"

    LogoIntro { id: intro; t: w.t; settle: w.settle; version: Proto.version; codename: Proto.codename }

    // ---- the choices ----
    Rectangle {
        id: card
        width: 1240; height: col.height + 72
        anchors.horizontalCenter: parent.horizontalCenter
        y: 320 + 120 * (1 - w.rise)
        opacity: w.rise
        visible: opacity > 0
        radius: Md.cornerXXL
        color: Md.surfaceContainerLow
        Column {
            id: col
            x: 48; y: 40; width: parent.width - 96
            spacing: 28

            Column {
                spacing: 6
                Txt { role: "headlineLarge"; emphasized: true; text: Proto.t("Willkommen bei Voidline") }
                Txt { role: "bodyLarge"; color: Md.surfaceVariantInk
                    text: Proto.t("Ein Desktop für Hyprland und Niri. Such dir aus, wie er aussehen soll – alles lässt sich später in den Einstellungen ändern.") }
            }

            // layout: the three styles as small desktops
            Row {
                spacing: 16
                Repeater {
                    model: [{ id: "voidline", t: "Voidline", s: Proto.t("Eine Leiste, die in einen Rahmen fließt") },
                            { id: "windows", t: "Windows", s: Proto.t("Taskleiste unten mit deinen Fenstern") },
                            { id: "macos", t: "macOS", s: Proto.t("Schmale Leiste oben, Dock unten") }]
                    Interactive {
                        id: sc
                        required property var modelData
                        readonly property bool on: w.style === modelData.id
                        width: (col.width - 32) / 3; height: pv.height + 92
                        restRadius: Md.cornerXL; pressedRadius: Md.cornerL
                        color: on ? Md.secondaryContainer : Md.surfaceContainer
                        onClicked: w.style = modelData.id
                        Behavior on color { ColorAnimation { duration: Md.short4 } }
                        Rectangle {
                            id: pv
                            x: 12; y: 12; width: parent.width - 24; height: width * 10 / 16
                            radius: Md.cornerL
                            color: Md.surfaceContainerHigh
                            border.width: sc.on ? 3 : 0; border.color: Md.primary
                            layer.enabled: true
                            layer.effect: RoundMask { radius: Md.cornerL }
                            StylePreview { anchors.fill: parent; anchors.margins: sc.on ? 3 : 0; style: sc.modelData.id
                                variant: sc.modelData.id === "windows" ? "taskbar" : sc.modelData.id === "macos" ? "dock" : "normal" }
                        }
                        Blob { visible: sc.on; anchors { right: pv.right; top: pv.top; margins: 10 } size: 36; lobes: 8; fill: Md.primary
                            Icon { anchors.centerIn: parent; name: "check"; size: 20; color: Md.primaryInk } }
                        Column {
                            x: 20; anchors { top: pv.bottom; topMargin: 14 }
                            width: parent.width - 40
                            Txt { role: "titleMedium"; emphasized: sc.on; text: sc.modelData.t; color: sc.on ? Md.secondaryContainerInk : Md.surfaceInk }
                            Txt { width: parent.width; role: "bodyMedium"; text: sc.modelData.s; elide: Text.ElideRight
                                color: sc.on ? Md.secondaryContainerInk : Md.surfaceVariantInk }
                        }
                    }
                }
            }

            // dark theme and size, side by side
            Row {
                spacing: 16
                ListItem {
                    width: (col.width - 16) / 2
                    icon: w.dark ? "dark_mode" : "light_mode"; accent: 1; lobes: 0
                    headline: Proto.t("Dunkles Design"); supporting: w.dark ? Proto.t("An") : Proto.t("Aus")
                    toggle: true; checked: w.dark
                    onClicked: w.dark = !w.dark
                }
                Rectangle {
                    width: (col.width - 16) / 2; height: 72
                    radius: Md.cornerL; color: Md.surfaceContainer
                    Blob { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 40; lobes: 4; fill: Md.accent(2)
                        Icon { anchors.centerIn: parent; name: "format_size"; size: 22; filled: true; color: Md.accentInk(2) } }
                    Txt { x: 72; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: Proto.t("Größe") }
                    Segmented {
                        anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                        options: [{ id: "small", label: Proto.t("Klein") }, { id: "default", label: "Standard" }, { id: "large", label: Proto.t("Groß") }, { id: "huge", label: Proto.t("Riesig") }]
                        value: w.size
                        onPicked: id => w.size = id
                    }
                }
            }

            // the four shortcuts
            Column {
                spacing: 12
                Txt { x: 4; role: "titleSmall"; text: Proto.t("Gut zu wissen"); color: Md.primary }
                Row {
                    spacing: 12
                    Repeater {
                        model: [{ i: "apps", t: Proto.t("Starter"), k: ["Super", Proto.t("Leertaste")], a: 0, l: 5 },
                                { i: "tune", t: Proto.t("Schnelleinstellungen"), k: ["Super", "A"], a: 3, l: 8 },
                                { i: "settings", t: Proto.t("Einstellungen"), k: ["Super", "I"], a: 4, l: 0 },
                                { i: "lock", t: Proto.t("Sperren"), k: ["Super", "L"], a: 5, l: 4 }]
                        Rectangle {
                            id: kc
                            required property var modelData
                            width: (col.width - 36) / 4; height: 132
                            radius: Md.cornerL; color: Md.surfaceContainer
                            Blob { x: 16; y: 16; size: 40; lobes: kc.modelData.l; fill: Md.accent(kc.modelData.a)
                                Icon { anchors.centerIn: parent; name: kc.modelData.i; size: 22; filled: true; color: Md.accentInk(kc.modelData.a) } }
                            Txt { x: 16; y: 66; role: "titleSmall"; text: kc.modelData.t }
                            Row {
                                x: 16; y: 92; spacing: 6
                                Repeater {
                                    model: kc.modelData.k
                                    Rectangle {
                                        required property string modelData
                                        width: Math.max(30, kt.implicitWidth + 16); height: 28; radius: Md.cornerS
                                        color: Md.surfaceContainerHighest
                                        border.width: 1; border.color: Md.outlineVariant
                                        Txt { id: kt; anchors.centerIn: parent; role: "labelMedium"; emphasized: true; text: parent.modelData }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                width: col.width; height: 56
                Button { anchors.verticalCenter: parent.verticalCenter; variant: "text"; icon: "replay"; text: Proto.t("Intro noch mal"); onClicked: w.replay() }
                Button { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: "medium"; icon: "arrow_forward"; text: Proto.t("Los geht's") }
            }
        }
    }

    // while the intro plays: skip
    Button {
        anchors { right: parent.right; bottom: parent.bottom; margins: 40 }
        visible: w.t < 4.4
        opacity: Math.min(1, w.t / .6) * .9
        variant: "tonal"; icon: "skip_next"; text: Proto.t("Überspringen")
        onClicked: w.skip()
    }
}
