import QtQuick
import QtQuick.Layouts
import qs.m3 as M3

// A slider row of the quick settings: a label and the value above, then a
// tonal round button (mute, say) and the expressive slider; `trail` takes
// one more control on the right. `alert` (muted) turns the button to the
// error container and squares it off.
ColumnLayout {
    id: sr
    property color ink: M3.Md.surfaceInk
    property color inkVar: M3.Md.surfaceVariantInk
    property string label: ""
    property string amount: ""
    property string icon: ""
    property string tip: ""
    property bool alert: false
    property bool dim: false
    property bool compact: false
    property real value: 0
    property alias trail: trailSlot.data
    signal press()
    signal moved(real v)
    spacing: 2
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 2; Layout.rightMargin: 4
        opacity: sr.dim ? 0.55 : 1
        M3.Txt { Layout.fillWidth: true; elide: Text.ElideRight; role: sr.compact ? "labelMedium" : "labelLarge"; color: sr.inkVar; text: sr.label }
        M3.Txt { role: sr.compact ? "labelMedium" : "labelLarge"; emphasized: true; color: sr.alert ? M3.Md.error : sr.ink; text: sr.amount }
    }
    RowLayout {
        Layout.fillWidth: true
        spacing: 10
        M3.Interactive {
            implicitWidth: sr.compact ? 40 : 48; implicitHeight: implicitWidth
            restRadius: sr.alert ? M3.Md.cornerM : implicitWidth / 2
            color: sr.alert ? M3.Md.errorContainer : M3.Md.secondaryContainer
            ink: sr.alert ? M3.Md.errorContainerInk : M3.Md.secondaryContainerInk
            tip: sr.tip
            enabled: !sr.dim
            opacity: sr.dim ? 0.4 : 1
            onClicked: sr.press()
            M3.Icon { anchors.centerIn: parent; name: sr.icon; size: sr.compact ? 20 : 24; filled: true
                color: sr.alert ? M3.Md.errorContainerInk : M3.Md.secondaryContainerInk }
        }
        M3.Slider {
            Layout.fillWidth: true
            trackHeight: sr.compact ? 24 : 40
            enabled: !sr.dim
            opacity: sr.dim ? 0.4 : 1
            value: sr.value
            onMoved: v => sr.moved(v)
        }
        Item { id: trailSlot; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height; visible: children.length > 0 }
    }
}
