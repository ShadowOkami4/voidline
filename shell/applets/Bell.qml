import QtQuick
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The notifications bell: a dot in the primary colour while there are
// notifications. Opens quick settings, where they are listed.
Pressable {
    id: bell
    required property var screen
    property int size: 32
    width: size
    height: size
    tint: M3.Md.barPal.ink
    selected: Shell.panel === "quick"
    label: Lang.t("Notifications") + (Notifs.list.length ? ", " + Notifs.list.length : "")
    onClicked: Shell.toggle("quick", screen)
    MIcon {
        anchors.centerIn: parent
        icon: "notifications"
        size: 20
        color: M3.Md.barPal.ink
    }
    Rectangle {
        visible: Notifs.list.length > 0
        x: bell.width / 2 + 2; y: bell.height / 2 - 12
        width: 10; height: 10; radius: 5
        color: M3.Md.primary
        border.width: 2
        border.color: M3.Md.barPal.bg
    }
}
