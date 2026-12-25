import QtQuick
import qs.core
import qs.m3 as M3

// Give text and status symbols a predictable surface on a clear or custom bar.
Item {
    default property alias entries: groupRow.data
    property alias spacing: groupRow.spacing
    implicitWidth: groupRow.implicitWidth
    implicitHeight: groupRow.implicitHeight
    data: [
        Rectangle {
            visible: M3.Md.barProtect && groupRow.width > 0
            anchors.fill: parent
            anchors.leftMargin: -4
            anchors.rightMargin: -4
            radius: height / 2
            color: Theme.alpha(Theme.surfaceContainerLow, 0.92)
        },
        Row { id: groupRow }
    ]
}
