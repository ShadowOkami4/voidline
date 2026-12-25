import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// A panel body placed inside the full-screen PanelHost. In attached styles
// (Voidline) it grows out of the bar with concave joins; in floating styles
// it is a rounded card that springs in from its anchor.
Item {
    id: root

    property bool open: false
    property string anchor: "top-right"
    property int panelWidth: 400
    property int panelHeight: 400
    default property alias content: body.data
    // The panel's card, for the screenshot picker (Capture.panelRegions).
    readonly property Item cardItem: card
    readonly property bool showing: progress > 0.001
    readonly property bool attached: Style.attachedPanels && anchor.startsWith("top")
    // Where the thing that opened it sits (x in this host, -1: nowhere in
    // particular): the panel then opens under or over it, kept on screen.
    property real aimX: -1
    readonly property bool aimed: aimX >= 0 && anchor !== "center"
    readonly property real edge: attached ? 0 : Style.panelGap
    readonly property real aimedX: Math.round(Math.max(edge, Math.min(width - panelWidth - edge, aimX - panelWidth / 2)))
    // Pushed against an edge it counts as a left or right panel (joins
    // the frame there).
    readonly property bool isRight: aimed ? aimedX >= width - panelWidth - edge - 0.5 : anchor.endsWith("right")
    readonly property bool isLeft: aimed ? aimedX <= edge + 0.5 : anchor.endsWith("left")
    readonly property bool isTop: anchor.startsWith("top")
    // An attached panel is part of the bar: the bar's colour (Settings >
    // Styles > Desktop). A floating one is a surface of its own, a little
    // see-through when the bar is glass.
    readonly property color fill: attached ? (M3.Md.barProtect ? Theme.surfaceContainerLow : M3.Md.barColor)
        : M3.Md.alpha(M3.Md.surfaceContainer, M3.Md.barTone === "glass" ? 0.86 : 1)
    // Chips and fields on it.
    readonly property color chip: attached ? M3.Md.barPal.chip : M3.Md.surfaceContainerHighest
    readonly property real r: Style.frameRadius

    property real progress: open ? 1 : 0
    Behavior on progress {
        NumberAnimation {
            duration: root.open ? Motion.spatial : Motion.effectsSlow
            easing.type: Easing.BezierSpline
            easing.bezierCurve: root.open ? Motion.spatialCurve : Motion.effectsSlowCurve
        }
    }

    // Opening: sections arrive one after the other. Give each one
    // `opacity: root.shown(n)` with a rising n (fractions are fine, up to 8).
    property real reveal: 0
    NumberAnimation { id: arrive; target: root; property: "reveal"; from: 0; to: 1; duration: Math.max(1, 800 * Motion.scale) }
    onOpenChanged: if (open) arrive.restart()
    function shown(step) {
        const t = Math.max(0, Math.min(1, (reveal - step * 0.075) / 0.4))
        return 1 - Math.pow(1 - t, 3)
    }

    anchors.fill: parent
    visible: showing

    // The host covers the work area, so (0, 0) is the corner just inside the
    // bar and frame.
    readonly property real px: aimed ? aimedX
        : anchor.endsWith("center") ? (width - panelWidth) / 2
        : isLeft ? (attached ? 0 : Style.panelGap)
        : width - panelWidth - (attached ? 0 : Style.panelGap)
    readonly property real py: anchor === "center" ? height * 0.16
        : (isTop ? (attached ? 0 : Style.panelGap) : height - Style.panelGap - panelHeight - Style.barRoom)

    Rectangle {
        id: card
        x: Style.snap(root.px)
        y: Style.snap(root.py) + (root.attached ? 0 : (root.isTop || root.anchor === "center" ? -1 : 1) * 24 * (1 - root.progress))
        width: Style.snap(root.panelWidth)
        height: Style.snap(root.attached ? root.panelHeight * Math.min(1.04, root.progress) : root.panelHeight)
        color: root.fill
        clip: true
        opacity: root.attached ? 1 : Math.min(1, root.progress * 1.6)
        scale: root.attached ? 1 : 0.94 + 0.06 * root.progress
        transformOrigin: root.anchor === "center" ? Item.Center
            : (root.isTop ? (root.isRight ? Item.TopRight : root.isLeft ? Item.TopLeft : Item.Top)
                : (root.isRight ? Item.BottomRight : root.isLeft ? Item.BottomLeft : Item.Bottom))

        radius: root.attached ? 0 : Theme.cornerXL
        bottomLeftRadius: root.attached && root.isLeft ? 0 : Theme.cornerXL
        bottomRightRadius: root.attached && root.isRight ? 0 : Theme.cornerXL
        border.width: root.attached ? 0 : 1
        border.color: M3.Md.alpha(M3.Md.outlineVariant, 0.6)

        // Swallow clicks so they do not close the panel.
        MouseArea { anchors.fill: parent }

        Item {
            id: body
            width: root.panelWidth
            height: root.panelHeight
            opacity: Math.max(0, root.progress * 1.5 - 0.5)
        }
    }

    // Joins (attached only): bar -> panel on each side, except where the panel
    // sits against the frame; there it joins the frame underneath instead.
    ConcaveJoin {
        visible: root.attached && !root.isLeft
        x: card.x - width
        y: card.y
        height: Math.min(root.r, card.height)
        corner: "tr"
        fill: root.fill
    }
    ConcaveJoin {
        visible: root.attached && !root.isRight
        x: card.x + card.width
        y: card.y
        height: Math.min(root.r, card.height)
        corner: "tl"
        fill: root.fill
    }
    ConcaveJoin {
        visible: root.attached && root.isLeft
        x: card.x
        y: card.y + card.height
        height: Math.min(root.r, card.height)
        corner: "tl"
        fill: root.fill
    }
    ConcaveJoin {
        visible: root.attached && root.isRight
        x: card.x + card.width - width
        y: card.y + card.height
        height: Math.min(root.r, card.height)
        corner: "tr"
        fill: root.fill
    }
}
