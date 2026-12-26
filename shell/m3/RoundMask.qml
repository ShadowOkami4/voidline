import QtQuick
import QtQuick.Effects
import QtQuick.Window
import qs.core

// Rounded clipping for a layered item (Item.clip only cuts square):
//   layer.enabled: true; layer.effect: RoundMask { radius: Md.cornerXL }
MultiEffect {
    id: m
    property real radius: 0
    maskEnabled: true
    maskThresholdMin: 0.5
    maskSpreadAtMin: 1
    maskSource: shape
    Rectangle { id: shape; width: m.width; height: m.height; radius: m.radius; visible: false; layer.enabled: true; antialiasing: true
        // As sharp as what it cuts when that is drawn enlarged.
        layer.textureSize: Theme.layerSize(m, Screen.devicePixelRatio); layer.smooth: true }
}
