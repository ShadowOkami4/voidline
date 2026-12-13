import QtQuick
import qs.core
import qs.services

// The same scene at desktop and miniature scales. The host sets the frame budget.
Loader {
    id: live
    property string outputName: ""
    property bool paused: false
    property int limit: 120
    anchors.fill: parent
    active: Config.liveId.length > 0 && Config.screenWallpaper(live.outputName).length === 0
    asynchronous: true
    source: active ? "file://" + Config.liveDir + "/" + Config.liveId + "/wallpaper.qml" : ""

    // Wallpapers declare only the properties they use.
    function feed() {
        if (!item) return
        if ("theme" in item) item.theme = Qt.binding(() => ({
            dark: Theme.dark,
            primary: Theme.primary,
            secondary: Theme.secondary,
            tertiary: Theme.tertiary,
            primaryContainer: Theme.primaryContainer,
            tertiaryContainer: Theme.tertiaryContainer,
            surface: Theme.surface,
            ink: Theme.ink
        }))
        if ("options" in item) item.options = Qt.binding(() => Wallpapers.liveValues(Config.liveId))
        if ("paused" in item) item.paused = Qt.binding(() => live.paused)
    }

    // The clock: a timer instead of per-frame animation, so the wallpaper
    // redraws at the chosen rate rather than at the display refresh rate.
    property real last: 0
    Timer {
        interval: Math.round(1000 / Math.max(5, Math.min(live.limit, Config.liveFps)))
        repeat: true
        running: live.status === Loader.Ready && !live.paused && typeof live.item?.advance === "function"
        onRunningChanged: live.last = Date.now()
        onTriggered: {
            const now = Date.now()
            live.item?.advance(Math.min(0.25, (now - live.last) / 1000))
            live.last = now
        }
    }
    onLoaded: feed()
    onStatusChanged: if (status === Loader.Error) console.warn("live wallpaper", Config.liveId, "failed to load")
}
