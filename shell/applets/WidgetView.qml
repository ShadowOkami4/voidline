import QtQuick

// The full view of one widget kind, as the desktop and the bar's panel show it.
Loader {
    id: root

    property string kind: ""
    // False while nobody can see it (windows cover the desktop, the panel is
    // closed): widgets that read something stop reading.
    property bool live: true

    sourceComponent: kind === "system" ? system : (kind === "power" ? power : (kind === "phone" ? phone : null))

    Component { id: system; SystemLoad { live: root.live } }
    Component { id: power; PowerMode {} }
    Component { id: phone; PhoneWidget {} }
}
