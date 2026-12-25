import Quickshell
import QtQuick
import Quickshell.Widgets
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Clipboard history, as the prototype draws it (PanelsMock): a header with
// the shortcut, search, pinned entries, then the history. Colours show
// their colour, pictures a small preview, commands in a fixed-width font.
// Enter or a click copies an entry again; the pin keeps it.
PanelSurface {
    id: root

    open: Shell.panel === "clipboard"
    anchor: Style.launcherAnchor
    panelWidth: 500
    panelHeight: Math.min(parent.height - 120, 760)

    readonly property string q: search.text.trim().toLowerCase()
    readonly property var pinned: Clipboard.pins.filter(t => q.length === 0 || t.toLowerCase().includes(q))
    readonly property var recent: (q.length === 0 ? Clipboard.entries : Clipboard.entries.filter(e => !e.image && e.text.toLowerCase().includes(q)))
        .filter(e => e.image || !Clipboard.isPinned(e.text))
    // one list for the keys: pinned first
    readonly property var rows: pinned.map(t => ({ pin: true, text: t, kind: Clipboard.kindOf(t) })).concat(recent)
    property int current: 0
    onRowsChanged: current = Math.min(current, Math.max(0, rows.length - 1))
    onOpenChanged: if (open) { search.text = ""; current = 0; list.contentY = 0; search.forceActiveFocus() }

    function take(row) {
        if (!row) return
        if (row.pin) Clipboard.pickText(row.text)
        else Clipboard.pick(row.id)
        Shell.close()
    }
    function iconOf(kind) { return kind === "command" ? "terminal" : kind === "link" ? "link" : kind === "colour" ? "palette" : kind === "image" ? "image" : "notes" }
    readonly property string keys: Keybinds.parts(Keybinds.combo("clipboard")).join(" + ")

    Column {
        id: top
        x: 24; y: 28
        width: parent.width - 48
        spacing: 14

        Item {
            width: parent.width; height: 40
            opacity: root.shown(0)
            M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "titleLarge"; text: Lang.t("Clipboard") }
            Rectangle {
                visible: root.keys.length > 0
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                width: kc.implicitWidth + 20; height: 32; radius: 10
                color: M3.Md.surfaceContainerHighest; border.width: 1; border.color: M3.Md.outlineVariant
                M3.Txt { id: kc; anchors.centerIn: parent; role: "labelMedium"; text: root.keys }
            }
        }
        Rectangle {
            width: parent.width; height: 56; radius: 28
            color: M3.Md.surfaceContainerHighest
            border.width: search.activeFocus ? 2 : 0; border.color: M3.Md.primary
            opacity: root.shown(1)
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
                onTextChanged: root.current = 0
                Keys.onEscapePressed: Shell.close()
                Keys.onReturnPressed: root.take(root.rows[root.current])
                Keys.onEnterPressed: root.take(root.rows[root.current])
                Keys.onDownPressed: root.current = Math.min(root.rows.length - 1, root.current + 1)
                Keys.onUpPressed: root.current = Math.max(0, root.current - 1)
                M3.Txt {
                    visible: search.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("Search the history")
                }
            }
        }
    }

    Flickable {
        id: list
        x: 24; y: top.y + top.height + 10
        width: parent.width - 48
        height: parent.height - y - 64
        contentHeight: rowsCol.height
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        opacity: root.shown(2)
        SettingsWheel { id: wheel; view: list }

        Column {
            id: rowsCol
            width: list.width
            spacing: 4
            MenuHead { visible: root.pinned.length > 0; leftPadding: 4; text: Lang.t("Pinned") }
            Repeater { model: root.pinned.map((_, i) => i); delegate: entry }
            MenuHead { visible: root.recent.length > 0; leftPadding: 4; text: Lang.t("Recent") }
            Repeater { model: root.recent.map((_, i) => root.pinned.length + i); delegate: entry }
            M3.Txt {
                visible: root.rows.length === 0
                width: parent.width
                topPadding: 40
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
                role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                text: !Clipboard.available ? Lang.t("Clipboard history needs the packages “cliphist” and “wl-clipboard”.")
                    : (search.text.length > 0 ? Lang.t("Nothing matches") : Lang.t("Nothing copied yet"))
            }
        }
    }

    // One entry; the model is its place in `rows` (pinned ones first).
    Component {
        id: entry
        M3.Interactive {
            id: row
            required property int modelData
            readonly property int at: modelData
            readonly property var item: root.rows[at] ?? ({ text: "", kind: "text" })
            readonly property bool chosen: root.current === at
            readonly property bool first: at === 0 || at === root.pinned.length
            readonly property bool last: at === root.pinned.length - 1 || at === root.rows.length - 1
            width: rowsCol.width
            height: item.kind === "image" ? 120 : 60
            topLeftRadius: chosen ? 28 : first ? 16 : 4
            topRightRadius: topLeftRadius
            bottomLeftRadius: chosen ? 28 : last ? 16 : 4
            bottomRightRadius: bottomLeftRadius
            restRadius: 4
            color: chosen ? M3.Md.secondaryContainer : M3.Md.surfaceContainerHigh
            ink: chosen ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
            onClicked: root.take(item)
            onHoveredChanged: if (hovered && wheel.fullyVisible(this)) root.current = at
            readonly property color tone: chosen ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk

            // colour swatch, picture or symbol
            Rectangle {
                id: swatch
                visible: row.item.kind === "colour"
                x: 14; anchors.verticalCenter: parent.verticalCenter
                width: 36; height: 36; radius: 12
                color: row.item.kind === "colour" ? row.item.text.trim() : "transparent"
                border.width: 1; border.color: M3.Md.outlineVariant
            }
            ClippingRectangle {
                id: picture
                visible: row.item.kind === "image"
                x: 14; anchors.verticalCenter: parent.verticalCenter
                width: 160; height: 90; radius: 14
                color: M3.Md.surfaceContainerHighest
                Image {
                    anchors.fill: parent
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    cache: false
                    sourceSize.width: 320
                    // once its preview is written
                    source: Clipboard.thumbOf(row.item)
                }
            }
            M3.Icon {
                id: glyph
                visible: !swatch.visible && !picture.visible
                x: 18; anchors.verticalCenter: parent.verticalCenter
                name: row.item.pin ? "keep" : root.iconOf(row.item.kind)
                filled: !!row.item.pin
                size: 20
                color: row.item.pin ? M3.Md.primary : row.chosen ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
            }
            Column {
                x: picture.visible ? 192 : swatch.visible ? 64 : 52
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 64
                M3.Txt {
                    width: parent.width
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    role: "bodyLarge"
                    color: row.tone
                    font.family: row.item.kind === "command" ? "monospace" : M3.Md.font
                    text: row.item.kind === "image" ? Lang.t("Picture") : String(row.item.text).replace(/\s+/g, " ")
                }
                M3.Txt {
                    visible: row.item.kind === "image"
                    role: "bodySmall"; color: row.chosen ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
                    text: [row.item.format, row.item.size].filter(x => !!x).join(" · ")
                }
            }
            // Enter on the chosen one; pin and remove on hover
            Row {
                anchors.right: parent.right; anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                M3.Txt { visible: row.chosen && !row.hovered; anchors.verticalCenter: parent.verticalCenter; rightPadding: 10
                    role: "labelLarge"; color: M3.Md.secondaryContainerInk; text: Lang.t("Enter") }
                M3.IconButton {
                    visible: row.hovered && row.item.kind !== "image"
                    icon: "keep"; selected: !!row.item.pin
                    tip: row.item.pin ? Lang.t("Unpin") : Lang.t("Pin")
                    onClicked: row.item.pin ? Clipboard.unpin(row.item.text) : Clipboard.pin(row.item.text)
                }
                M3.IconButton {
                    visible: row.hovered && !row.item.pin
                    icon: "close"
                    tip: Lang.t("Remove")
                    onClicked: Clipboard.remove(row.item.id)
                }
            }
        }
    }

    Item {
        x: 24; y: parent.height - 56
        width: parent.width - 48; height: 44
        opacity: root.shown(3)
        M3.Txt {
            anchors.verticalCenter: parent.verticalCenter
            role: "bodySmall"; color: M3.Md.surfaceVariantInk
            text: Lang.t("%1 entries, %2 pinned", Clipboard.entries.length, Clipboard.pins.length)
        }
        M3.Button {
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            visible: Clipboard.entries.length > 0
            variant: "text"; icon: "delete_sweep"
            text: Lang.t("Clear##history")
            onClicked: Clipboard.clear()
        }
    }
}
