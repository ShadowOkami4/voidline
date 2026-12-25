import QtQuick
import qs.core
import qs.m3 as M3

// M3 Expressive connected button group for tabs: the buttons sit 2 px
// apart, round at the outer ends and only slightly round where they meet;
// the chosen one turns fully round in secondary container. Each option:
// { id, label, icon?, n? (a count after the label) }. For the full screens
// (games, wallpapers), on a picture as much as on a sheet.
Row {
    id: g
    property var options: []
    property var value
    property int size: 52                 // the buttons' height
    property real alpha: 0.75             // see-through over a picture
    property string role: "titleMedium"
    signal picked(var id)
    spacing: 2
    Repeater {
        model: g.options
        M3.Interactive {
            id: b
            required property var modelData
            required property int index
            readonly property bool on: g.value === modelData.id
            readonly property real outer: g.size / 2
            readonly property real inner: M3.Md.cornerS
            height: g.size
            width: row.implicitWidth + (g.size >= 52 ? 40 : 32)
            // the chosen one round all over; the others round at the group's ends
            // squarer while pressed, as every M3 button
            property real lead: pressed ? M3.Md.cornerM : on || index === 0 ? outer : inner
            property real tail: pressed ? M3.Md.cornerM : on || index === g.options.length - 1 ? outer : inner
            restRadius: on ? outer : inner
            topLeftRadius: lead; bottomLeftRadius: lead
            topRightRadius: tail; bottomRightRadius: tail
            Behavior on lead { NumberAnimation { duration: M3.Md.short4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
            Behavior on tail { NumberAnimation { duration: M3.Md.short4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
            color: on ? M3.Md.secondaryContainer : M3.Md.alpha(M3.Md.surfaceContainerHigh, g.alpha)
            ink: on ? M3.Md.secondaryContainerInk : M3.Md.surfaceInk
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData.label
            Accessible.selected: on
            onClicked: g.picked(modelData.id)
            Row {
                id: row
                anchors.centerIn: parent
                spacing: 8
                M3.Icon {
                    visible: b.on || !!b.modelData.icon
                    anchors.verticalCenter: parent.verticalCenter
                    name: b.on ? "check" : b.modelData.icon || ""
                    size: g.size >= 52 ? 22 : 20
                    color: b.ink
                }
                M3.Txt { anchors.verticalCenter: parent.verticalCenter; role: g.role; text: b.modelData.label; color: b.ink }
                M3.Txt {
                    visible: b.modelData.n !== undefined && b.modelData.n >= 0
                    anchors.verticalCenter: parent.verticalCenter
                    role: g.role; text: String(b.modelData.n ?? "")
                    color: b.on ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
                    opacity: 0.7
                }
            }
        }
    }
}
