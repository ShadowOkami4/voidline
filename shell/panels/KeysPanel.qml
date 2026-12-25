import Quickshell
import QtQuick
import qs.core
import qs.compositor
import qs.m3 as M3
import qs.services
import qs.widgets

// The shortcut overview (Super + H), as the prototype draws it (KeysMock):
// over the dimmed desktop, every Voidline shortcut in three cards by what it
// does, the keys as caps. Typing searches ("what do you want to do?");
// the newest ones are marked. "Change" opens Settings > Shortcuts.
Item {
    id: root

    property bool open: false
    anchors.fill: parent

    property real progress: open ? 1 : 0
    Behavior on progress { NumberAnimation { duration: root.open ? Motion.spatial : Motion.effectsSlow; easing.type: Easing.BezierSpline; easing.bezierCurve: root.open ? Motion.spatialCurve : Motion.effectsSlowCurve } }
    readonly property bool showing: progress > 0.001
    visible: showing
    property real reveal: 0
    NumberAnimation { id: arrive; target: root; property: "reveal"; from: 0; to: 1; duration: Math.max(1, 800 * Motion.scale) }
    function shownAt(step) { const t = Math.max(0, Math.min(1, (reveal - step * 0.075) / 0.4)); return 1 - Math.pow(1 - t, 3) }
    onOpenChanged: if (open) { search.text = ""; arrive.restart(); search.forceActiveFocus() }

    // Short names and the card each action goes in.
    readonly property var about: ({
        launcher: ["open", Lang.t("Launcher")], launcherTap: ["open", Lang.t("Launcher (tap)")], quick: ["open", Lang.t("Quick settings")],
        settings: ["open", Lang.t("Settings")], terminal: ["open", Lang.t("Terminal")], clipboard: ["open", Lang.t("Clipboard")],
        emoji: ["open", Lang.t("Emoji")], games: ["open", Lang.t("Games")], walls: ["open", Lang.t("Wallpaper")],
        switcher: ["windows", Lang.t("Window switcher")], snap: ["windows", Lang.t("Arrange")], minimize: ["windows", Lang.t("Minimise")],
        restore: ["windows", Lang.t("Bring back")], peek: ["windows", Lang.t("Show minimised")], toggleMinimize: ["windows", Lang.t("Minimise or restore")],
        showDesktop: ["windows", Lang.t("Show desktop")], restoreFullscreen: ["windows", Lang.t("Fullscreen back")], style: ["windows", Lang.t("Next style")],
        lock: ["system", Lang.t("Lock")], shot: ["system", Lang.t("Screenshot")], shotRegion: ["system", Lang.t("Area")], shotRegionKeys: ["system", Lang.t("Area (no Print key)")],
        record: ["system", Lang.t("Record##short")], colour: ["system", Lang.t("Pick a colour")], zoomIn: ["system", Lang.t("Magnifier")], zoomOut: ["system", Lang.t("Zoom out")],
        osk: ["system", Lang.t("Keyboard")], reader: ["system", Lang.t("Screen reader")], layout: ["system", Lang.t("Keyboard layout")], keys: ["system", Lang.t("This overview")]
    })
    // New in this version.
    readonly property var fresh: ["games", "walls"]
    readonly property var cards: [
        { id: "open", icon: "apps", label: Lang.t("Open##verb") },
        { id: "windows", icon: "select_window", label: Lang.t("Windows##wm") },
        { id: "system", icon: "settings", label: Lang.t("System") }
    ]
    readonly property string q: search.text.trim().toLowerCase()
    // Only actions that have a shortcut right now (and match the search).
    readonly property var rows: Keybinds.actions.filter(a => Keybinds.combo(a.id).length > 0 && (!a.hyprOnly || Compositor.name === "hyprland"))
        .map(a => ({ id: a.id, icon: a.icon, label: a.label, short: (about[a.id] || [])[1] || a.label, card: (about[a.id] || ["system"])[0] }))
        .filter(r => q.length === 0 || r.short.toLowerCase().includes(q) || r.label.toLowerCase().includes(q))

    // ---- the dimmed desktop ----
    Rectangle { anchors.fill: parent; color: M3.Md.scrim; opacity: 0.55 * Math.min(1, root.progress * 1.4) }
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons; onClicked: Shell.close() }

    Item {
        id: page
        anchors.fill: parent
        anchors.leftMargin: Math.max(40, (parent.width - 1680) / 2)
        anchors.rightMargin: anchors.leftMargin
        anchors.topMargin: Math.max(40, (parent.height - 760) / 2)
        opacity: Math.min(1, root.progress * 1.6)
        transform: Translate { y: (1 - root.progress) * 32 }

        Row {
            id: head
            spacing: 16
            opacity: root.shownAt(0)
            Blob { size: 56; lobes: 8; fill: M3.Md.primaryContainer
                M3.Icon { anchors.centerIn: parent; name: "keyboard_command_key"; size: 28; color: M3.Md.primaryContainerInk } }
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "headlineMedium"; color: "#ffffff"; text: Lang.t("Keyboard shortcuts") }
        }
        Row {
            anchors.right: parent.right; y: 2
            spacing: 10
            opacity: root.shownAt(0.5)
            Rectangle {
                width: Math.min(420, page.width - head.width - 200); height: 52; radius: 26
                color: M3.Md.surfaceContainerHigh
                border.width: search.activeFocus ? 2 : 0; border.color: M3.Md.primary
                M3.Icon { id: glass; x: 20; anchors.verticalCenter: parent.verticalCenter; name: "search"; size: 22; color: M3.Md.surfaceVariantInk }
                TextInput {
                    id: search
                    anchors.left: glass.right; anchors.leftMargin: 12
                    anchors.right: parent.right; anchors.rightMargin: 20
                    anchors.verticalCenter: parent.verticalCenter
                    color: M3.Md.surfaceInk
                    selectionColor: M3.Md.primaryContainer
                    font.family: M3.Md.font
                    font.features: ({ "liga": 0, "clig": 0 })
                    font.pixelSize: 16
                    clip: true
                    Keys.onEscapePressed: text.length > 0 ? text = "" : Shell.close()
                    M3.Txt {
                        visible: search.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                        text: Lang.t("What do you want to do?")
                    }
                }
            }
        }

        Row {
            id: cardsRow
            y: 84
            spacing: 20
            readonly property real tallest: Math.max(...root.cards.map(c => 56 + 56 * Math.max(1, root.rows.filter(r => r.card === c.id).length)))
            Repeater {
                model: root.cards
                Rectangle {
                    id: card
                    required property var modelData
                    required property int index
                    readonly property var mine: root.rows.filter(r => r.card === modelData.id)
                    width: (page.width - 40) / 3
                    // all three as tall as the longest
                    height: Math.max(200, Math.min(page.height - 84 - 40, cardsRow.tallest + 48))
                    radius: 36
                    color: M3.Md.surfaceContainerLow
                    opacity: root.shownAt(1 + index)
                    transform: Translate { y: (1 - root.shownAt(1 + card.index)) * 24 }
                    Column {
                        id: list
                        x: 24; y: 24; width: parent.width - 48
                        spacing: 6
                        Row {
                            spacing: 10; bottomPadding: 8
                            M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: card.modelData.icon; size: 22; color: M3.Md.primary }
                            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; text: card.modelData.label }
                        }
                        Repeater {
                            model: card.mine
                            Item {
                                id: line
                                required property var modelData
                                width: list.width; height: 50
                                Row {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - caps.width - 12
                                    spacing: 10
                                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; width: Math.min(implicitWidth, parent.width - (newChip.visible ? newChip.width + 10 : 0))
                                        elide: Text.ElideRight; role: "bodyLarge"; text: line.modelData.short }
                                    Rectangle {
                                        id: newChip
                                        visible: root.fresh.includes(line.modelData.id)
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: nw.implicitWidth + 14; height: 22; radius: 11; color: M3.Md.tertiaryContainer
                                        M3.Txt { id: nw; anchors.centerIn: parent; role: "labelSmall"; color: M3.Md.tertiaryContainerInk; text: Lang.t("new") }
                                    }
                                }
                                Row {
                                    id: caps
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    Repeater {
                                        model: Keybinds.parts(Keybinds.combo(line.modelData.id))
                                        Rectangle {
                                            required property string modelData
                                            width: Math.max(38, ct.implicitWidth + 20); height: 36; radius: 10
                                            color: M3.Md.surfaceContainerHighest
                                            border.width: 1; border.color: M3.Md.outlineVariant
                                            M3.Txt { id: ct; anchors.centerIn: parent; role: "labelLarge"; text: parent.modelData }
                                        }
                                    }
                                }
                            }
                        }
                        M3.Txt {
                            visible: card.mine.length === 0
                            role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                            text: root.q.length > 0 ? Lang.t("Nothing matches") : Lang.t("No shortcuts")
                        }
                    }
                }
            }
        }

        M3.Txt {
            anchors.bottom: parent.bottom; anchors.bottomMargin: 6
            anchors.horizontalCenter: parent.horizontalCenter
            role: "bodyMedium"; color: "#ffffff"; opacity: 0.8 * root.shownAt(4)
            text: Lang.t("Shortcuts from your own window manager config are not listed here.")
        }
    }
}
