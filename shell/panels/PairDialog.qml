import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Bluetooth pairing questions: compare a number, type a code, or allow a
// device to connect. Bt (services) talks to the system; this only shows it.
Scope {
    id: root

    readonly property var ask: Bt.ask
    readonly property string kind: ask ? ask.kind : ""
    readonly property bool typing: kind === "pin" || kind === "passkey"
    readonly property string who: Bt.asking ? Bt.asking.name : Lang.t("this device")

    LazyLoader {
        active: !!root.ask

        PanelWindow {
            id: win
            anchors { top: true; bottom: true; left: true; right: true }
            exclusiveZone: Shell.coverZone
            color: M3.Md.alpha(M3.Md.scrim, 0.5)
            WlrLayershell.namespace: "voidline-pair"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

            function yes() {
                if (root.kind === "show") return
                if (root.typing) { if (code.text.trim().length > 0) Bt.answer(code.text.trim()) }
                else Bt.answer("yes")
            }

            MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

            SysDialog {
                anchors.centerIn: parent
                width: Math.min(540, parent.width - 32)
                icon: "bluetooth"; lobes: 5
                fill: M3.Md.tertiaryContainer; ink: M3.Md.tertiaryContainerInk
                focus: true
                Keys.onEscapePressed: Bt.refuse()
                Keys.onReturnPressed: win.yes()
                Keys.onEnterPressed: win.yes()
                Component.onCompleted: if (!root.typing) forceActiveFocus()
                title: root.kind === "service" ? Lang.t("Allow a device")
                    : root.kind === "show" ? Lang.t("Type this on the device")
                    : root.typing ? Lang.t("Code for the device") : Lang.t("Pair a device")
                text: root.kind === "confirm" ? Lang.t("Does the device show the same number?")
                    : root.kind === "show" ? Lang.t("Type the number on the device, then press Enter there.")
                    : root.typing ? Lang.t("The code is shown on the device or printed in its manual. Often it is 0000 or 1234.")
                    : root.kind === "service" ? Lang.t("It is asking to use this computer.") : Lang.t("The device is asking to pair with this computer.")

                // the number to compare or to type on the device
                Rectangle {
                    visible: root.kind === "confirm" || root.kind === "show"
                    width: parent.width; height: 120; radius: 32
                    color: M3.Md.surfaceContainerHighest
                    M3.Txt {
                        anchors.centerIn: parent
                        font.pixelSize: 64; font.weight: Font.Bold; font.letterSpacing: 6
                        // "482913" reads as "482 913"
                        text: { const c = root.ask ? String(root.ask.code) : ""; return /^\d{6}$/.test(c) ? c.slice(0, 3) + " " + c.slice(3) : c }
                    }
                }

                // a code to type here
                Rectangle {
                    visible: root.typing
                    width: parent.width; height: 64; radius: 16
                    color: "transparent"
                    border.width: 2; border.color: M3.Md.primary
                    Rectangle {
                        x: 14; y: -10; width: cl.implicitWidth + 10; height: 20; color: M3.Md.surfaceContainerHigh
                        M3.Txt { id: cl; anchors.centerIn: parent; role: "labelMedium"; color: M3.Md.primary; text: Lang.t("Code") }
                    }
                    TextInput {
                        id: code
                        anchors.fill: parent
                        anchors.leftMargin: 20; anchors.rightMargin: 20
                        verticalAlignment: TextInput.AlignVCenter
                        horizontalAlignment: TextInput.AlignHCenter
                        // A passkey is digits only; a PIN may hold letters.
                        inputMethodHints: root.kind === "passkey" ? Qt.ImhDigitsOnly : Qt.ImhNone
                        validator: RegularExpressionValidator { regularExpression: root.kind === "passkey" ? /[0-9]{0,6}/ : /[\x20-\x7e]{0,16}/ }
                        color: M3.Md.surfaceInk
                        selectionColor: M3.Md.primaryContainer
                        font.family: M3.Md.font
                        font.features: ({ "liga": 0, "clig": 0 })
                        font.pixelSize: 28
                        font.letterSpacing: 4
                        clip: true
                        Component.onCompleted: if (root.typing) forceActiveFocus()
                        Keys.onReturnPressed: win.yes()
                        Keys.onEnterPressed: win.yes()
                        Keys.onEscapePressed: Bt.refuse()
                    }
                }

                // which device asks
                Rectangle {
                    width: parent.width; height: 64; radius: 20
                    color: M3.Md.surfaceContainer
                    Row {
                        x: 14; anchors.verticalCenter: parent.verticalCenter; spacing: 12
                        width: parent.width - 28
                        M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: Bt.asking ? Bt.glyph(Bt.asking) : "bluetooth"; size: 28; color: M3.Md.tertiary }
                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 40
                            M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleMedium"; text: root.who }
                            M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk
                                text: root.kind === "service" ? Lang.t("Wants to connect") : Lang.t("Wants to pair") }
                        }
                    }
                }

                Row {
                    anchors.right: parent.right
                    spacing: 8
                    M3.Button { variant: "text"; size: "medium"
                        text: root.kind === "confirm" ? Lang.t("Doesn't match") : Lang.t("Cancel"); onClicked: Bt.refuse() }
                    M3.Button { visible: root.kind !== "show"; variant: "filled"; size: "medium"
                        text: root.kind === "service" ? Lang.t("Allow") : Lang.t("Pair"); onClicked: win.yes() }
                }
            }
        }
    }
}
