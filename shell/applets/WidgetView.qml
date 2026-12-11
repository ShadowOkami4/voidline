import QtQuick

// The full view of one widget kind, as the desktop and the bar's panel show it.
Loader {
    id: root

    property string kind: ""
    // The kind's options, defaults filled in (Widgets.optionsFor).
    property var options: ({})
    // False while nobody can see it (windows cover the desktop, the panel is
    // closed): widgets that read something stop reading.
    property bool live: true

    readonly property var views: ({ system: system, power: power, phone: phone, clock: clock, weather: weather,
        media: media, calendar: agenda, battery: battery, network: network, sound: sound, timer: timer })
    sourceComponent: views[kind] ?? null

    Component { id: system; SystemLoad { live: root.live; options: root.options } }
    Component { id: power; PowerMode { options: root.options } }
    Component { id: phone; PhoneWidget { options: root.options } }
    Component { id: clock; ClockWidget { options: root.options } }
    Component { id: weather; WeatherWidget { options: root.options } }
    Component { id: media; MediaWidget { options: root.options } }
    Component { id: agenda; AgendaWidget { options: root.options } }
    Component { id: battery; BatteryWidget { options: root.options } }
    Component { id: network; NetworkWidget { options: root.options } }
    Component { id: sound; SoundWidget { options: root.options } }
    Component { id: timer; TimerWidget { options: root.options } }
}
