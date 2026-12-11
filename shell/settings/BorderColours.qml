import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Own border colours for Hyprland: one to three for the focused window (a
// gradient at an angle when there are more), one for the others. A swatch
// picked is edited in the colour field underneath.
ColumnLayout {
    id: root
    spacing: 14

    readonly property var d: Config.desktop
    readonly property var list: WmConfig.borderList.map(c => "#" + c)
    // 0-2: a colour of the focused window, 3: the unfocused one.
    property int pick: 0
    readonly property string picked: pick === 3 ? String(d.borderInactive) : (list[Math.min(pick, list.length - 1)] ?? "#8e6bff")

    function setActive(i, c) {
        const l = list.slice()
        l[i] = c
        d.borderActive = l
    }

    // The gradient as it will look, at its angle.
    Rectangle {
        Layout.fillWidth: true
        implicitHeight: 28
        radius: 14
        clip: true
        color: root.list[0] ?? "#8e6bff"
        Rectangle {
            visible: root.list.length > 1
            anchors.centerIn: parent
            width: Math.hypot(parent.width, parent.height)
            height: width
            rotation: -root.d.borderAngle
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: root.list[0] ?? "#000" }
                GradientStop { position: root.list.length > 2 ? 0.5 : 1; color: root.list[1] ?? "#000" }
                GradientStop { position: 1; color: root.list[2] ?? root.list[1] ?? "#000" }
            }
        }
    }

    RowLayout {
        spacing: 10
        Label {
            text: Lang.t("Focused")
            color: Theme.inkMuted
            font.pixelSize: Theme.textLabel
        }
        Repeater {
            model: root.list
            Rectangle {
                id: swatch
                required property string modelData
                required property int index
                implicitWidth: 38
                implicitHeight: 38
                radius: 19
                color: modelData
                border.width: root.pick === index ? 3 : 1
                border.color: root.pick === index ? Theme.ink : Theme.outlineVariant
                Accessible.role: Accessible.Button
                Accessible.name: Lang.t("Colour %1").arg(index + 1)
                MouseArea { anchors.fill: parent; onClicked: root.pick = swatch.index }
            }
        }
        IconBtn {
            visible: root.list.length < 3
            icon: "add"
            size: 34
            iconSize: 20
            label: Lang.t("Add a colour")
            onClicked: { root.d.borderActive = root.list.concat([root.list[root.list.length - 1] ?? "#8e6bff"]); root.pick = root.list.length - 1 }
        }
        IconBtn {
            visible: root.list.length > 1
            icon: "remove"
            size: 34
            iconSize: 20
            label: Lang.t("Remove the colour")
            onClicked: {
                const l = root.list.slice()
                l.splice(root.pick < 3 ? root.pick : l.length - 1, 1)
                root.d.borderActive = l
                root.pick = Math.min(root.pick, l.length - 1)
            }
        }
        Item { Layout.fillWidth: true }
        Label {
            text: Lang.t("Others")
            color: Theme.inkMuted
            font.pixelSize: Theme.textLabel
        }
        Rectangle {
            implicitWidth: 38
            implicitHeight: 38
            radius: 19
            color: root.d.borderInactive
            border.width: root.pick === 3 ? 3 : 1
            border.color: root.pick === 3 ? Theme.ink : Theme.outlineVariant
            Accessible.role: Accessible.Button
            Accessible.name: Lang.t("Colour of unfocused windows")
            MouseArea { anchors.fill: parent; onClicked: root.pick = 3 }
        }
    }

    // The angle, when there is a gradient.
    RowLayout {
        visible: root.list.length > 1
        spacing: 12
        Label {
            text: Lang.t("Angle")
            color: Theme.inkMuted
            font.pixelSize: Theme.textLabel
        }
        ExpSlider {
            Layout.fillWidth: true
            implicitHeight: 30
            icon: "rotate_right"
            label: Lang.t("Gradient angle")
            value: root.d.borderAngle / 355
            onMoved: v => root.d.borderAngle = Math.round(v * 71) * 5
        }
        Label {
            Layout.preferredWidth: 40
            text: root.d.borderAngle + "°"
            color: Theme.primary
            font.weight: Font.Black
        }
    }

    ColourEdit {
        Layout.fillWidth: true
        value: root.picked
        onEdited: v => { if (root.pick === 3) root.d.borderInactive = v; else root.setActive(Math.min(root.pick, root.list.length - 1), v) }
    }
}
