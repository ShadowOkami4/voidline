pragma Singleton
import QtQuick
import qs.core
import qs.compositor

QtObject {
    readonly property string policy: Config.gameModePolicy || (Config.gameMode ? "always" : "off")
    readonly property var focused: Compositor.focusedWindow
    // Always a plain true or false, also while the compositor is still starting.
    readonly property bool active: {
        if (policy === "always") return true
        if (policy !== "fullscreen" || typeof Compositor === "undefined" || !Compositor) return false
        return Array.from(Compositor.windows ?? []).some(w => !!w && !w.minimized && w.fullscreen === true)
    }
    function choose(value) {
        Config.gameModePolicy = value
        Config.gameMode = value === "always"
    }
}
