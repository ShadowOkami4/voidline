import QtQuick
import qs.core
import qs.applets
import qs.services
import qs.widgets

// The full view of a bar widget, opened by clicking it in the bar.
PanelSurface {
    id: root

    anchor: Style.quickAnchor
    // Under (or over) the widget that was clicked; the panel host starts
    // after the frame.
    aimX: Shell.openedAt >= 0 ? Shell.openedAt - Style.frameWidth : -1
    // As wide as the widget wants (the long media card), at least 380.
    panelWidth: Math.max(380, (view.item ? view.item.implicitWidth : 0) + 44)
    panelHeight: view.height + 44 + (Shell.widgetSettings ? 44 : 0)

    WidgetView {
        id: view
        x: 22
        y: 22
        width: root.panelWidth - 44
        kind: Shell.widgetKind
        // Media: the card has its own line and lyrics (the chip's are its own).
        readonly property var bar: Widgets.barOptions(Shell.widgetKind)
        options: Shell.widgetKind === "media" ? Object.assign({}, bar, { line: bar.cardLine, lyrics: bar.cardLyrics }) : bar
        live: root.open
        opacity: root.shown(0)
    }

    // Down to where the widgets are set up; only after a right click.
    Pressable {
        visible: Shell.widgetSettings
        x: 14
        y: view.y + view.height + 12
        width: root.panelWidth - 28
        height: 42
        restRadius: Theme.cornerM
        pressedRadius: Theme.cornerS
        label: Lang.t("Widget settings")
        opacity: root.shown(1)
        onClicked: Shell.openSettings("widgets")
        Row {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "widgets"; size: 20; color: Theme.inkMuted }
            Label { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Widget settings"); color: Theme.inkMuted }
        }
    }
}
