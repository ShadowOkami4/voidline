import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// The search field of the Windows taskbar: a tonal pill that opens the
// launcher, where typing searches apps, settings, files and sums.
Pressable {
    id: pill
    required property var screen
    width: 200
    height: Math.max(28, Style.taskCell - 8)
    restRadius: height / 2
    pressedRadius: height / 2
    color: M3.Md.barPal.chip
    tint: M3.Md.barPal.ink
    label: Lang.t("Search")
    onClicked: Shell.toggle("launcher", screen)
    Row {
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        MIcon { icon: "search"; size: 20; color: M3.Md.barPal.inkVar; anchors.verticalCenter: parent.verticalCenter }
        M3.Txt { role: "bodyMedium"; text: Lang.t("Search"); color: M3.Md.barPal.inkVar; anchors.verticalCenter: parent.verticalCenter }
    }
}
