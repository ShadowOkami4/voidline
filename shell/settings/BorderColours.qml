import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Own border colours for Hyprland, for the focused window and for the
// others: one to three colours each (a gradient at an angle when there are
// more). The swatch picked is edited in the colour field underneath.
ColumnLayout {
    id: root
    property int maxColours: 3
    spacing: 16

    readonly property var d: Config.desktop
    readonly property var focusedList: WmConfig.borderList.map(c => "#" + c)
    readonly property var othersList: WmConfig.othersList.map(c => "#" + c)
    // Which colour is edited: { group: "focused" | "others", index }.
    property string group: "focused"
    property int index: 0
    function listOf(g) { return g === "focused" ? focusedList : othersList }
    readonly property string picked: { const l = listOf(group); return l[Math.min(index, l.length - 1)] ?? "#8e6bff" }

    function store(g, l) {
        if (g === "focused") d.borderActive = l
        else { d.borderOthers = l; d.borderInactive = l[0] }
    }
    function setColour(c) {
        const l = listOf(group).slice()
        l[Math.min(index, l.length - 1)] = c
        store(group, l)
    }

    component Side: Rectangle {
        id: side
        property string group
        property string title
        readonly property var list: root.listOf(group)
        readonly property int angle: group === "focused" ? root.d.borderAngle : root.d.borderOthersAngle
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        implicitHeight: col.implicitHeight + 28
        radius: Theme.cornerL
        color: M3.Md.surfaceContainerHigh

        ColumnLayout {
            id: col
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 12

            RowLayout {
                spacing: 12
                // A tiny window with this border.
                Item {
                    implicitWidth: 64
                    implicitHeight: 44
                    Rectangle { anchors.fill: parent; anchors.margins: 3; radius: 7; color: M3.Md.surfaceContainerLow }
                    GradientFrame {
                        anchors.fill: parent
                        colors: side.list.length > root.maxColours ? [side.list[0], side.list[side.list.length - 1]] : side.list
                        angle: side.angle
                        line: 3
                        radius: 10
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    Label { text: side.title; font.weight: Font.Bold }
                    Label {
                        text: side.list.length > 1 ? Lang.t("Gradient, %1°").arg(side.angle) : Lang.t("One colour")
                        color: M3.Md.surfaceVariantInk
                        font.pixelSize: Theme.textLabel
                    }
                }
            }

            RowLayout {
                spacing: 8
                Repeater {
                    model: side.list
                    Rectangle {
                        id: swatch
                        required property string modelData
                        required property int index
                        readonly property bool current: root.group === side.group && root.index === index
                        implicitWidth: 36
                        implicitHeight: 36
                        radius: current ? 12 : 18
                        color: modelData
                        border.width: current ? 3 : 1
                        border.color: current ? M3.Md.surfaceInk : M3.Md.outlineVariant
                        Behavior on radius { Spring {} }
                        Accessible.role: Accessible.Button
                        Accessible.name: side.title + " " + Lang.t("Colour %1").arg(index + 1)
                        MouseArea { anchors.fill: parent; onClicked: { root.group = side.group; root.index = swatch.index } }
                    }
                }
                IconBtn {
                    visible: side.list.length < root.maxColours
                    icon: "add"
                    size: 32
                    iconSize: 18
                    label: Lang.t("Add a colour")
                    onClicked: {
                        root.store(side.group, side.list.concat([side.list[side.list.length - 1]]))
                        root.group = side.group
                        root.index = side.list.length - 1
                    }
                }
                IconBtn {
                    visible: side.list.length > 1
                    icon: "remove"
                    size: 32
                    iconSize: 18
                    label: Lang.t("Remove the colour")
                    onClicked: {
                        const l = side.list.slice()
                        const at = root.group === side.group ? Math.min(root.index, l.length - 1) : l.length - 1
                        l.splice(at, 1)
                        root.store(side.group, l)
                        if (root.group === side.group) root.index = Math.min(root.index, l.length - 1)
                    }
                }
            }

            ExpSlider {
                visible: side.list.length > 1
                Layout.fillWidth: true
                implicitHeight: 28
                icon: "rotate_right"
                label: side.title + " " + Lang.t("Gradient angle")
                value: side.angle / 355
                onMoved: v => {
                    const a = Math.round(v * 71) * 5
                    if (side.group === "focused") root.d.borderAngle = a
                    else root.d.borderOthersAngle = a
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 12
        Side { group: "focused"; title: Lang.t("Focused window") }
        Side { group: "others"; title: Lang.t("Other windows") }
    }

    ColourEdit {
        Layout.fillWidth: true
        value: root.picked
        onEdited: v => root.setColour(v)
    }
}
