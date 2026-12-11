import QtQuick
import QtQuick.Layouts
import qs.core

// Picks one colour: a saturation/brightness field, a hue strip and a hex
// field. `value` is "#rrggbb"; `edited` gives the new one.
ColumnLayout {
    id: root

    property string value: "#8e6bff"
    signal edited(string value)

    spacing: 10

    // Hue, saturation and value of what is shown. Kept apart from `value`
    // so a grey (no hue of its own) keeps the hue it had while dragging.
    property real h: 0
    property real s: 1
    property real v: 1
    property bool own: false
    function load() {
        if (own) return
        const c = Qt.color(value)
        if (c.hsvHue >= 0) h = c.hsvHue
        s = c.hsvSaturation
        v = c.hsvValue
    }
    onValueChanged: { load(); if (!hex.activeFocus) hex.text = value }
    Component.onCompleted: load()
    function send() {
        own = true
        edited(String(Qt.hsva(h, s, v, 1)).substring(0, 7))
        own = false
    }

    // Saturation to the right, brightness upwards.
    Rectangle {
        id: field
        Layout.fillWidth: true
        implicitHeight: 150
        radius: Theme.cornerM
        color: Qt.hsva(root.h, 1, 1, 1)
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: "#ffffffff" }
                GradientStop { position: 1; color: "#00ffffff" }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            gradient: Gradient {
                GradientStop { position: 0; color: "#00000000" }
                GradientStop { position: 1; color: "#ff000000" }
            }
        }
        Rectangle {
            x: root.s * field.width - width / 2
            y: (1 - root.v) * field.height - height / 2
            width: 18
            height: 18
            radius: 9
            color: Qt.hsva(root.h, root.s, root.v, 1)
            border.width: 3
            border.color: "white"
        }
        MouseArea {
            anchors.fill: parent
            function pick(m) {
                root.s = Math.max(0, Math.min(1, m.x / width))
                root.v = Math.max(0, Math.min(1, 1 - m.y / height))
                root.send()
            }
            onPressed: m => pick(m)
            onPositionChanged: m => { if (pressed) pick(m) }
        }
    }

    // The hue strip.
    Rectangle {
        id: strip
        Layout.fillWidth: true
        implicitHeight: 18
        radius: 9
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0 / 6; color: "#ff0000" }
            GradientStop { position: 1 / 6; color: "#ffff00" }
            GradientStop { position: 2 / 6; color: "#00ff00" }
            GradientStop { position: 3 / 6; color: "#00ffff" }
            GradientStop { position: 4 / 6; color: "#0000ff" }
            GradientStop { position: 5 / 6; color: "#ff00ff" }
            GradientStop { position: 6 / 6; color: "#ff0000" }
        }
        Rectangle {
            x: root.h * strip.width - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 22
            height: 22
            radius: 11
            color: Qt.hsva(root.h, 1, 1, 1)
            border.width: 3
            border.color: "white"
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            function pick(m) {
                root.h = Math.max(0, Math.min(0.999, (m.x - 6) / strip.width))
                root.send()
            }
            onPressed: m => pick(m)
            onPositionChanged: m => { if (pressed) pick(m) }
        }
    }

    // Hex, for a colour you already know.
    RowLayout {
        spacing: 10
        Rectangle {
            implicitWidth: 40
            implicitHeight: 40
            radius: 20
            color: root.value
            border.width: 1
            border.color: Theme.outlineVariant
        }
        Rectangle {
            Layout.preferredWidth: 130
            implicitHeight: 40
            radius: 20
            color: Theme.surfaceContainerHighest
            border.width: hex.activeFocus ? 2 : 0
            border.color: Theme.primary
            TextInput {
                id: hex
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                verticalAlignment: TextInput.AlignVCenter
                font.family: "monospace"
                font.pixelSize: Theme.textBody
                color: Theme.ink
                selectByMouse: true
                maximumLength: 7
                text: root.value
                Accessible.name: Lang.t("Colour as hex")
                onEditingFinished: {
                    const t = text.trim().replace(/^#?/, "#")
                    if (/^#[0-9a-fA-F]{6}$/.test(t)) root.edited(t.toLowerCase())
                    else text = root.value
                }
            }
        }
    }
}
