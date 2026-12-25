import QtQuick
import qs.core
import qs.m3 as M3
import qs.widgets

// The record button: a red cookie that turns into a rounded stop square.
M3.Interactive {
    id: rb
    property bool rec: false
    property real size: 72
    width: size; height: size
    color: "transparent"; showLayer: false
    tip: rec ? Lang.t("Stop recording") : Lang.t("Record")
    Blob { anchors.centerIn: parent; size: rb.size; lobes: rb.rec ? 0 : 9; depth: 0.06; fill: rb.rec ? M3.Md.error : M3.Md.errorContainer
        Behavior on fill { ColorAnimation { duration: M3.Md.medium2 } } }
    Rectangle { anchors.centerIn: parent; width: rb.size * (rb.rec ? 0.32 : 0.36); height: width; radius: rb.rec ? rb.size * 0.07 : width / 2
        color: rb.rec ? M3.Md.errorInk : M3.Md.error
        Behavior on radius { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.OutBack } } }
}
