import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Popup stack on the primary screen, as the prototype draws it (HintsMock):
// cards 460 wide, the newest of each app open; further ones of the same app
// fold into one card with the count, which opens them. The window only
// exists while there is something to show.
PanelWindow {
    id: popups

    readonly property bool atTop: Style.notificationAnchor.startsWith("top")

    anchors { top: popups.atTop; bottom: !popups.atTop; right: true }
    margins { top: Style.panelGap; bottom: Style.panelGap + Style.barRoom; right: Style.panelGap }
    implicitWidth: 460
    implicitHeight: Math.max(1, list.contentHeight)
    color: "transparent"
    visible: Notifs.popups.length > 0 && Shell.panel !== "quick"
    WlrLayershell.namespace: "voidline-notifications"
    WlrLayershell.layer: WlrLayer.Overlay
    // Only so a reply can be typed; it takes the keyboard when clicked into.
    WlrLayershell.keyboardFocus: Notifs.held.length > 0 ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // Apps whose folded popups were opened.
    property var unfolded: []
    onVisibleChanged: if (!visible) unfolded = []
    // "n:<id>" for a card, "g:<app>" for the fold of an app's older ones.
    readonly property var keys: {
        const out = [], seen = {}, rest = {}
        for (const n of Notifs.popups) {
            const app = Notifs.appTitle(n)
            if (!seen[app] || unfolded.includes(app)) { seen[app] = true; out.push("n:" + n.id) }
            else if (!rest[app]) { rest[app] = 1; out.push("g:" + app) }
            else rest[app]++
        }
        counts = rest
        return out
    }
    property var counts: ({})

    ListView {
        id: list
        anchors.fill: parent
        spacing: 8
        interactive: false
        verticalLayoutDirection: popups.atTop ? ListView.TopToBottom : ListView.BottomToTop
        // Follows the popups one by one, so each slides in and out on its own.
        model: KeyedModel { keys: popups.keys }

        add: Transition {
            ParallelAnimation {
                Spring { property: "x"; from: 80; to: 0; duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve }
                Fade { property: "opacity"; from: 0; to: 1 }
            }
        }
        remove: Transition {
            ParallelAnimation {
                Spring { property: "x"; to: 120; duration: Motion.spatialFast }
                Fade { property: "opacity"; to: 0 }
            }
        }
        displaced: Transition { Spring { properties: "y"; duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve } }

        delegate: Item {
            id: row
            required property string key
            readonly property bool fold: key.startsWith("g:")
            readonly property string app: fold ? key.slice(2) : ""
            // Kept after the notification leaves, while it slides out.
            property var modelData: fold ? null : (Notifs.list.find(n => "n:" + n.id === key) ?? null)
            onModelDataChanged: if (modelData) kept = modelData
            property var kept: null
            width: list.width
            height: fold ? 92 : card.implicitHeight
            visible: fold || !!kept

            NotificationCard {
                id: card
                visible: !row.fold
                width: parent.width
                notification: row.kept
                border.width: 1
                border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)
                onDismissed: if (row.kept) Notifs.dismissPopup(row.kept.id)
            }
            // older ones of one app: a card on a little stack
            Item {
                visible: row.fold
                anchors.fill: parent
                Rectangle { x: 24; y: 16; width: parent.width - 48; height: 76; radius: 28; color: M3.Md.surfaceContainerHigh; opacity: 0.6 }
                Rectangle { x: 12; y: 8; width: parent.width - 24; height: 76; radius: 30; color: M3.Md.surfaceContainerHigh; opacity: 0.85 }
                M3.Interactive {
                    width: parent.width; height: 76
                    restRadius: 32; pressedRadius: 24
                    color: M3.Md.surfaceContainer; ink: M3.Md.surfaceInk
                    border.width: 1; border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)
                    Accessible.name: Lang.t("Show all")
                    onClicked: popups.unfolded = popups.unfolded.concat([row.app])
                    Row {
                        x: 20; anchors.verticalCenter: parent.verticalCenter
                        spacing: 10
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: row.app }
                        M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; color: M3.Md.surfaceVariantInk
                            text: "·  " + ((popups.counts[row.app] || 1) === 1 ? Lang.t("1 more") : Lang.t("%1 more", popups.counts[row.app])) }
                    }
                    Rectangle {
                        anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
                        width: 40; height: 40; radius: 20; color: M3.Md.surfaceContainerHighest
                        M3.Icon { anchors.centerIn: parent; name: "expand_more"; size: 22 }
                    }
                }
            }
        }
    }
}
