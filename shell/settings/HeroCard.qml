import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets

// The large card at the top of a settings page: what the page is about and
// its state at a glance (Sound, Bluetooth, Network, Battery).
//
// `active` turns it from a quiet surface into the primary container, so the
// state reads from across the room. The shape behind the icon turns slowly
// while `busy` (searching, connecting).
Rectangle {
    id: root

    property string icon: ""
    property int lobes: 9
    property string title: ""
    property int titleSize: Theme.textHeadline + 2
    property string subtitle: ""
    property bool active: true
    property bool busy: false
    default property alias control: slot.data
    property alias extra: below.data

    readonly property color ink: active ? Theme.inkOnPrimaryContainer : Theme.ink
    readonly property color muted: active ? Theme.alpha(Theme.inkOnPrimaryContainer, 0.78) : Theme.inkMuted

    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight + 48
    radius: Theme.cornerXXL
    color: active ? Theme.primaryContainer : Theme.surfaceContainerHigh
    Behavior on color { ColorAnimation { duration: Motion.effects } }

    ColumnLayout {
        id: layout
        x: 24
        y: 24
        width: parent.width - 48
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: 20

            Item {
                implicitWidth: 76
                implicitHeight: 76
                Blob {
                    id: shape
                    anchors.fill: parent
                    lobes: root.lobes
                    fill: root.active ? Theme.primary : Theme.surfaceContainerHighest
                    RotationAnimator on rotation {
                        running: root.busy
                        from: 0
                        to: 360
                        duration: 6000
                        loops: Animation.Infinite
                    }
                }
                MIcon {
                    anchors.centerIn: parent
                    icon: root.icon
                    size: 36
                    filled: true
                    color: root.active ? Theme.inkOnPrimary : Theme.inkMuted
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    text: root.title
                    elide: Text.ElideRight
                    font.pixelSize: root.titleSize
                    font.weight: Font.Black
                    font.letterSpacing: root.titleSize > 40 ? -2 : -0.5
                    color: root.ink
                }
                Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.subtitle
                    wrapMode: Text.Wrap
                    color: root.muted
                }
            }

            Item {
                id: slot
                implicitWidth: childrenRect.width
                implicitHeight: childrenRect.height
                Layout.alignment: Qt.AlignVCenter
            }
        }

        ColumnLayout {
            id: below
            Layout.fillWidth: true
            Layout.topMargin: implicitHeight > 0 ? 20 : 0
            spacing: 12
        }
    }
}
