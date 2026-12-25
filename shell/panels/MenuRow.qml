import Quickshell.Widgets
import QtQuick
import qs.m3 as M3

// One row of the shell's small menus, as the prototype draws them
// (MenusMock): the whole row is the target, a symbol (or the app's own
// picture), the text, and on the right a hint, a chevron or nothing. The
// chosen row is a tonal pill.
M3.Interactive {
    id: row
    property string icon: ""
    property string image: ""
    property string text: ""
    property string trail: ""
    property bool on: false
    property bool chev: false
    // A check or radio mark in front (tray menus).
    property string mark: ""
    width: parent ? parent.width : 300
    height: 52
    restRadius: on ? 26 : M3.Md.cornerM
    pressedRadius: 10
    color: on ? M3.Md.secondaryContainer : "transparent"
    ink: on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
    Accessible.name: text

    Row {
        x: 16; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 16 - (tail.visible ? tail.width + 28 : 0) - (more.visible ? 40 : 12)
        spacing: 14
        M3.Icon { visible: row.mark !== ""; anchors.verticalCenter: parent.verticalCenter; name: row.mark; size: 20; color: M3.Md.primary }
        M3.Icon { visible: row.icon !== "" && row.image === ""; anchors.verticalCenter: parent.verticalCenter; name: row.icon; size: 22
            color: row.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
        IconImage { visible: row.image !== ""; anchors.verticalCenter: parent.verticalCenter; implicitSize: 22; source: row.image }
        M3.Txt {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x
            elide: Text.ElideRight
            role: "bodyLarge"; text: row.text
            color: row.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
        }
    }
    M3.Txt { id: tail; visible: row.trail !== ""; anchors.right: parent.right; anchors.rightMargin: 16; anchors.verticalCenter: parent.verticalCenter
        role: "labelLarge"; color: row.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk; text: row.trail }
    M3.Icon { id: more; visible: row.chev; anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
        name: "chevron_right"; size: 22; color: row.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
}
