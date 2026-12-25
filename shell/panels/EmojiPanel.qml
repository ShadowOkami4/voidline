import Quickshell
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets
import "../services/EmojiData.js" as EmojiData

// Emoji picker, as the prototype draws it (PanelsMock): search, a row of
// groups to jump to, the ones used last, then every emoji by group. Enter
// or a click copies the emoji (paste it with Ctrl+V); the one under the
// cursor is named at the bottom.
PanelSurface {
    id: root

    open: Shell.panel === "emoji"
    anchor: Style.launcherAnchor
    panelWidth: 500
    panelHeight: Math.min(parent.height - 120, 720)

    readonly property int cols: 7
    readonly property real cell: (panelWidth - 48) / cols

    // Groups by where the emoji sit in Unicode.
    readonly property var groups: [
        { id: "smileys", icon: "mood", label: Lang.t("Smileys & feelings") },
        { id: "people", icon: "front_hand", label: Lang.t("People & body") },
        { id: "nature", icon: "pets", label: Lang.t("Animals & nature") },
        { id: "food", icon: "restaurant", label: Lang.t("Food & drink") },
        { id: "activity", icon: "sports_soccer", label: Lang.t("Activities") },
        { id: "travel", icon: "flight", label: Lang.t("Travel & places") },
        { id: "objects", icon: "lightbulb", label: Lang.t("Objects") },
        { id: "symbols", icon: "favorite", label: Lang.t("Symbols") }
    ]
    function groupOf(e) {
        const c = e.codePointAt(0)
        const r = (a, b) => c >= a && c <= b
        if (r(0x1F600, 0x1F644) || r(0x1F910, 0x1F92F) || r(0x1F970, 0x1F97A) || r(0x1F9D0, 0x1F9D0) || r(0x2639, 0x263A) || r(0x1F479, 0x1F47F) || r(0x1F480, 0x1F480) || r(0x1F4A9, 0x1F4A9)) return "smileys"
        if (r(0x1F645, 0x1F64F) || r(0x1F442, 0x1F478) || r(0x1F481, 0x1F487) || r(0x1F4AA, 0x1F4AA) || r(0x1F590, 0x1F596) || r(0x1F918, 0x1F91F) || r(0x1F930, 0x1F93E) || r(0x1F9D1, 0x1F9DD) || r(0x261D, 0x261D) || r(0x270A, 0x270D) || r(0x1F9B0, 0x1F9B9)) return "people"
        if (r(0x1F400, 0x1F43F) || r(0x1F330, 0x1F344) || r(0x1F980, 0x1F9AE) || r(0x1F490, 0x1F490) || r(0x1F4AE, 0x1F4AE) || r(0x1F940, 0x1F940)) return "nature"
        if (r(0x1F345, 0x1F37F) || r(0x1F950, 0x1F96F) || r(0x1F9C0, 0x1F9CB) || r(0x2615, 0x2615)) return "food"
        if (r(0x1F380, 0x1F3CF) || r(0x26BD, 0x26BE) || r(0x1F93A, 0x1F94F) || r(0x26F3, 0x26F8) || r(0x1F3F8, 0x1F3F9)) return "activity"
        if (r(0x1F680, 0x1F6FF) || r(0x1F3D4, 0x1F3F0) || r(0x1F30D, 0x1F32F) || r(0x26EA, 0x26FD) || r(0x2708, 0x2708) || r(0x1F5FB, 0x1F5FF)) return "travel"
        if (r(0x1F4A0, 0x1F4FF) || r(0x1F500, 0x1F5FA) || r(0x1F9E0, 0x1F9FF) || r(0x231A, 0x231B) || r(0x2328, 0x2328) || r(0x260E, 0x260E) || r(0x2702, 0x2702) || r(0x270F, 0x2712)) return "objects"
        return "symbols"
    }
    readonly property var byGroup: {
        const out = {}
        for (const g of groups) out[g.id] = []
        for (const e of EmojiData.list) out[groupOf(e[0])].push(e)
        return out
    }
    readonly property var named: {
        const out = {}
        for (const e of EmojiData.list) out[e[0]] = e[1]
        return out
    }

    // Searching: only matches, no groups.
    readonly property var words: search.text.trim().toLowerCase().split(/\s+/).filter(w => w.length > 0)
    readonly property var found: words.length === 0 ? [] : EmojiData.list.filter(e => words.every(w => e[1].includes(w)))
    readonly property var recent: Config.emojiRecent.filter(e => !!named[e]).slice(0, 14)

    // Everything as rows of seven, with headings between groups.
    // { head } or { items: [[emoji, name], ...], start } (start = index in `flat`)
    readonly property var rows: {
        const out = []
        let flat = 0
        function add(label, list) {
            if (list.length === 0) return
            if (label) out.push({ head: label })
            for (let i = 0; i < list.length; i += root.cols) { out.push({ items: list.slice(i, i + root.cols), start: flat }); flat += Math.min(root.cols, list.length - i) }
        }
        if (words.length > 0) add("", found)
        else {
            add(Lang.t("Recent"), recent.map(e => [e, named[e]]))
            for (const g of groups) add(g.label, byGroup[g.id])
        }
        return out
    }
    // All emoji in order, for the keys.
    readonly property var flat: rows.reduce((a, r) => r.items ? a.concat(r.items) : a, [])
    property int current: 0
    readonly property var chosen: flat[current] ?? null
    onFlatChanged: current = 0
    onOpenChanged: if (open) { search.text = ""; current = 0; list.positionViewAtBeginning(); search.forceActiveFocus() }

    function move(by) {
        current = Math.max(0, Math.min(flat.length - 1, current + by))
        const r = rows.findIndex(x => x.items && current >= x.start && current < x.start + x.items.length)
        if (r >= 0) list.positionViewAtIndex(r, ListView.Contain)
    }
    function jump(groupId) {
        const g = groups.find(x => x.id === groupId)
        const r = rows.findIndex(x => x.head === (groupId === "recent" ? Lang.t("Recent") : g.label))
        if (r >= 0) list.positionViewAtIndex(r, ListView.Beginning)
    }
    function take(entry) {
        if (!entry) return
        Config.emojiRecent = [entry[0]].concat(Config.emojiRecent.filter(e => e !== entry[0])).slice(0, 28)
        Quickshell.execDetached(["sh", "-c", "printf '%s' \"$1\" | wl-copy", "sh", entry[0]])
        Shell.close()
    }

    Column {
        id: top
        x: 24; y: 28
        width: parent.width - 48
        spacing: 14

        Rectangle {
            width: parent.width; height: 56; radius: 28
            color: M3.Md.surfaceContainerHighest
            border.width: search.activeFocus ? 2 : 0; border.color: M3.Md.primary
            opacity: root.shown(0)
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
                Keys.onEscapePressed: Shell.close()
                Keys.onReturnPressed: root.take(root.chosen)
                Keys.onEnterPressed: root.take(root.chosen)
                Keys.onRightPressed: root.move(1)
                Keys.onLeftPressed: root.move(-1)
                Keys.onDownPressed: root.move(root.cols)
                Keys.onUpPressed: root.move(-root.cols)
                M3.Txt {
                    visible: search.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("Search emoji")
                }
            }
        }
        // groups to jump to
        Row {
            visible: root.words.length === 0
            spacing: 6
            opacity: root.shown(1)
            Repeater {
                model: [{ id: "recent", icon: "schedule", label: Lang.t("Recent") }].filter(() => root.recent.length > 0).concat(root.groups)
                M3.Interactive {
                    required property var modelData
                    // the group in view
                    readonly property bool here: {
                        let i = list.indexAt(10, list.contentY + 4)
                        while (i > 0 && !root.rows[i].head) i--
                        const h = i >= 0 && root.rows[i] ? root.rows[i].head : ""
                        return h === modelData.label
                    }
                    width: (root.panelWidth - 48 - 8 * 6) / 9; height: 44
                    restRadius: here ? 22 : 14; pressedRadius: 10
                    color: here ? M3.Md.secondaryContainer : "transparent"
                    ink: here ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
                    tip: modelData.label
                    onClicked: root.jump(modelData.id)
                    M3.Icon { anchors.centerIn: parent; name: modelData.icon; size: 22
                        color: parent.here ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                }
            }
        }
    }

    ListView {
        id: list
        x: 24; y: top.y + top.height + 8
        width: parent.width - 48
        height: parent.height - y - 84
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 400
        model: root.rows
        opacity: root.shown(2)
        SettingsWheel { id: wheel; view: list }
        delegate: Item {
            id: line
            required property var modelData
            width: list.width
            height: modelData.head ? 40 : root.cell
            MenuHead { visible: !!line.modelData.head; leftPadding: 4; topPadding: 12; text: line.modelData.head || "" }
            Row {
                visible: !line.modelData.head
                Repeater {
                    model: line.modelData.items || []
                    M3.Interactive {
                        id: em
                        required property var modelData
                        required property int index
                        readonly property bool on: root.current === line.modelData.start + index
                        width: root.cell; height: root.cell
                        restRadius: on ? M3.Md.cornerL : width / 2
                        pressedRadius: 12
                        color: on ? M3.Md.secondaryContainer : "transparent"
                        ink: M3.Md.surfaceInk
                        Accessible.name: modelData[1]
                        onClicked: root.take(modelData)
                        onHoveredChanged: if (hovered) root.current = line.modelData.start + index
                        Text { anchors.centerIn: parent; text: em.modelData[0]; font.family: "Noto Color Emoji"; font.pixelSize: 34 }
                    }
                }
            }
        }
        M3.Txt {
            anchors.centerIn: parent
            visible: root.flat.length === 0
            role: "bodyLarge"; color: M3.Md.surfaceVariantInk
            text: Lang.t("No emoji found")
        }
    }

    // the one under the cursor
    Rectangle {
        x: 24; y: parent.height - 72
        width: parent.width - 48; height: 56; radius: 28
        color: M3.Md.surfaceContainerHigh
        opacity: root.shown(3)
        Text { x: 20; anchors.verticalCenter: parent.verticalCenter; text: root.chosen ? root.chosen[0] : ""; font.family: "Noto Color Emoji"; font.pixelSize: 28 }
        Column {
            x: 64; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 84
            M3.Txt { width: parent.width; elide: Text.ElideRight; role: "titleSmall"
                text: root.chosen ? root.chosen[1].charAt(0).toUpperCase() + root.chosen[1].slice(1) : "" }
            M3.Txt { role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: Lang.t("Enter copies · Ctrl + V pastes") }
        }
    }
}
