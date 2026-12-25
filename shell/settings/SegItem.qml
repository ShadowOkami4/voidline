import QtQuick
import QtQuick.Layouts
import qs.core
import qs.widgets
import qs.m3 as M3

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
    readonly property int outer: M3.Md.cornerL
    readonly property int inner: area.pressed ? M3.Md.cornerM : M3.Md.cornerXS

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
    implicitHeight: Math.max(description.length > 0 ? 72 : 56, layout.implicitHeight + 24)
    color: M3.Md.surfaceContainer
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
        color: M3.Md.surfaceInk
        opacity: !area.enabled ? 0 : (area.pressed ? M3.Md.pressOpacity : (area.containsMouse || root.activeFocus ? M3.Md.hoverOpacity : 0))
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
        x: 16
        // A binding, not an anchor: a released anchor leaves y at its last
        // value, which drew rows with content below on top of the page.
        y: below.showing ? 12 : Math.round((parent.height - height) / 2)
        width: parent.width - 32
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
                implicitWidth: 40
                implicitHeight: 40
                Blob {
                    anchors.fill: parent
                    lobes: root.lobes
                    fill: M3.Md.accent(root.hue)
                }
                M3.Icon {
                    anchors.centerIn: parent
                    name: root.icon
                    size: 22
                    filled: true
                    color: M3.Md.accentInk(root.hue)
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                M3.Txt {
                    Layout.fillWidth: true
                    role: "bodyLarge"
                    text: root.title
                }
                M3.Txt {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    role: "bodyMedium"
                    text: root.description
                    wrapMode: Text.Wrap
                    lineHeightMode: Text.ProportionalHeight
                    lineHeight: 1
                    color: M3.Md.surfaceVariantInk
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
