import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets

// One entry of a SegGroup: shaped colour icon, title, description, a trailing
// control, and optional full-width content underneath (`extra`).
Rectangle {
    id: root

    property string icon: ""
    property int hue: 0             // picks the icon colour family
    property int lobes: 0           // icon container shape, see Blob
    property string title: ""
    property string description: ""
    property bool clickable: false
    // A simple row delegates background taps to its only switch. The switch
    // stays the sole keyboard and accessibility target.
    readonly property var singleSwitch: slot.visibleChildren.length === 1 && slot.visibleChildren[0] instanceof Toggle
        && slot.visibleChildren[0].enabled && !below.visibleChildren.length ? slot.visibleChildren[0] : null
    property string appIcon: ""     // show an app icon instead (with appName as fallback letter)
    property string appName: ""
    property bool dimmed: false
    default property alias control: slot.data
    property alias extra: below.data
    signal clicked()

    // Repeaters and empty loaders are children too; only count real rows.
    readonly property var siblings: parent ? parent.visibleChildren.filter(c => c.height > 0) : []
    readonly property bool first: siblings.length > 0 && siblings[0] === root
    readonly property bool last: siblings.length > 0 && siblings[siblings.length - 1] === root
    readonly property int outer: Theme.cornerXL
    readonly property int inner: area.pressed ? Theme.cornerL : Theme.cornerXS

    // A screen reader hears the row's title and description as the
    // context of the switch or button in it; a clickable row is a button.
    Accessible.role: clickable ? Accessible.Button : Accessible.Grouping
    Accessible.name: title
    Accessible.description: description
    Accessible.focusable: clickable
    Accessible.focused: activeFocus
    onActiveFocusChanged: if (activeFocus) A11y.reveal(this)
    Accessible.onPressAction: if (clickable) root.clicked()
    activeFocusOnTab: clickable && visible
    Keys.onSpacePressed: event => { if (clickable) root.clicked(); event.accepted = clickable }
    Keys.onReturnPressed: event => { if (clickable) root.clicked(); event.accepted = clickable }

    Layout.fillWidth: true
    implicitHeight: layout.implicitHeight + 28
    color: Theme.surfaceContainerHigh
    topLeftRadius: first ? outer : inner
    topRightRadius: first ? outer : inner
    bottomLeftRadius: last ? outer : inner
    bottomRightRadius: last ? outer : inner
    Behavior on topLeftRadius { Spring {} }
    Behavior on topRightRadius { Spring {} }
    Behavior on bottomLeftRadius { Spring {} }
    Behavior on bottomRightRadius { Spring {} }

    Rectangle {
        anchors.fill: parent
        topLeftRadius: parent.topLeftRadius
        topRightRadius: parent.topRightRadius
        bottomLeftRadius: parent.bottomLeftRadius
        bottomRightRadius: parent.bottomRightRadius
        color: Theme.ink
        opacity: !area.enabled ? 0 : (area.pressed ? 0.12 : (area.containsMouse || root.activeFocus ? 0.06 : 0))
        Behavior on opacity { Fade {} }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.clickable || !!root.singleSwitch
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.clickable) root.clicked(); else if (root.singleSwitch) root.singleSwitch.toggled(!root.singleSwitch.checked)
    }

    ColumnLayout {
        id: layout
        x: 18
        y: 14
        width: parent.width - 36
        spacing: 0

        RowLayout {
            Layout.fillWidth: true
            spacing: 16

            // An app's own icon instead of the shaped symbol.
            AppIcon {
                visible: root.appIcon.length > 0 || root.appName.length > 0
                size: 42
                icon: root.appIcon
                name: root.appName
                opacity: root.dimmed ? 0.45 : 1
            }

            Item {
                visible: root.icon.length > 0
                implicitWidth: 42
                implicitHeight: 42
                Blob {
                    anchors.fill: parent
                    lobes: root.lobes
                    fill: Theme.hueContainer(root.hue)
                }
                MIcon {
                    anchors.centerIn: parent
                    icon: root.icon
                    size: 22
                    filled: true
                    color: Theme.hueInk(root.hue)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Label {
                    Layout.fillWidth: true
                    text: root.title
                    font.pixelSize: Theme.textTitle
                    font.weight: Font.DemiBold
                }
                Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: root.description
                    wrapMode: Text.Wrap
                    font.pixelSize: Theme.textLabel + 1
                    color: Theme.inkMuted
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
            // Always present, so it notices content that appears later; the
            // gap above it exists only while it has something to show.
            // When folded content is hidden, Qt keeps the layout's old height
            // for a nested layout, so the row would stay tall with nothing in
            // it: the height is taken from what is actually visible.
            readonly property bool showing: visibleChildren.some(c => c.implicitHeight > 0 || c.height > 0)
            Layout.fillWidth: true
            Layout.preferredHeight: showing ? implicitHeight : 0
            Layout.topMargin: showing ? 14 : 0
            spacing: 10
        }
    }
}
