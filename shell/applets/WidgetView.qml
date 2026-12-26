import QtQuick

// The full view of one widget kind, as the desktop and the bar's panel show it.
Loader {
    id: root

    property string kind: ""
    // The kind's options, defaults filled in (Widgets.optionsFor).
    property var options: ({})
    property Item backdrop: null
    property rect sampleArea: Qt.rect(0, 0, width, height)
    // False while nobody can see it (windows cover the desktop, the panel is
    // closed): widgets that read something stop reading.
    property bool live: true

    // How the card around it is shaped: the view's own radius (a pill is
    // round at the ends), or no card at all for views that stand free (the
    // big clocks).
    readonly property real cardRadius: item && item.cardRadius !== undefined ? item.cardRadius : 48
    readonly property bool bare: !!item && item.bare === true

    // The id of the desktop widget it draws, for views that keep what you
    // pick in them (the recording panel's source and sound).
    property string widgetId: ""

    readonly property var views: ({ clock: clock, storage: storage, system: system, weather: weather, media: media, record: record,
        calendar: agenda, month: month, network: small, sound: small, power: small, phone: small, timer: small, battery: small, notifs: notifs })
    sourceComponent: views[kind] ?? null

    Component { id: clock; ClockWidget { options: root.options || ({}); backdrop: root.backdrop; sampleArea: root.sampleArea; live: root.live === true } }
    Component { id: storage; StorageWidget { options: root.options || ({}); live: root.live === true } }
    Component { id: system; SystemLoad { options: root.options || ({}); live: root.live === true } }
    Component { id: weather; WeatherWidget { options: root.options || ({}) } }
    Component { id: media; MediaWidget { options: root.options || ({}); live: root.live === true; backdrop: root.backdrop } }
    Component { id: record; RecordWidget { options: root.options || ({}); live: root.live === true; widgetId: root.widgetId } }
    Component { id: agenda; AgendaWidget { options: root.options || ({}); live: root.live === true } }
    Component { id: month; MonthWidget { options: root.options || ({}); live: root.live === true } }
    Component { id: notifs; NotifsWidget { options: root.options || ({}); live: root.live === true } }
    Component { id: small; WSmall { kind: root.kind; options: root.options || ({}); live: root.live === true } }
}
