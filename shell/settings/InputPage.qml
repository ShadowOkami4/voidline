import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Keyboard & mouse (Starlight): the keyboard layout as the hero, keyboard
// and pointer settings on the left (they were on the window manager page),
// every Voidline shortcut on the right as key caps. Click a shortcut, then
// press the new keys.
ColumnLayout {
    id: page
    spacing: 32
    readonly property bool wide: width >= 860
    readonly property var d: Config.desktop
    property bool addingLayout: false
    readonly property bool hypr: Compositor.name === "hyprland"
    readonly property bool niri: Compositor.name === "niri"

    // ---- keyboard layout ----------------------------------------------------------------
    // Your own codes when set, otherwise what the window manager runs now.
    property string activeName: ""
    property string activeCode: ""
    Process {
        running: true
        command: ["sh", "-c", "if [ -n \"$HYPRLAND_INSTANCE_SIGNATURE\" ]; then hyprctl -j devices; elif [ -n \"$NIRI_SOCKET\" ]; then niri msg -j keyboard-layouts; fi; echo; localectl status 2>/dev/null | sed -n 's/.*X11 Layout: *//p'"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n")
                const code = lines.length > 1 ? lines[lines.length - 1].trim() : ""
                try {
                    const j = JSON.parse(lines.slice(0, -1).join("\n"))
                    if (j.keyboards) {
                        const k = j.keyboards.find(k => k.main) ?? j.keyboards[0]
                        page.activeName = k?.active_keymap ?? ""
                        page.activeCode = k?.layout ?? ""
                    } else if (j.names) page.activeName = j.names[j.current_idx] ?? ""
                } catch (e) {}
                if (!page.activeCode) page.activeCode = code
            }
        }
    }
    readonly property var codes: (d.kbLayout || activeCode || "").split(",").map(c => c.trim()).filter(c => c)
    readonly property string first: codes[0] ?? ""
    function setCodes(list) { d.kbLayout = list.join(",") }
    // The three letter rows of the first layout.
    readonly property var rows: first === "de" || first === "ch" || first === "at" ? ["QWERTZUIOPÜ", "ASDFGHJKLÖÄ", "YXCVBNM"]
        : first === "fr" || first === "be" ? ["AZERTYUIOP", "QSDFGHJKLM", "WXCVBN"]
        : ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
    readonly property string special: first === "de" || first === "ch" || first === "at" ? "ZÜÖÄY" : first === "fr" || first === "be" ? "AZQWM" : ""

    M3.Hero {
        Layout.fillWidth: true
        icon: "keyboard"
        label: Lang.t("Keyboard")
        big: page.activeName || page.first.toUpperCase() || Lang.t("Keyboard")
        text: (page.rows[0].slice(0, 6)) + (page.codes.length > 1 ? " · " + Lang.t("%1 layouts", page.codes.length) : "")
        sideWidth: 0.5
        slotHeight: 120
        // A small keyboard that lights the keys typical for the layout.
        Column {
            anchors.centerIn: parent
            spacing: 6
            Repeater {
                model: page.rows
                Row {
                    required property string modelData
                    required property int index
                    x: index * 14
                    spacing: 6
                    Repeater {
                        model: modelData.split("")
                        Rectangle {
                            required property string modelData
                            readonly property bool lit: page.special.includes(modelData)
                            width: 32; height: 32; radius: 8
                            color: lit ? M3.Md.primary : M3.Md.alpha(M3.Md.primaryContainerInk, 0.12)
                            M3.Txt { anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData; color: parent.lit ? M3.Md.primaryInk : M3.Md.primaryContainerInk }
                        }
                    }
                }
            }
        }
    }

    GridLayout {
        Layout.fillWidth: true
        columns: page.wide ? 2 : 1
        columnSpacing: 24; rowSpacing: 32

        // ---- keyboard and mouse ----
        ColumnLayout {
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
            spacing: 8
            M3.Section { Layout.fillWidth: true; title: Lang.t("Keyboard") }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "language"; accent: 0; lobes: 8
                    headline: Lang.t("Layouts")
                    supporting: page.codes.length > 1 ? Lang.t("Super + Space switches between them") : ""
                    // The layouts as chips beside the name; the x removes one.
                    trailing: Component {
                        Row {
                            spacing: 8
                            Repeater {
                                model: page.codes
                                M3.Chip {
                                    required property string modelData
                                    required property int index
                                    icon: page.codes.length > 1 ? "close" : ""
                                    text: modelData
                                    selected: index === 0
                                    onClicked: if (page.codes.length > 1) page.setCodes(page.codes.filter((c, i) => i !== index))
                                }
                            }
                            M3.Chip {
                                icon: page.addingLayout ? "close" : "add"
                                text: page.addingLayout ? Lang.t("Cancel") : Lang.t("Add")
                                onClicked: { page.addingLayout = !page.addingLayout; if (page.addingLayout) addLayout.forceFocus() }
                            }
                        }
                    }
                }
                // The field that adds a layout, opened by Add.
                Rectangle {
                    visible: page.addingLayout
                    property bool first: false
                    property bool last: true
                    width: parent?.width ?? 0
                    height: chips.implicitHeight + 24
                    topLeftRadius: first ? M3.Md.cornerL : M3.Md.cornerXS; topRightRadius: topLeftRadius
                    bottomLeftRadius: last ? M3.Md.cornerL : M3.Md.cornerXS; bottomRightRadius: bottomLeftRadius
                    color: M3.Md.surfaceContainer
                    Flow {
                        id: chips
                        x: 16; y: 12; width: parent.width - 32
                        spacing: 8
                        SettingsField {
                            id: addLayout
                            width: Math.min(parent.width, 320)
                            icon: "add"
                            hint: Lang.t("XKB code such as us or de, then Enter")
                            onAccepted: {
                                const c = text.trim().toLowerCase()
                                if (/^[a-z0-9_]+$/.test(c) && !page.codes.includes(c)) page.setCodes(page.codes.concat([c]))
                                text = ""
                                page.addingLayout = false
                            }
                        }
                    }
                }
            }

            M3.Section { Layout.fillWidth: true; Layout.topMargin: 24; title: Lang.t("Mouse") }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 96
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                M3.Txt { x: 20; y: 14; role: "labelLarge"; text: Lang.t("Pointer speed") }
                // Stored from -1 to 1; the slider runs 0 to 1.
                M3.Slider {
                    x: 20; y: 44; width: parent.width - 40
                    trackHeight: 32
                    value: (page.d.pointerSpeed + 1) / 2
                    labelOf: v => v < 0.35 ? Lang.t("Slow") : v < 0.65 ? Lang.t("Normal") : Lang.t("Fast")
                    onMoved: v => page.d.pointerSpeed = Math.round((v * 2 - 1) * 20) / 20
                }
            }
            M3.ListGroup {
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "swap_vert"; accent: 1; lobes: 9
                    headline: Lang.t("Natural scrolling")
                    supporting: page.niri ? Lang.t("Niri: can be switched on here, but not off if config.kdl enables it.") : Lang.t("Content follows your fingers")
                    toggle: true; checked: page.d.naturalScroll
                    onClicked: page.d.naturalScroll = !page.d.naturalScroll
                }
                M3.ListItem {
                    icon: "touch_app"; accent: 2; lobes: 5
                    headline: Lang.t("Tap to click")
                    supporting: page.niri ? Lang.t("Niri: can be switched on here, but not off if config.kdl enables it.") : Lang.t("On the touchpad")
                    toggle: true; checked: page.d.tapToClick
                    onClicked: page.d.tapToClick = !page.d.tapToClick
                }
                M3.ListItem {
                    icon: "arrow_selector_tool"; accent: 3; lobes: 8
                    headline: Lang.t("Pointer")
                    value: Appearance.cursorSet ? String(Appearance.cursorTheme) + " · " + (Appearance.cursorSize || 24) : Lang.t("Standard")
                    chevron: true
                    onClicked: Shell.openSettings("appslook")
                }
                M3.ListItem {
                    visible: page.niri && page.d.focusFollowsMouse
                    icon: "swap_horiz"; accent: 4; lobes: 4
                    headline: Lang.t("Limit scrolling on focus")
                    supporting: Config.niri.focusScroll >= 0 ? Lang.t("At most %1 % of the screen", Config.niri.focusScroll) : Lang.t("Limit how far Niri may scroll to focus a window. Turn off to use your configuration.")
                    toggle: true; checked: Config.niri.focusScroll >= 0
                    onClicked: Config.niri.focusScroll = Config.niri.focusScroll >= 0 ? -1 : 33
                }
            }
            Rectangle {
                visible: page.niri && page.d.focusFollowsMouse && Config.niri.focusScroll >= 0
                Layout.fillWidth: true
                implicitHeight: 96
                radius: M3.Md.cornerXL
                color: M3.Md.surfaceContainer
                M3.Txt { x: 20; y: 14; role: "labelLarge"; text: Lang.t("Maximum scroll distance") }
                M3.Slider {
                    x: 20; y: 44; width: parent.width - 40
                    trackHeight: 32
                    value: Math.max(0, Math.min(100, Config.niri.focusScroll)) / 100
                    onMoved: v => Config.niri.focusScroll = Math.round(v * 100)
                }
            }

            // ---- touchpad gestures (Hyprland) ----
            M3.Section { visible: page.hypr; Layout.fillWidth: true; Layout.topMargin: 24; title: Lang.t("Touchpad gestures") }
            M3.ListGroup {
                visible: page.hypr
                Layout.fillWidth: true
                M3.ListItem {
                    icon: "swipe"; accent: 3; lobes: 0
                    headline: Lang.t("Fingers")
                    supporting: Lang.t("How many fingers a swipe needs.")
                    trailing: Component {
                        M3.Segmented {
                            value: Config.hyprland.gestureFingers
                            options: [{ id: 3, label: Lang.t("Three") }, { id: 4, label: Lang.t("Four") }]
                            onPicked: v => Config.hyprland.gestureFingers = v
                        }
                    }
                }
                M3.ListItem {
                    icon: "swipe_left"; accent: 4; lobes: 4
                    headline: Lang.t("Swipe sideways")
                    supporting: Keybinds.gestureTaken("horizontal") ? Lang.t("Set in your own hyprland.lua, which stays in charge.")
                        : Lang.t("Moves between workspaces; the windows follow your fingers.")
                    toggle: !Keybinds.gestureTaken("horizontal")
                    checked: Config.hyprland.gestureWorkspaces
                    onClicked: if (!Keybinds.gestureTaken("horizontal")) Config.hyprland.gestureWorkspaces = !Config.hyprland.gestureWorkspaces
                }
                M3.ListItem {
                    icon: "swipe_up"; accent: 5; lobes: 8
                    headline: Lang.t("Swipe up")
                    supporting: Keybinds.gestureTaken("up") ? Lang.t("Set in your own hyprland.lua, which stays in charge.") : ""
                    trailing: Component {
                        Dropdown { width: 200; value: Config.hyprland.gestureUp; options: Keybinds.gestureActions; onPicked: v => Config.hyprland.gestureUp = v }
                    }
                }
                M3.ListItem {
                    icon: "swipe_down"; accent: 0; lobes: 5
                    headline: Lang.t("Swipe down")
                    supporting: Keybinds.gestureTaken("down") ? Lang.t("Set in your own hyprland.lua, which stays in charge.") : ""
                    trailing: Component {
                        Dropdown { width: 200; value: Config.hyprland.gestureDown; options: Keybinds.gestureActions; onPicked: v => Config.hyprland.gestureDown = v }
                    }
                }
            }
        }

        // ---- shortcuts ----
        ColumnLayout {
            id: keys
            Layout.fillWidth: true; Layout.preferredWidth: 1; Layout.alignment: Qt.AlignTop
            spacing: 8
            property string filter: ""
            M3.Section {
                Layout.fillWidth: true
                title: Lang.t("Shortcuts")
                M3.Button { visible: !Keybinds.allDefault; variant: "text"; text: Lang.t("Reset"); onClicked: Keybinds.resetAll() }
            }
            M3.SearchBar {
                Layout.fillWidth: true
                placeholder: Lang.t("Find a shortcut or action")
                onTextChanged: keys.filter = text.trim().toLowerCase()
            }
            M3.Txt {
                Layout.fillWidth: true; Layout.leftMargin: 16; Layout.rightMargin: 16
                wrapMode: Text.Wrap; role: "bodySmall"
                color: recorder.recording ? M3.Md.primary : M3.Md.surfaceVariantInk
                text: recorder.recording ? Lang.t("Press the new keys. Esc cancels, Backspace switches the shortcut off.")
                    : Lang.t("Click one, then press the keys you want. Keys that ") + (page.niri ? "Niri" : "Hyprland")
                        + Lang.t(" already uses for something else in your own config cannot be picked up here.")
            }

            // Catches the keys while a shortcut waits for new ones.
            Item {
                id: recorder
                property string recording: ""
                function record(id) { recording = recording === id ? "" : id; if (recording) forceActiveFocus() }
                readonly property var named: ({
                    [Qt.Key_Space]: "space", [Qt.Key_Return]: "Return", [Qt.Key_Enter]: "Return", [Qt.Key_Tab]: "Tab", [Qt.Key_Backtab]: "Tab",
                    [Qt.Key_Left]: "Left", [Qt.Key_Right]: "Right", [Qt.Key_Up]: "Up", [Qt.Key_Down]: "Down",
                    [Qt.Key_Home]: "Home", [Qt.Key_End]: "End", [Qt.Key_PageUp]: "Prior", [Qt.Key_PageDown]: "Next",
                    [Qt.Key_Insert]: "Insert", [Qt.Key_Delete]: "Delete", [Qt.Key_Print]: "Print",
                    [Qt.Key_Comma]: "comma", [Qt.Key_Period]: "period", [Qt.Key_Minus]: "minus", [Qt.Key_Equal]: "equal",
                    [Qt.Key_Slash]: "slash", [Qt.Key_Backslash]: "backslash", [Qt.Key_Semicolon]: "semicolon", [Qt.Key_Apostrophe]: "apostrophe",
                    [Qt.Key_BracketLeft]: "bracketleft", [Qt.Key_BracketRight]: "bracketright", [Qt.Key_QuoteLeft]: "grave"
                })
                function keyName(key) {
                    if (key >= Qt.Key_A && key <= Qt.Key_Z) return String.fromCharCode(key)
                    if (key >= Qt.Key_0 && key <= Qt.Key_9) return String.fromCharCode(key)
                    if (key >= Qt.Key_F1 && key <= Qt.Key_F12) return "F" + (key - Qt.Key_F1 + 1)
                    return named[key] ?? ""
                }
                Keys.onPressed: event => {
                    if (recording.length === 0) return
                    event.accepted = true
                    const m = event.modifiers
                    const mods = []
                    if (m & Qt.MetaModifier) mods.push("SUPER")
                    if (m & Qt.ControlModifier) mods.push("CTRL")
                    if (m & Qt.AltModifier) mods.push("ALT")
                    if (m & Qt.ShiftModifier) mods.push("SHIFT")
                    if (event.key === Qt.Key_Escape && mods.length === 0) { recording = ""; return }
                    if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) && mods.length === 0) {
                        Keybinds.assign(recording, "")
                        recording = ""
                        return
                    }
                    const key = keyName(event.key)
                    if (key.length === 0) return        // a modifier on its own, or a key we cannot name
                    // A plain letter would swallow typing: ask for a modifier, except on F-keys.
                    const bare = mods.length === 0 || (mods.length === 1 && mods[0] === "SHIFT")
                    if (bare && !/^(F\d+|Print)$/.test(key)) return
                    Keybinds.assign(recording, mods.concat([key]).join("+"))
                    recording = ""
                }
                onActiveFocusChanged: if (!activeFocus) recording = ""
            }

            // Sorted by what they are for; anything new lands in "More".
            readonly property var groups: [
                { title: Lang.t("Apps and panels"), ids: ["launcher", "launcherTap", "terminal", "quick", "settings", "clipboard", "emoji", "keys"] },
                { title: Lang.t("Windows"), ids: ["switcher", "snap", "minimize", "restore", "peek", "style", "layout", "lock"] },
                { title: Lang.t("Screen"), ids: ["shot", "shotRegion", "shotRegionKeys", "record", "colour"] },
                { title: Lang.t("Accessibility"), ids: ["zoomIn", "zoomOut", "osk", "reader"] }
            ]
            readonly property var usable: Keybinds.actions.filter(a => !a.hyprOnly || page.hypr)
            readonly property var sorted: {
                const known = groups.reduce((all, g) => all.concat(g.ids), [])
                const rest = usable.filter(a => !known.includes(a.id)).map(a => a.id)
                return groups.concat(rest.length > 0 ? [{ title: Lang.t("More"), ids: rest }] : [])
                    .map(g => ({ title: g.title, items: g.ids.map(id => usable.find(a => a.id === id)).filter(a => !!a) }))
                    .filter(g => g.items.length > 0)
            }

            Repeater {
                model: keys.sorted
                ColumnLayout {
                    id: grp
                    required property var modelData
                    readonly property var shown: modelData.items.filter(it => !keys.filter || it.label.toLowerCase().includes(keys.filter)
                        || Keybinds.parts(Keybinds.combo(it.id)).join(" ").toLowerCase().includes(keys.filter))
                    visible: shown.length > 0
                    Layout.fillWidth: true
                    spacing: 2
                    M3.Txt { Layout.leftMargin: 16; topPadding: 12; bottomPadding: 6; role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: grp.modelData.title }
                    Repeater {
                        model: grp.shown
                        M3.Interactive {
                            id: kb
                            required property var modelData
                            required property int index
                            readonly property bool hot: recorder.recording === modelData.id
                            readonly property string combo: Keybinds.combo(modelData.id)
                            Layout.fillWidth: true
                            implicitHeight: 56
                            restRadius: M3.Md.cornerXS
                            topLeftRadius: index === 0 ? M3.Md.cornerL : M3.Md.cornerXS; topRightRadius: topLeftRadius
                            bottomLeftRadius: index === grp.shown.length - 1 ? M3.Md.cornerL : M3.Md.cornerXS; bottomRightRadius: bottomLeftRadius
                            color: hot ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                            ink: hot ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                            onClicked: recorder.record(modelData.id)
                            M3.Txt {
                                x: 16; anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - capsRow.width - 48
                                elide: Text.ElideRight
                                role: "bodyLarge"; text: kb.modelData.label; color: kb.ink
                            }
                            Row {
                                id: capsRow
                                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                spacing: 4
                                M3.Txt { visible: kb.hot; role: "labelLarge"; color: M3.Md.primary; text: Lang.t("Press keys…"); anchors.verticalCenter: parent.verticalCenter }
                                M3.Txt { visible: !kb.hot && kb.combo.length === 0; role: "labelLarge"; color: M3.Md.surfaceVariantInk; text: Lang.t("Off"); anchors.verticalCenter: parent.verticalCenter }
                                Repeater {
                                    model: kb.hot ? [] : Keybinds.parts(kb.combo)
                                    Rectangle {   // key cap
                                        required property string modelData
                                        anchors.verticalCenter: parent.verticalCenter
                                        height: 28; width: Math.max(28, kt.implicitWidth + 16); radius: 7
                                        color: M3.Md.surfaceContainerHighest
                                        border.width: 1; border.color: M3.Md.outlineVariant
                                        Rectangle { anchors { left: parent.left; right: parent.right; bottom: parent.bottom } height: 3; radius: 7; color: M3.Md.outlineVariant }
                                        M3.Txt { id: kt; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; role: "labelMedium"; text: parent.modelData }
                                    }
                                }
                                M3.IconButton {
                                    visible: !kb.hot && !Keybinds.isDefault(kb.modelData.id)
                                    anchors.verticalCenter: parent.verticalCenter
                                    icon: "undo"
                                    tip: Lang.t("Back to the original keys")
                                    onClicked: Keybinds.reset(kb.modelData.id)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
