import QtQuick

// Segmented button (single select): outlined, 40 dp, fully round ends; the
// selected segment fills with secondary container and shows a check mark.
// Left/Right move between segments.
Row {
    id: g
    property var options: []       // [{ id, label, icon? }]
    property var value
    property bool fill: false      // stretch to the given width
    signal picked(var id)
    height: 40
    // With fill, each segment gets what its label (and the check mark,
    // which is always counted) needs, and the rest is shared evenly.
    // Short of room, only the chosen segment keeps its mark and the
    // padding shrinks, so the words still fit.
    property var naturals: []
    property var tights: []
    function note(i, w, t) {
        const n = naturals.slice(); n[i] = w; naturals = n
        const m = tights.slice(); m[i] = t; tights = m
    }
    function sum(a) { return a.slice(0, options.length).reduce((s, w) => s + (w || 0), 0) }
    readonly property real natural: sum(naturals)
    readonly property real tightNatural: sum(tights)
    readonly property bool tight: fill && natural > 0 && width < natural
    Repeater {
        id: rep
        model: g.options
        Interactive {
            id: b
            required property var modelData
            required property int index
            readonly property bool on: g.value === modelData.id
            readonly property bool firstOne: index === 0
            readonly property bool lastOne: index === g.options.length - 1
            height: g.height
            // Label + room for the icon or check (18 + 8) + padding.
            readonly property real need: label.implicitWidth + 26 + 32
            readonly property real tightNeed: label.implicitWidth + (on ? 26 : 0) + 24
            onNeedChanged: g.note(index, need, tightNeed)
            onTightNeedChanged: g.note(index, need, tightNeed)
            Component.onCompleted: g.note(index, need, tightNeed)
            width: !g.fill ? content.implicitWidth + 32
                : g.natural <= 0 ? g.width / g.options.length
                : !g.tight ? need + (g.width - g.natural) / g.options.length
                : g.width >= g.tightNatural ? tightNeed + (g.width - g.tightNatural) / g.options.length
                : tightNeed * g.width / g.tightNatural
            restRadius: 0
            topLeftRadius: firstOne ? 20 : 0; bottomLeftRadius: firstOne ? 20 : 0
            topRightRadius: lastOne ? 20 : 0; bottomRightRadius: lastOne ? 20 : 0
            color: on ? Md.secondaryContainer : "transparent"
            ink: on ? Md.secondaryContainerInk : Md.surfaceInk
            Behavior on color { ColorAnimation { duration: Md.short3 } }
            onClicked: g.picked(modelData.id)
            Keys.onLeftPressed: if (index > 0) rep.itemAt(index - 1).forceActiveFocus()
            Keys.onRightPressed: if (index < g.options.length - 1) rep.itemAt(index + 1).forceActiveFocus()
            // Outline: drawn per segment, the shared edge once.
            Rectangle {
                anchors.fill: parent
                anchors.rightMargin: b.lastOne ? 0 : -1
                radius: 0
                topLeftRadius: b.topLeftRadius; bottomLeftRadius: b.bottomLeftRadius
                topRightRadius: b.topRightRadius; bottomRightRadius: b.bottomRightRadius
                color: "transparent"
                border.width: 1
                border.color: Md.outline
            }
            Row {
                id: content
                anchors.centerIn: parent
                spacing: 8
                Icon {
                    visible: b.on || (!!b.modelData.icon && !g.tight)
                    name: b.on ? "check" : (b.modelData.icon ?? "")
                    size: 18
                    color: b.on ? Md.secondaryContainerInk : Md.surfaceInk
                    anchors.verticalCenter: parent.verticalCenter
                }
                Txt { id: label; text: b.modelData.label; role: "labelLarge"
                    width: Math.min(implicitWidth, b.width - (g.tight ? 16 : 24) - (parent.children[0].visible ? 26 : 0)); elide: Text.ElideRight; color: b.on ? Md.secondaryContainerInk : Md.surfaceInk; anchors.verticalCenter: parent.verticalCenter }
            }
        }
    }
}
