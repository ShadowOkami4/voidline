import QtQuick
import qs.core

Row {
    required property string monitor
    required property string zone
    anchors.verticalCenter: parent.verticalCenter
    visible: Style.clockZone === zone || Style.workspaceZone === zone
    spacing: Math.max(0, Math.min(32, Config.barPairGap))
    layoutDirection: Config.clockFirst ? Qt.LeftToRight : Qt.RightToLeft
    Loader {
        active: Style.clockZone === parent.zone
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: Clock { layout: Style.clockLayout }
    }
    Loader {
        active: Style.workspaceZone === parent.zone
        anchors.verticalCenter: parent.verticalCenter
        sourceComponent: Workspaces {
            outputName: monitor
            implicitHeight: Style.macos ? 22 : 28
        }
    }
}
