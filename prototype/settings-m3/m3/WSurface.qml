import QtQuick

// The container of a desktop widget in the chosen look. Expressive: a solid
// tonal surface. Frosted: the same, see-through. Liquid glass (experimental):
// mostly clear, with a light rim and a sheen across the top.
Item {
    id: s
    property real radius: Md.cornerXL
    property color tone: Md.surfaceContainer
    default property alias content: inner.data
    readonly property string look: Proto.widgetLook
    Rectangle {
        anchors.fill: parent
        radius: s.radius
        color: s.look === "expressive" ? s.tone : s.look === "frosted" ? Md.alpha(s.tone, 0.7) : Md.alpha(s.tone, 0.10)
        border.width: s.look === "liquid" ? 2 : 0
        border.color: Md.alpha("#FFFFFF", 0.55)
        Behavior on color { ColorAnimation { duration: Md.medium2 } }
        Rectangle {   // liquid: sheen
            visible: s.look === "liquid"
            anchors.fill: parent; anchors.margins: 1.5
            radius: s.radius - 1.5
            gradient: Gradient {
                GradientStop { position: 0; color: Md.alpha("#FFFFFF", 0.30) }
                GradientStop { position: 0.45; color: Md.alpha("#FFFFFF", 0.04) }
                GradientStop { position: 1; color: Md.alpha("#FFFFFF", 0.16) }
            }
        }
    }
    Item { id: inner; anchors.fill: parent }
}
