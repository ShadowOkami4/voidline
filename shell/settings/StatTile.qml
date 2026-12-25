import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.widgets

// One figure with a small label, for a row of facts under a HeroCard
// (battery health, power draw, signal, address...).
Rectangle {
    id: root

    property string icon: ""
    property int hue: 0
    property string value: ""
    property string label: ""

    Layout.fillWidth: true
    Layout.preferredWidth: 1
    implicitHeight: 104
    radius: Theme.cornerXL
    color: M3.Md.surfaceContainer

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 18
        spacing: 2

        MIcon {
            icon: root.icon
            size: 22
            filled: true
            color: M3.Md.accentInk(root.hue)
        }
        Item { Layout.fillHeight: true }
        Label {
            Layout.fillWidth: true
            text: root.value
            elide: Text.ElideRight
            font.pixelSize: Theme.textTitle + 4
            font.weight: Font.Bold
        }
        Label {
            Layout.fillWidth: true
            text: root.label
            elide: Text.ElideRight
            font.pixelSize: Theme.textLabel
            color: M3.Md.surfaceVariantInk
        }
    }
}
