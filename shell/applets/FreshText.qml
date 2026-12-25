import QtQuick
import qs.m3 as M3

// A text that slides in when it changes (the sung line of the Playback widget).
M3.Txt {
    id: fr
    onTextChanged: arrive.restart()
    transform: Translate { id: shift }
    ParallelAnimation {
        id: arrive
        NumberAnimation { target: fr; property: "opacity"; from: 0; to: 1; duration: 260 }
        NumberAnimation { target: shift; property: "y"; from: 8; to: 0; duration: 320; easing.type: Easing.OutCubic }
    }
}
