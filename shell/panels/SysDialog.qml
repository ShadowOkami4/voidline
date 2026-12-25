import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// The frame the system's questions share (password, open with, pairing), as
// the prototype draws them (DialogsMock): 540 wide, round 40, a shaped
// symbol, the question as a headline, a line of text, then only what is
// needed to answer it. The buttons go last, at the bottom right.
Rectangle {
    id: dlg
    default property alias body: col.data
    property string icon: ""
    property int lobes: 9
    property color fill: M3.Md.primaryContainer
    property color ink: M3.Md.primaryContainerInk
    property string title: ""
    property string text: ""

    width: 540
    height: col.height + 64
    radius: 40
    color: M3.Md.surfaceContainerHigh

    // grows in from the middle, the symbol a moment later
    property real t: 0
    Component.onCompleted: t = 1
    Behavior on t { NumberAnimation { duration: Motion.spatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve } }
    scale: 0.9 + 0.1 * t
    opacity: Math.min(1, t * 2)

    // clicks on the card never reach the scrim behind it
    MouseArea { anchors.fill: parent; acceptedButtons: Qt.AllButtons }

    Column {
        id: col
        x: 32; y: 32
        width: parent.width - 64
        spacing: 18
        Blob {
            size: 64; lobes: dlg.lobes; fill: dlg.fill
            scale: 0.5 + 0.5 * dlg.t
            M3.Icon { anchors.centerIn: parent; name: dlg.icon; size: 32; filled: true; color: dlg.ink }
        }
        M3.Txt { width: parent.width; wrapMode: Text.WordWrap; role: "headlineSmall"; text: dlg.title }
        M3.Txt { visible: text !== ""; width: parent.width; wrapMode: Text.WordWrap; role: "bodyLarge"; color: M3.Md.surfaceVariantInk; text: dlg.text; textFormat: Text.PlainText }
    }
}
