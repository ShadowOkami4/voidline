import QtQuick
import qs.core

// M3 Expressive switch: the handle grows when on, stretches while pressed and
// carries a check or cross icon.
Item {
    id: root

    property bool checked: false
    // What a screen reader says; empty: the title of the row it sits in.
    property string label: ""
    signal toggled(bool checked)

    activeFocusOnTab: visible
    Keys.onSpacePressed: event => { toggled(!checked); event.accepted = true }
    Keys.onReturnPressed: event => { toggled(!checked); event.accepted = true }
    Accessible.role: Accessible.CheckBox
    Accessible.name: label.length > 0 ? label : A11y.contextOf(root)
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.focusable: true
    Accessible.focused: activeFocus
    onActiveFocusChanged: if (activeFocus) A11y.reveal(this)
    Accessible.onPressAction: toggled(!checked)
    Accessible.onToggleAction: toggled(!checked)

    implicitWidth: 52
    implicitHeight: 32

    // On glass (Theme.glassContext): a see-through track.
    property Item glassContext: null
    function findGlass() { glassContext = Theme.glassContext(this) }
    Component.onCompleted: findGlass()
    onParentChanged: findGlass()
    readonly property bool glass: !!glassContext && glassContext.widgetGlass.length > 0

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: root.checked ? (root.glass ? Theme.alpha(Theme.primary, 0.8) : Theme.primary)
            : (root.glass ? Theme.alpha(Theme.ink, 0.1) : Theme.surfaceContainerHighest)
        border.width: root.checked ? (root.glass ? 1 : 0) : (root.glass ? 1 : 2)
        border.color: root.glass ? Theme.alpha("#ffffff", 0.3) : Theme.outline
        Behavior on color { Tint {} }
    }

    Rectangle {
        visible: root.activeFocus
        anchors.fill: parent
        anchors.margins: -4
        radius: height / 2
        color: "transparent"
        border.width: 2
        border.color: Theme.primary
    }

    Rectangle {
        id: handle
        readonly property int size: area.pressed ? 28 : 24
        width: area.pressed ? size + 6 : size
        height: size
        radius: height / 2
        x: root.checked ? parent.width - width - 4 + (area.pressed ? 2 : 0) : 4 - (area.pressed ? 2 : 0)
        anchors.verticalCenter: parent.verticalCenter
        color: root.checked ? Theme.inkOnPrimary : Theme.outline
        Behavior on x { Spring {} }
        Behavior on width { Spring {} }
        Behavior on height { Spring {} }
        Behavior on color { Tint {} }

        MIcon {
            anchors.centerIn: parent
            icon: root.checked ? "check" : "close"
            size: 16
            color: root.checked ? Theme.primary : Theme.surfaceContainerHighest
        }
    }

    MouseArea {
        id: area
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled(!root.checked)
    }
}
