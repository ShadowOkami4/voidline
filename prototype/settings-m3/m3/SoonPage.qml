import QtQuick
import qs.widgets

// Destinations the prototype does not build.
Item {
    property bool scrolled: false
    Column {
        anchors.centerIn: parent
        width: Math.min(parent.width - 48, 420)
        spacing: 16
        Blob { anchors.horizontalCenter: parent.horizontalCenter; size: 112; lobes: 9; fill: Md.tertiaryContainer
            Icon { anchors.centerIn: parent; name: Proto.itemOf(Proto.page)?.icon ?? "construction"; size: 48; filled: true; color: Md.tertiaryContainerInk } }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "headlineSmall"; text: "Nicht Teil des Tests" }
        Txt { width: parent.width; horizontalAlignment: Text.AlignHCenter; role: "bodyMedium"; color: Md.surfaceVariantInk; wrapMode: Text.WordWrap; lineHeightMode: Text.ProportionalHeight; lineHeight: 1.1
            text: "Diese Seite gibt es in der neuen Gliederung nicht mehr." }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Button { variant: "tonal"; text: "Styles"; onClicked: Proto.page = "styles" }
            Button { text: "Info"; onClicked: Proto.page = "about" }
        }
    }
}
