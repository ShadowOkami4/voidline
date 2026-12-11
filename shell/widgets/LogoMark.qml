import QtQuick
import QtQuick.Effects
import qs.core

// The Voidline logo, in its colours or in one colour (`mono`, tinted with
// `tint` so it follows dark and light like the symbols around it).
Item {
    id: root
    property int size: 24
    property bool mono: false
    property color tint: Theme.ink

    implicitWidth: size
    implicitHeight: size

    Image {
        id: mark
        anchors.fill: parent
        source: Qt.resolvedUrl("../assets/" + (root.mono ? "voidline-logo-mono.png" : "voidline-logo.png"))
        // Pictures, not the SVG: Qt draws only SVG Tiny, without the
        // masks the logo is cut with.
        smooth: true
        mipmap: true
        visible: !root.mono
    }
    MultiEffect {
        anchors.fill: mark
        source: mark
        visible: root.mono
        colorization: 1
        colorizationColor: root.tint
    }
}
