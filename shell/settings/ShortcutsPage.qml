import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.compositor
import qs.services
import qs.widgets

// Voidline's own keyboard shortcuts. Click one, then press the new keys.
ColumnLayout {
    id: page
    spacing: 24

    // Id of the action waiting for a key press.
    property string recording: ""
    function record(id) { recording = recording === id ? "" : id; if (recording) catcher.forceActiveFocus() }

    // Qt key -> XKB key name.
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

    Item {
        id: catcher
        Keys.onPressed: event => {
            if (page.recording.length === 0) return
            event.accepted = true
            const m = event.modifiers
            const mods = []
            if (m & Qt.MetaModifier) mods.push("SUPER")
            if (m & Qt.ControlModifier) mods.push("CTRL")
            if (m & Qt.AltModifier) mods.push("ALT")
            if (m & Qt.ShiftModifier) mods.push("SHIFT")
            if (event.key === Qt.Key_Escape && mods.length === 0) { page.recording = ""; return }
            if ((event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) && mods.length === 0) {
                Keybinds.assign(page.recording, "")
                page.recording = ""
                return
            }
            const key = page.keyName(event.key)
            if (key.length === 0) return        // a modifier on its own, or a key we cannot name
            // A plain letter would swallow typing: ask for a modifier, except on F-keys.
            const bare = mods.length === 0 || (mods.length === 1 && mods[0] === "SHIFT")
            if (bare && !/^(F\d+|Print)$/.test(key)) return
            Keybinds.assign(page.recording, mods.concat([key]).join("+"))
            page.recording = ""
        }
        onActiveFocusChanged: if (!activeFocus) page.recording = ""
    }

    // Sorted by what they are for; anything new lands in "More".
    readonly property var groups: [
        { title: Lang.t("Apps and panels"), ids: ["launcher", "launcherTap", "terminal", "quick", "settings", "clipboard", "emoji", "keys"] },
        { title: Lang.t("Windows"), ids: ["switcher", "snap", "minimize", "restore", "peek", "style", "layout", "lock"] },
        { title: Lang.t("Screen"), ids: ["shot", "shotRegion", "shotRegionKeys", "record", "colour"] },
        { title: Lang.t("Accessibility"), ids: ["zoomIn", "zoomOut", "osk", "reader"] }
    ]
    readonly property var usable: Keybinds.actions.filter(a => !a.hyprOnly || Compositor.name === "hyprland")
    readonly property var sorted: {
        const known = groups.reduce((all, g) => all.concat(g.ids), [])
        const rest = usable.filter(a => !known.includes(a.id)).map(a => a.id)
        return groups.concat(rest.length > 0 ? [{ title: Lang.t("More"), ids: rest }] : [])
            .map(g => ({ title: g.title, items: g.ids.map(id => usable.find(a => a.id === id)).filter(a => !!a) }))
            .filter(g => g.items.length > 0)
    }

    // A key as a cap.
    component Cap: Rectangle {
        property string text: ""
        property bool big: false
        width: Math.max(big ? 64 : 38, capText.implicitWidth + (big ? 30 : 22))
        height: big ? 56 : 38
        radius: big ? Theme.cornerM : Theme.cornerS
        color: M3.Md.surfaceContainerHigh
        border.width: 1
        border.color: M3.Md.outlineVariant
        // The lower edge of a key.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 1
            height: parent.big ? 5 : 3
            radius: parent.radius
            color: Theme.alpha(Theme.shadow, 0.25)
        }
        Label { id: capText; anchors.centerIn: parent; anchors.verticalCenterOffset: -1; text: parent.text; font.weight: Font.Bold; font.pixelSize: parent.big ? Theme.textTitle : Theme.textLabel + 1 }
    }

    HeroCard {
        Layout.fillWidth: true
        icon: page.recording ? "keyboard" : "keyboard_command_key"
        lobes: 8
        active: page.recording.length > 0
        title: page.recording ? Lang.t("Press the new keys") : Lang.t("Your shortcuts")
        subtitle: page.recording ? Lang.t("Esc cancels, Backspace switches the shortcut off.")
            : Lang.t("Click one, then press the keys you want. Keys that ") + (Compositor.name === "niri" ? "Niri" : "Hyprland")
                + Lang.t(" already uses for something else in your own config cannot be picked up here.")
        // The ones to remember.
        extra: GridLayout {
            Layout.fillWidth: true
            columns: 2
            columnSpacing: 10
            rowSpacing: 10
            Repeater {
                model: ["launcher", "switcher", "quick", "keys"].map(id => page.usable.find(a => a.id === id)).filter(a => !!a)
                Rectangle {
                    id: fav
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 92
                    radius: Theme.cornerXL
                    color: Theme.alpha(M3.Md.surfaceContainerLow, 0.55)
                    Column {
                        x: 16
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        Row {
                            spacing: 6
                            Repeater {
                                model: Keybinds.parts(Keybinds.combo(fav.modelData.id))
                                Cap { required property string modelData; text: modelData; big: true }
                            }
                        }
                        Label { text: fav.modelData.label; font.pixelSize: Theme.textLabel; color: M3.Md.surfaceVariantInk }
                    }
                }
            }
        }
    }

    Repeater {
        model: page.sorted
        SegGroup {
            id: group
            required property var modelData
            required property int index
            title: modelData.title
            Repeater {
                model: group.modelData.items
                SegItem {
                    id: row
                    required property var modelData
                    required property int index
                    readonly property bool hot: page.recording === modelData.id
                    readonly property string combo: Keybinds.combo(modelData.id)
                    icon: modelData.icon
                    hue: group.index * 2 + index
                    lobes: [8, 0, 4, 5][(group.index + index) % 4]
                    title: modelData.label
                    description: hot ? Lang.t("Waiting for keys…") : (Keybinds.isDefault(modelData.id) ? "" : Lang.t("Changed"))
                    clickable: true
                    color: hot ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                    Behavior on color { Tint {} }
                    onClicked: page.record(modelData.id)

                    Row {
                        spacing: 6
                        Repeater {
                            model: Keybinds.parts(row.combo)
                            Cap { required property string modelData; anchors.verticalCenter: parent.verticalCenter; text: modelData }
                        }
                        Label {
                            visible: row.combo.length === 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: Lang.t("Off")
                            color: M3.Md.surfaceVariantInk
                            font.weight: Font.DemiBold
                        }
                        IconBtn {
                            visible: !Keybinds.isDefault(row.modelData.id)
                            anchors.verticalCenter: parent.verticalCenter
                            icon: "undo"
                            size: 38
                            label: Lang.t("Back to the original keys")
                            onClicked: Keybinds.reset(row.modelData.id)
                        }
                    }
                }
            }
        }
    }

    Pressable {
        visible: !Keybinds.allDefault
        Layout.alignment: Qt.AlignLeft
        implicitWidth: resetLabel.implicitWidth + 44
        implicitHeight: 46
        color: M3.Md.secondaryContainer
        tint: M3.Md.secondaryContainerInk
        onClicked: Keybinds.resetAll()
        Label { id: resetLabel; anchors.centerIn: parent; text: Lang.t("Reset all shortcuts"); font.weight: Font.DemiBold; color: M3.Md.secondaryContainerInk }
    }
}
