import QtQuick
import qs.core

// Glass under a control inside a glass widget (Theme.glassContext): liquid,
// a slab that bends the wallpaper (over a Wallpaper Engine scene its
// renderer draws it), or frosted, a pane tinted with the control's colour.
// Hovered it bends more and catches the light; pressed it gives in from its
// rim and bends hardest.
Item {
    id: slab

    property Item context: null
    property color tint: Theme.primary
    property real radius: 0
    property bool hot: false
    property bool down: false
    // A selected or main control takes more of its colour.
    property real strength: 1

    readonly property string look: context ? context.widgetGlass : ""
    readonly property real tintAlpha: Math.min(0.85, (context && context.widgetTint !== undefined ? context.widgetTint : 0.32) * strength)

    property real give: down ? 2.5 : 0
    Behavior on give { Spring {} }
    property real bend: down ? 13 : (hot ? 9 : 6)
    Behavior on bend { Spring {} }

    WidgetCard {
        id: lens
        visible: slab.look === "liquid"
        anchors.fill: parent
        anchors.margins: slab.give
        radius: Math.max(0, Math.min(height / 2, slab.radius - slab.give))
        opts: ({ look: "liquid", outline: false, tone: Theme.hex(slab.tint) })
        tintAlpha: slab.tintAlpha
        refraction: slab.bend
        backdrop: visible && slab.context ? slab.context.widgetBackdrop : null
        live: slab.context ? slab.context.widgetLive !== false : true
    }

    // Frosted: the control's colour, see-through, over the frosted card.
    Rectangle {
        visible: slab.look === "glass"
        anchors.fill: parent
        anchors.margins: slab.give
        radius: Math.max(0, Math.min(height / 2, slab.radius - slab.give))
        color: Theme.alpha(slab.tint, Math.min(0.9, slab.tintAlpha * 1.5))
    }

    // The light it catches, and its rim.
    Rectangle {
        anchors.fill: parent
        anchors.margins: slab.give
        radius: Math.max(0, Math.min(height / 2, slab.radius - slab.give))
        opacity: slab.down ? 1 : (slab.hot ? 0.8 : 0.5)
        Behavior on opacity { NumberAnimation { duration: 160 } }
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.alpha("#ffffff", 0.2) }
            GradientStop { position: 0.5; color: Theme.alpha("#ffffff", 0.03) }
            GradientStop { position: 1; color: Theme.alpha("#ffffff", 0.08) }
        }
        border.width: 1
        border.color: Theme.alpha("#ffffff", slab.hot || slab.down ? 0.42 : 0.2)
        Behavior on border.color { ColorAnimation { duration: 160 } }
    }
}
