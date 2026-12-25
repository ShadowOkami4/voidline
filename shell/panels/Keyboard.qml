import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// On-screen keyboard, as the prototype draws it (KeysMock): a whole
// keyboard at the bottom edge with large rounded keys, in the layout in use
// (German QWERTZ or US QWERTY), with Shift and AltGr levels. It never takes
// the keyboard focus, and windows make room above it. Characters are typed
// through Access (wtype), so what is typed does not depend on the layout.
Scope {
    id: root

    // A key: [normal, shift, altgr] or { k: name, w: width in key units, f: "f" | "p" | "s" }
    readonly property bool german: KeyLayout.code === "de" || (KeyLayout.code === "" && Lang.code === "de")
    readonly property var rows: german ? [
        [["^", "°", "′"], ["1", "!", "¹"], ["2", "\"", "²"], ["3", "§", "³"], ["4", "$", "¼"], ["5", "%", "½"], ["6", "&", "¬"], ["7", "/", "{"], ["8", "(", "["], ["9", ")", "]"], ["0", "=", "}"], ["ß", "?", "\\"], ["´", "`", "¸"], { k: "BackSpace", w: 1.6, f: "f", icon: "backspace" }],
        [{ k: "Tab", w: 1.6, f: "f", icon: "keyboard_tab" }, ["q", "Q", "@"], ["w", "W", "ſ"], ["e", "E", "€"], ["r", "R", "¶"], ["t", "T", "ŧ"], ["z", "Z", "←"], ["u", "U", "↓"], ["i", "I", "→"], ["o", "O", "ø"], ["p", "P", "þ"], ["ü", "Ü", "¨"], ["+", "*", "~"], { k: "Return", w: 1, f: "p", icon: "keyboard_return" }],
        [{ k: "caps", w: 1.9, f: "f", icon: "keyboard_capslock" }, ["a", "A", "æ"], ["s", "S", "ſ"], ["d", "D", "ð"], ["f", "F", "đ"], ["g", "G", "ŋ"], ["h", "H", "ħ"], ["j", "J", ""], ["k", "K", "ĸ"], ["l", "L", "ł"], ["ö", "Ö", "˝"], ["ä", "Ä", "^"], { c: ["#", "'", "’"], w: 1.7 }],
        [{ k: "shift", w: 1.4, f: "f", icon: "shift" }, ["<", ">", "|"], ["y", "Y", "»"], ["x", "X", "«"], ["c", "C", "¢"], ["v", "V", "„"], ["b", "B", "“"], ["n", "N", "”"], ["m", "M", "µ"], [",", ";", "·"], [".", ":", "…"], ["-", "_", "–"], { k: "shift", w: 2.2, f: "f", icon: "shift" }],
        [{ k: "ctrl", w: 1.4, f: "f", label: Lang.t("Ctrl") }, { k: "emoji", w: 1.2, f: "f", icon: "mood" }, { k: "alt", w: 1.2, f: "f", label: "Alt" }, { k: "space", w: 6.4, f: "s" }, { k: "altgr", w: 1.2, f: "f", label: "AltGr" }, { k: "Left", w: 1, f: "f", icon: "chevron_left" }, { k: "Right", w: 1, f: "f", icon: "chevron_right" }, { k: "hide", w: 1.2, f: "f", icon: "keyboard_hide" }]
    ] : [
        [["`", "~"], ["1", "!"], ["2", "@"], ["3", "#"], ["4", "$"], ["5", "%"], ["6", "^"], ["7", "&"], ["8", "*"], ["9", "("], ["0", ")"], ["-", "_"], ["=", "+"], { k: "BackSpace", w: 1.6, f: "f", icon: "backspace" }],
        [{ k: "Tab", w: 1.6, f: "f", icon: "keyboard_tab" }, ["q", "Q"], ["w", "W"], ["e", "E", "€"], ["r", "R"], ["t", "T"], ["y", "Y"], ["u", "U"], ["i", "I"], ["o", "O"], ["p", "P"], ["[", "{"], ["]", "}"], { c: ["\\", "|"], w: 1 }],
        [{ k: "caps", w: 1.9, f: "f", icon: "keyboard_capslock" }, ["a", "A"], ["s", "S"], ["d", "D"], ["f", "F"], ["g", "G"], ["h", "H"], ["j", "J"], ["k", "K"], ["l", "L"], [";", ":"], ["'", "\""], { k: "Return", w: 1.7, f: "p", icon: "keyboard_return" }],
        [{ k: "shift", w: 2.4, f: "f", icon: "shift" }, ["z", "Z"], ["x", "X"], ["c", "C"], ["v", "V"], ["b", "B"], ["n", "N"], ["m", "M"], [",", "<"], [".", ">"], ["/", "?"], { k: "shift", w: 2.6, f: "f", icon: "shift" }],
        [{ k: "ctrl", w: 1.4, f: "f", label: Lang.t("Ctrl") }, { k: "emoji", w: 1.2, f: "f", icon: "mood" }, { k: "alt", w: 1.2, f: "f", label: "Alt" }, { k: "space", w: 6.4, f: "s" }, { k: "Esc", w: 1.2, f: "f", label: "Esc" }, { k: "Left", w: 1, f: "f", icon: "chevron_left" }, { k: "Right", w: 1, f: "f", icon: "chevron_right" }, { k: "hide", w: 1.2, f: "f", icon: "keyboard_hide" }]
    ]

    LazyLoader {
        active: Config.onScreenKeyboard

        PanelWindow {
            id: win
            anchors { left: true; right: true; bottom: true }
            implicitHeight: board.height + 56
            exclusiveZone: implicitHeight
            color: "transparent"
            WlrLayershell.namespace: "voidline-keyboard"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

            property bool shift: false
            property bool lock: false           // shift twice, or caps lock
            property bool ctrl: false
            property bool alt: false
            property bool altgr: false
            readonly property real gap: 10
            readonly property real unit: Math.min(110, (Math.min(width, 1800) - 80 - 13 * gap) / 14.6)

            function mods() {
                const m = []
                if (ctrl) m.push("ctrl")
                if (alt) m.push("alt")
                return m
            }
            function used() { ctrl = false; alt = false; altgr = false; shift = false }
            // The character a key gives on the level in use.
            function charOf(c) {
                if (altgr && c.length > 2 && c[2]) return c[2]
                // caps lock only turns letters
                const letter = !!c[1] && c[1] !== c[0] && c[1] === c[0].toUpperCase()
                const upper = letter ? shift !== lock : shift
                return upper && c[1] ? c[1] : c[0]
            }
            function press(c) {
                const ch = charOf(c)
                if (ch.length === 0) return
                Access.type(ch, mods())
                used()
            }
            function named(name) { Access.key(name, mods().concat(shift ? ["shift"] : [])); used() }
            function special(k) {
                // once: the next key; twice: caps lock; again: off
                if (k === "shift") { if (lock) { lock = false; shift = false } else if (shift) { lock = true; shift = false } else shift = true }
                else if (k === "caps") { lock = !lock; shift = false }
                else if (k === "ctrl") ctrl = !ctrl
                else if (k === "alt") alt = !alt
                else if (k === "altgr") altgr = !altgr
                else if (k === "space") { Access.type(" ", mods()); used() }
                else if (k === "emoji") Shell.toggle("emoji")
                else if (k === "hide") Config.onScreenKeyboard = false
                else if (k === "Esc") named("Escape")
                else named(k)
            }

            Rectangle {
                id: sheet
                anchors.fill: parent
                anchors.bottomMargin: -44
                radius: 44
                color: M3.Md.surfaceContainerLow
                // rises from the edge
                property real t: 0
                Component.onCompleted: t = 1
                Behavior on t { NumberAnimation { duration: Motion.spatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }
                transform: Translate { y: (1 - sheet.t) * win.height }

                // handle, and which layout
                Rectangle { anchors.horizontalCenter: parent.horizontalCenter; y: 12; width: 64; height: 6; radius: 3; color: M3.Md.outlineVariant }
                Row {
                    anchors.right: parent.right; anchors.rightMargin: 40; y: 4
                    spacing: 6
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "language"; size: 18; color: M3.Md.surfaceVariantInk }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: M3.Md.surfaceVariantInk
                        text: (KeyLayout.keymap || (root.german ? "German" : "English (US)")) + (root.german ? " (QWERTZ)" : " (QWERTY)") }
                }
                M3.Txt {
                    visible: !Access.canType
                    x: 40; y: 6
                    role: "labelLarge"; color: M3.Md.error
                    text: Lang.t("Typing needs the package “wtype”.")
                }

                Column {
                    id: board
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 36
                    spacing: win.gap
                    Repeater {
                        model: root.rows
                        Row {
                            id: line
                            required property var modelData
                            spacing: win.gap
                            Repeater {
                                model: line.modelData
                                M3.Interactive {
                                    id: key
                                    required property var modelData
                                    // a list of characters, or { c: characters, w } for a wide one
                                    readonly property bool isChar: modelData.k === undefined
                                    readonly property var chars: isChar ? (modelData.c || modelData) : []
                                    readonly property string kind: isChar ? "" : (modelData.f || "")
                                    readonly property real span: modelData.w || 1
                                    readonly property bool held: !isChar && ((modelData.k === "shift" && (win.shift || win.lock)) || (modelData.k === "caps" && win.lock)
                                        || (modelData.k === "ctrl" && win.ctrl) || (modelData.k === "alt" && win.alt) || (modelData.k === "altgr" && win.altgr))
                                    readonly property bool repeats: !isChar && ["BackSpace", "space", "Left", "Right"].includes(modelData.k)
                                    interactive: false
                                    width: win.unit * span + win.gap * (span - 1); height: 68
                                    restRadius: kind === "p" ? 24 : kind === "s" ? 34 : 18
                                    radius: touch.pressed ? 12 : restRadius
                                    color: held ? M3.Md.primary : kind === "p" ? M3.Md.primary : kind === "f" ? M3.Md.secondaryContainer
                                        : touch.pressed ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHighest
                                    readonly property color inkC: held || kind === "p" ? M3.Md.primaryInk : kind === "f" ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk

                                    M3.Txt {
                                        visible: key.isChar
                                        anchors.centerIn: parent
                                        font.pixelSize: 30; font.weight: Font.Medium
                                        color: key.inkC
                                        text: key.isChar ? win.charOf(key.chars) : ""
                                    }
                                    // the AltGr sign, small in the corner
                                    M3.Txt {
                                        visible: key.isChar && key.chars.length > 2 && !!key.chars[2] && !win.altgr
                                        anchors.right: parent.right; anchors.rightMargin: 8; anchors.bottom: parent.bottom; anchors.bottomMargin: 4
                                        role: "labelSmall"; color: M3.Md.surfaceVariantInk
                                        text: key.isChar && key.chars.length > 2 ? key.chars[2] : ""
                                    }
                                    M3.Txt {
                                        visible: !key.isChar && !!key.modelData.label
                                        anchors.centerIn: parent
                                        font.pixelSize: 22; font.weight: Font.Medium
                                        color: key.inkC
                                        text: key.isChar ? "" : (key.modelData.label || "")
                                    }
                                    M3.Icon {
                                        visible: !key.isChar && !!key.modelData.icon
                                        anchors.centerIn: parent
                                        name: key.isChar ? "" : (key.modelData.k === "shift" && win.lock ? "keyboard_capslock" : (key.modelData.icon || ""))
                                        size: 30; filled: key.held
                                        color: key.inkC
                                    }
                                    M3.Txt {
                                        visible: key.kind === "s"
                                        anchors.centerIn: parent
                                        role: "labelLarge"; color: M3.Md.surfaceVariantInk
                                        text: Lang.t("Space")
                                    }
                                    MouseArea {
                                        id: touch
                                        anchors.fill: parent
                                        onPressed: { key.tap(); if (key.repeats) again.restart() }
                                        onReleased: again.stop()
                                        onCanceled: again.stop()
                                    }
                                    function tap() { if (isChar) win.press(chars); else win.special(modelData.k) }
                                    // Holding backspace, space or an arrow repeats it.
                                    Timer {
                                        id: again
                                        interval: 420
                                        repeat: true
                                        onTriggered: { interval = 60; key.tap() }
                                        onRunningChanged: if (!running) interval = 420
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
