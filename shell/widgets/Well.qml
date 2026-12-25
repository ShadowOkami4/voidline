import QtQuick
import qs.core

// A passive surface inside a widget (a track, a bar's groove, a chip): its
// solid colour on a card, a faint see-through pane on glass
// (Theme.glassContext).
Rectangle {
    id: root
    property color solid: Theme.surfaceContainerHighest
    property Item glassContext: null
    function findGlass() { glassContext = Theme.glassContext(this) }
    Component.onCompleted: findGlass()
    onParentChanged: findGlass()
    readonly property bool glass: !!glassContext && glassContext.widgetGlass.length > 0

    color: glass ? Theme.alpha(Theme.ink, 0.08) : solid
    border.width: glass ? 1 : 0
    border.color: Theme.alpha("#ffffff", 0.1)
    Behavior on color { Tint {} }
}
