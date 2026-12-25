import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets
import qs.m3 as M3

// M3 Expressive segmented list: related items sit in one group with a 2px gap.
// The group's outer corners are large and the inner ones small; SegItem works
// out its own corners from its position.
ColumnLayout {
    id: root

    property string title: ""
    default property alias items: body.data

    Layout.fillWidth: true
    spacing: 8

    // Starlight: the title in Title Small, primary, like M3 list headers.
    M3.Txt {
        Layout.leftMargin: 16
        Layout.fillWidth: true
        visible: root.title.length > 0
        role: "titleSmall"
        text: root.title
        color: M3.Md.primary
    }

    ColumnLayout {
        id: body
        Layout.fillWidth: true
        spacing: 2
    }
}
