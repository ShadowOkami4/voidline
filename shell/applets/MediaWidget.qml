import QtQuick
import qs.core
import qs.panels
import qs.services
import qs.widgets

// What is playing, with its buttons (the card from quick settings).
Item {
    id: root
    property var options: ({})

    implicitWidth: 380
    implicitHeight: Media.available ? card.implicitHeight : idle.implicitHeight

    MediaCard {
        id: card
        visible: Media.available
        width: parent.width
    }
    Row {
        id: idle
        visible: !Media.available
        spacing: 12
        MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "music_off"; size: 24; color: Theme.inkMuted }
        Label { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Nothing is playing"); color: Theme.inkMuted }
    }
}
