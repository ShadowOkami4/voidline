import Quickshell
import Quickshell.Widgets
import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// The menu of a tray icon (Discord, Steam, ...), as the prototype draws it
// (MenusMock): the app on top, whole rows, the chosen one as a tonal pill.
// Submenus open in place with a back button instead of flying out sideways.
PanelSurface {
    id: root

    open: Shell.panel === "tray" && !!Shell.trayItem
    anchor: Style.quickAnchor
    // Under (or over) the icon that was clicked.
    aimX: Shell.openedAt >= 0 ? Shell.openedAt - Style.frameWidth : -1
    panelWidth: 340
    panelHeight: column.implicitHeight + 24

    readonly property var item: Shell.trayItem
    // Submenus entered so far; the last one is on show.
    property var trail: []
    onOpenChanged: trail = []
    onItemChanged: trail = []

    QsMenuOpener {
        id: opener
        menu: root.trail.length > 0 ? root.trail[root.trail.length - 1] : (root.item ? root.item.menu : null)
    }
    readonly property var entries: opener.children ? opener.children.values : []

    Column {
        id: column
        x: 12
        y: 12
        width: parent.width - 24
        spacing: 2

        // the app, or the submenu with a way back
        Item {
            width: parent.width; height: 60
            opacity: root.shown(0)
            Row {
                x: root.trail.length > 0 ? 4 : 14; anchors.verticalCenter: parent.verticalCenter
                spacing: 12
                M3.IconButton {
                    visible: root.trail.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "arrow_back"; variant: "tonal"
                    tip: Lang.t("Back")
                    onClicked: root.trail = root.trail.slice(0, -1)
                }
                Rectangle {
                    visible: root.trail.length === 0
                    width: 40; height: 40; radius: 12
                    color: M3.Md.surfaceContainerHighest
                    IconImage { anchors.centerIn: parent; implicitSize: 26; source: root.item ? root.item.icon : "" }
                }
                M3.Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: column.width - 80
                    elide: Text.ElideRight
                    role: "titleMedium"
                    text: root.trail.length > 0 ? root.trail[root.trail.length - 1].text.replace(/_/g, "")
                        : (root.item ? (root.item.tooltipTitle || root.item.title || root.item.id) : "")
                }
            }
        }

        M3.Txt {
            visible: root.entries.length === 0
            width: parent.width
            topPadding: 6; bottomPadding: 14
            horizontalAlignment: Text.AlignHCenter
            role: "bodyMedium"; color: M3.Md.surfaceVariantInk
            text: root.item && root.item.hasMenu ? Lang.t("Loading…") : Lang.t("This icon has no menu")
        }

        Repeater {
            model: root.entries
            Item {
                id: entry
                required property var modelData
                required property int index
                width: column.width
                height: modelData.isSeparator ? 13 : 52
                opacity: root.shown(1 + index * 0.3)
                MenuSep { visible: entry.modelData.isSeparator }
                MenuRow {
                    visible: !entry.modelData.isSeparator
                    // Menus mark keyboard shortcuts with an underscore.
                    text: entry.modelData.text.replace(/_/g, "")
                    image: entry.modelData.icon
                    mark: entry.modelData.buttonType === QsMenuButtonType.None ? ""
                        : entry.modelData.checkState === Qt.Checked
                            ? (entry.modelData.buttonType === QsMenuButtonType.RadioButton ? "radio_button_checked" : "check_box")
                            : (entry.modelData.buttonType === QsMenuButtonType.RadioButton ? "radio_button_unchecked" : "check_box_outline_blank")
                    chev: entry.modelData.hasChildren
                    enabled: entry.modelData.enabled
                    onClicked: {
                        if (entry.modelData.hasChildren) root.trail = root.trail.concat([entry.modelData])
                        else { entry.modelData.triggered(); Shell.close() }
                    }
                }
            }
        }
    }
}
