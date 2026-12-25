import QtQuick
import qs.m3 as M3

// The line between groups in the shell's menus.
Item {
    width: parent ? parent.width : 100
    height: 13
    Rectangle { x: 16; anchors.verticalCenter: parent.verticalCenter; width: parent.width - 32; height: 1; color: M3.Md.outlineVariant }
}
