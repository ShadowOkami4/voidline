import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Welcome, the first start, as the prototype draws it (WelcomeMock): it
// opens with the logo intro – the logo builds itself, the word slides in –
// then the lockup settles into the top and the choices rise under it:
// layout, dark theme, size, and the four shortcuts that matter. Any key or
// click skips the intro. Everything can be changed later in Settings.
PanelWindow {
    id: window

    screen: Shell.mainScreen
    anchors { top: true; bottom: true; left: true; right: true }
    // Over the bar too (-1 is cut to 0 at an interface scale below 1).
    exclusiveZone: Shell.coverZone
    color: "transparent"
    WlrLayershell.namespace: "voidline-welcome"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand

    // Seconds into the intro; the choices are there from 5.9 on.
    property real t: 0
    readonly property real end: 6
    readonly property real settle: intro.gentle(Math.max(0, Math.min(1, (t - 4.5) / 1.1)))
    readonly property real rise: intro.out(Math.max(0, Math.min(1, (t - 5.0) / 0.9)))
    NumberAnimation on t { id: play; from: 0; to: window.end; duration: window.end * 1000; running: true }
    Component.onCompleted: if (Motion.scale === 0) skip()
    function skip() { play.stop(); t = end }
    function replay() { play.restart() }
    function done() { Config.welcomed = true; Shell.welcomeAgain = false }

    // The same picture at any screen size: drawn at 1920 × 1200, scaled to cover.
    readonly property real k: Math.max(width / 1920, height / 1200)
    property bool leaving: false
    Item {
        id: stage
        anchors.fill: parent
        focus: true
        Keys.onPressed: event => {
            if (window.t < window.end) { window.skip(); event.accepted = true }
            else if (event.key === Qt.Key_Escape) { window.done(); event.accepted = true }
        }
        opacity: window.leaving ? 0 : 1

        Rectangle { anchors.fill: parent; color: intro.voidColour }
        LogoIntro {
            id: intro
            anchors.centerIn: parent
            scale: window.k
            t: window.t
            settle: window.settle
        }
        // While the intro plays a click anywhere skips it.
        MouseArea { anchors.fill: parent; enabled: window.t < window.end; onClicked: window.skip() }

        // ---- the choices ----
        Rectangle {
            id: card
            width: Math.min(1240, parent.width - 80)
            height: col.height + 72
            anchors.horizontalCenter: parent.horizontalCenter
            // where it rests; on a small screen it shrinks to fit under the logo
            readonly property real rest: Math.max(Math.min(200, parent.height * 0.2), Math.min(320 * window.k, parent.height - height - 40))
            y: rest + 120 * (1 - window.rise)
            scale: Math.min(1, (parent.height - rest - 24) / height, (parent.width - 40) / width)
            transformOrigin: Item.Top
            opacity: window.rise
            visible: opacity > 0
            radius: M3.Md.cornerXXL
            color: M3.Md.surfaceContainerLow
            Column {
                id: col
                x: 48; y: 40; width: parent.width - 96
                spacing: 28

                Column {
                    width: parent.width
                    spacing: 6
                    M3.Txt { role: "headlineLarge"; emphasized: true; text: Lang.t("Welcome to Voidline") }
                    M3.Txt { width: parent.width; wrapMode: Text.Wrap; role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                        text: Lang.t("A desktop for Hyprland and Niri. Choose how it should look – everything can be changed later in Settings.") }
                }

                // layout: the three styles as small desktops
                Row {
                    spacing: 16
                    Repeater {
                        model: [{ id: "voidline", t: "Voidline", s: Lang.t("A bar that flows into a frame") },
                                { id: "windows", t: "Windows", s: Lang.t("Taskbar at the bottom with your windows") },
                                { id: "macos", t: "macOS", s: Lang.t("Slim bar on top, dock at the bottom") }]
                        M3.Interactive {
                            id: sc
                            required property var modelData
                            readonly property bool on: Config.style === modelData.id
                            width: (col.width - 32) / 3; height: pv.height + 92
                            restRadius: M3.Md.cornerXL; pressedRadius: M3.Md.cornerL
                            color: on ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                            onClicked: Config.style = modelData.id
                            Behavior on color { ColorAnimation { duration: Motion.effectsFast } }
                            Rectangle {
                                id: pv
                                x: 12; y: 12; width: parent.width - 24; height: width * 10 / 16
                                radius: M3.Md.cornerL
                                color: M3.Md.primary
                                ClippingRectangle {
                                    anchors.fill: parent
                                    anchors.margins: sc.on ? 3 : 0
                                    radius: M3.Md.cornerL - anchors.margins
                                    color: M3.Md.surfaceContainerHigh
                                    StyleMini { anchors.fill: parent; kind: sc.modelData.id }
                                }
                            }
                            Blob {
                                visible: sc.on
                                anchors { right: pv.right; top: pv.top; margins: 10 }
                                size: 36; lobes: 8; fill: M3.Md.primary
                                M3.Icon { anchors.centerIn: parent; name: "check"; size: 20; color: M3.Md.primaryInk }
                            }
                            Column {
                                x: 20; anchors { top: pv.bottom; topMargin: 14 }
                                width: parent.width - 40
                                M3.Txt { role: "titleMedium"; emphasized: sc.on; text: sc.modelData.t; color: sc.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk }
                                M3.Txt { width: parent.width; role: "bodyMedium"; text: sc.modelData.s; elide: Text.ElideRight
                                    color: sc.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                            }
                        }
                    }
                }

                // dark theme and size, side by side
                Row {
                    spacing: 16
                    M3.Interactive {
                        width: (col.width - 16) / 2; height: 72
                        restRadius: M3.Md.cornerL; pressedRadius: M3.Md.cornerM
                        color: M3.Md.surfaceContainer
                        onClicked: Config.dark = !Config.dark
                        Rectangle {
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            width: 40; height: 40; radius: 20
                            color: M3.Md.accent(1)
                            M3.Icon { anchors.centerIn: parent; name: Config.dark ? "dark_mode" : "light_mode"; size: 22; filled: true; color: M3.Md.accentInk(1) }
                        }
                        Column {
                            x: 72; anchors.verticalCenter: parent.verticalCenter
                            M3.Txt { role: "bodyLarge"; text: Lang.t("Dark theme") }
                            M3.Txt { role: "bodyMedium"; color: M3.Md.surfaceVariantInk; text: Config.dark ? Lang.t("On") : Lang.t("Off") }
                        }
                        M3.Switch {
                            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            checked: Config.dark
                            interactive: false
                        }
                    }
                    Rectangle {
                        width: (col.width - 16) / 2; height: 72
                        radius: M3.Md.cornerL; color: M3.Md.surfaceContainer
                        Blob { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 40; lobes: 4; fill: M3.Md.accent(2)
                            M3.Icon { anchors.centerIn: parent; name: "format_size"; size: 22; filled: true; color: M3.Md.accentInk(2) } }
                        M3.Txt { x: 72; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: Lang.t("Size") }
                        M3.Segmented {
                            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                            // The shell restarts briefly when this changes.
                            options: [{ id: "0.65", label: Lang.t("Small") }, { id: "0.75", label: Lang.t("Default") }, { id: "0.9", label: Lang.t("Large") }, { id: "1", label: Lang.t("Huge") }]
                            value: String(Config.uiScale)
                            onPicked: id => Config.uiScale = Number(id)
                        }
                    }
                }

                // the four shortcuts
                Column {
                    spacing: 12
                    M3.Txt { x: 4; role: "titleSmall"; text: Lang.t("Good to know"); color: M3.Md.primary }
                    Row {
                        spacing: 12
                        Repeater {
                            model: [{ id: "launcher", t: Lang.t("Launcher"), a: 0, l: 5 },
                                    { id: "quick", t: Lang.t("Quick settings"), a: 3, l: 8 },
                                    { id: "settings", t: Lang.t("Settings"), a: 4, l: 0 },
                                    { id: "lock", t: Lang.t("Lock"), a: 5, l: 4 }]
                            Rectangle {
                                id: kc
                                required property var modelData
                                readonly property var action: Keybinds.actions.find(a => a.id === modelData.id) || {}
                                width: (col.width - 36) / 4; height: 132
                                radius: M3.Md.cornerL; color: M3.Md.surfaceContainer
                                Blob { x: 16; y: 16; size: 40; lobes: kc.modelData.l; fill: M3.Md.accent(kc.modelData.a)
                                    M3.Icon { anchors.centerIn: parent; name: kc.action.icon || ""; size: 22; filled: true; color: M3.Md.accentInk(kc.modelData.a) } }
                                M3.Txt { x: 16; y: 66; role: "titleSmall"; text: kc.modelData.t }
                                Row {
                                    x: 16; y: 92; spacing: 6
                                    Repeater {
                                        model: Keybinds.parts(Keybinds.combo(kc.modelData.id))
                                        Rectangle {
                                            required property string modelData
                                            width: Math.max(30, kt.implicitWidth + 16); height: 28; radius: M3.Md.cornerS
                                            color: M3.Md.surfaceContainerHighest
                                            border.width: 1; border.color: M3.Md.outlineVariant
                                            M3.Txt { id: kt; anchors.centerIn: parent; role: "labelMedium"; emphasized: true; text: parent.modelData }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Item {
                    width: col.width; height: 56
                    M3.Button { anchors.verticalCenter: parent.verticalCenter; variant: "text"; icon: "replay"; text: Lang.t("Play the intro again"); onClicked: window.replay() }
                    M3.Button { anchors { right: parent.right; verticalCenter: parent.verticalCenter } size: "medium"; icon: "arrow_forward"; text: Lang.t("Let's go")
                        onClicked: window.done() }
                }
            }
        }

        // while the intro plays: skip
        M3.Button {
            anchors { right: parent.right; bottom: parent.bottom; margins: 40 }
            visible: window.t < 4.4
            opacity: Math.min(1, window.t / 0.6) * 0.9
            variant: "tonal"; icon: "skip_next"; text: Lang.t("Skip")
            onClicked: window.skip()
        }
    }
}
