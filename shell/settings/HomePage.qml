import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.compositor
import qs.core
import qs.services
import qs.widgets
import qs.m3 as M3

// Home (Starlight): your wallpaper with the greeting and a search that finds
// single pages, what needs a look, the live state with one quick action
// each, and every area with what is set there now.
ColumnLayout {
    id: page
    spacing: 28

    readonly property int hour: new Date().getHours()
    readonly property string greeting: hour < 5 ? Lang.t("Good night") : hour < 12 ? Lang.t("Good morning") : hour < 18 ? Lang.t("Good afternoon") : Lang.t("Good evening")
    readonly property int screenCount: Math.max(1, Compositor.outputs.length)
    readonly property string screensText: screenCount === 1 ? Lang.t("1 screen") : Lang.t("%1 screens", screenCount)
    readonly property string user: Quickshell.env("USER") || ""
    readonly property bool wide: width >= 720
    // Set once the rendered preview of an engine wallpaper turns out missing.
    property bool previewMissing: false
    Connections { target: Config; function onWallpaperChanged() { page.previewMissing = false } }

    // The wallpaper picture: an image file, or a Wallpaper Engine item's
    // rendered preview (with its workshop preview as fallback).
    readonly property string wallPicture: {
        const w = Config.wallpaper || ""
        if (w.startsWith("engine:")) {
            const parts = w.slice(7).split("|")
            const id = parts[0].split("/").pop()
            return page.previewMissing || !id ? (parts[1] || "") : Quickshell.env("HOME") + "/.config/voidline/previews/" + id + ".png"
        }
        return /\.(png|jpe?g|webp|bmp|gif)$/i.test(w) ? w : ""
    }

    // Suggestions from the current state, most pressing first; one you
    // close stays gone while Settings is open.
    property var dismissed: []
    readonly property var tips: {
        const out = []
        if (Battery.available && !Battery.charging && Battery.percent <= 20)
            out.push({ id: "battery", icon: "battery_alert", title: Lang.t("Battery at %1 %", Battery.percent), text: Lang.t("Plug in the charger."), action: Lang.t("Energy"), go: "power", accent: 4 })
        if (!Audio.available)
            out.push({ id: "audio", icon: "no_sound", title: Lang.t("No audio output"), text: Lang.t("Pick a device in Sound."), action: Lang.t("Open"), go: "sound", accent: 5 })
        const silent = Bt.connected.find(d => Bt.audioMissing(d))
        if (silent)
            out.push({ id: "btsilent", icon: "headset_off", title: Lang.t("%1 has no sound", silent.name), text: Lang.t("It is linked, but no audio arrives."), action: Lang.t("Open"), go: "bluetooth", accent: 0 })
        if (Bt.message)
            out.push({ id: "btmsg", icon: "bluetooth_disabled", title: "Bluetooth", text: Bt.message, action: Lang.t("Open"), go: "bluetooth", accent: 0 })
        if (Network.available && !Network.connected)
            out.push({ id: "net", icon: "wifi_off", title: Lang.t("No network"), text: Lang.t("Not connected to a network."), action: Lang.t("Connect"), go: "network", accent: 2 })
        if (Config.screenOffAfter === 0)
            out.push({ id: "screen", icon: "desktop_access_disabled", title: Lang.t("Screen never turns off"), text: Lang.t("Without a time limit the monitor stays on when you are away."), action: Lang.t("Set times"), go: "power", accent: 4 })
        if (!Config.wallpaperColors)
            out.push({ id: "colours", icon: "palette", title: Lang.t("Colours from your wallpaper"), text: Lang.t("Let your wallpaper pick the colour scheme."), action: Lang.t("Show"), go: "colours", accent: 2 })
        if (page.screenCount > 1)
            out.push({ id: "displays", icon: "monitor", title: Lang.t("%1 screens found", page.screenCount), text: Lang.t("Drag them to where they stand on your desk."), action: Lang.t("Arrange"), go: "display", accent: 3 })
        return out.filter(t => !dismissed.includes(t.id))
    }

    // Search over every page (names, hints and keywords).
    readonly property var hits: Pages.find(search.text)

    // Every area with what is set there now.
    function now(id) {
        const btName = Bt.connected.length > 0 ? Bt.connected[0].name : ""
        switch (id) {
        case "styles": return (({ voidline: "Voidline", windows: "Windows", macos: "macOS" })[Config.style] ?? Config.style)
            + (Config.style === "windows" ? " · " + (Config.winVariant === "pills" ? Lang.t("Pill groups") : Lang.t("Taskbar"))
               : Config.style === "macos" ? " · " + (Config.macDockAutoHide ? Lang.t("Dock hides") : Lang.t("Dock")) : "")
        case "colours": {
            const w = Config.wallpaper || ""
            const name = w.startsWith("engine:") ? "Wallpaper Engine" : w ? w.split("/").pop().replace(/\.[^.]+$/, "") : (Theme.dark ? Lang.t("Dark") : Lang.t("Light"))
            const style = ({ tonal: Lang.t("Tonal"), vibrant: Lang.t("Vibrant"), expressive: Lang.t("Expressive"), neutral: Lang.t("Neutral") })[Config.colorStyle] ?? ""
            return name + (style ? " · " + style : "")
        }
        case "windows": return Pages.wmName
        case "network": return Network.label
        case "devices": return !Bt.available ? Lang.t("Bluetooth unavailable") : !Bt.on ? Lang.t("Bluetooth is off") : btName || Lang.t("Bluetooth is on")
        case "sound": return !Audio.available ? Lang.t("No audio output")
            : (Audio.sink ? page.deviceName(Audio.sink) + " · " : "") + (Audio.muted ? Lang.t("Muted") : Math.round(Audio.volume * 100) + " %")
        case "displays": return page.screensText
        case "games": return Games.steam.length > 0 ? Lang.t("%1 games", Games.steam.length) : Lang.t("Game mode, library")
        case "power": return Battery.available ? Battery.percent + " %" + (Battery.charging ? " · " + Lang.t("Charging") : "") : Lang.t("Mains power")
        case "account": return page.user
        case "about": return "Voidline " + Shell.version + " · ✦ " + Shell.codename
        }
        return ""
    }
    function deviceName(n) {
        const d = n.description || n.nickname || n.name || ""
        const screen = d.match(/\[([^\]]+)\]\s*$/)
        if (screen) return screen[1]
        const t = d.replace(/\s+(Analog|Digital|Pro)\s+(Stereo|Mono|Surround[\s0-9.]*)(\s*\([^)]*\))?\s*$/i, "").replace(/\s+Audio CODEC/i, "").trim()
        return /^built-in audio$/i.test(t) ? Lang.t("Onboard") : t
    }
    readonly property var areas: {
        const out = []
        let n = 0
        for (const g of Pages.areas) for (const a of g.items) {
            if (a.id === "home") continue
            out.push(Object.assign({ accent: n % 6, lobes: [8, 5, 4, 9, 0, 6][n % 6] }, a))
            n++
        }
        return out
    }

    // ---- hero: your wallpaper, the greeting and search on it ----
    Rectangle {
        id: hero
        Layout.fillWidth: true
        implicitHeight: page.wide ? 280 : 240
        radius: M3.Md.cornerXXL
        color: M3.Md.primaryContainer
        layer.enabled: true
        layer.effect: M3.RoundMask { radius: hero.radius }
        Image {
            id: heroImage
            onStatusChanged: if (status === Image.Error && (Config.wallpaper || "").startsWith("engine:")) page.previewMissing = true
            anchors.fill: parent
            source: page.wallPicture ? "file://" + page.wallPicture : ""
            sourceSize.width: 1400
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
        }
        Rectangle {
            anchors.fill: parent
            visible: heroImage.status === Image.Ready
            gradient: Gradient {
                GradientStop { position: 0; color: M3.Md.alpha(M3.Md.scrim, 0.15) }
                GradientStop { position: 1; color: M3.Md.alpha(M3.Md.scrim, 0.7) }
            }
        }
        Column {
            readonly property color ink: heroImage.status === Image.Ready ? "#FFFFFF" : M3.Md.primaryContainerInk
            id: heroText
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 28 }
            spacing: 20
            Column {
                width: parent.width
                M3.Txt { width: parent.width; role: page.wide ? "displayMedium" : "displaySmall"; emphasized: true; color: heroText.ink
                    text: page.greeting }
                M3.Txt { role: "titleMedium"; color: heroText.ink; opacity: 0.85
                    text: Lang.t("What do you want to set up?") }
            }
            M3.SearchBar {
                id: search
                width: Math.min(parent.width, 720)
                placeholder: Lang.t("Search, e.g. monitor, pill, lock, colour")
                onAccepted: if (page.hits.length) Shell.openSettings(page.hits[0].id)
                onDown: if (results.count) results.itemAt(0).forceActiveFocus()
            }
        }
    }

    // ---- search results ----
    M3.ListGroup {
        Layout.fillWidth: true
        visible: search.text.trim().length > 0
        title: page.hits.length ? Lang.t("%1 found · Enter opens the first", page.hits.length) : Lang.t("Nothing found")
        Repeater {
            id: results
            model: page.hits
            M3.ListItem {
                required property var modelData
                required property int index
                readonly property var inArea: Pages.areaOf(modelData.id)
                icon: modelData.icon; accent: index % 6; lobes: modelData.lobes ?? 4
                headline: modelData.label
                supporting: (inArea.label !== modelData.label ? inArea.label + " · " : "") + (modelData.hint ?? "")
                chevron: true
                onClicked: Shell.openSettings(modelData.id)
                Keys.onUpPressed: index === 0 ? search.input.forceActiveFocus() : results.itemAt(index - 1).forceActiveFocus()
                Keys.onDownPressed: if (index < results.count - 1) results.itemAt(index + 1).forceActiveFocus()
            }
        }
    }

    // ---- suggestions ----
    ColumnLayout {
        visible: search.text === "" && page.tips.length > 0
        Layout.fillWidth: true
        spacing: 12
        M3.Txt { Layout.leftMargin: 4; role: "titleMedium"; text: Lang.t("Suggestions for you") }
        Flow {
            id: tipFlow
            Layout.fillWidth: true
            spacing: 12
            readonly property int cols: page.wide ? Math.min(3, page.tips.length) : 1
            Repeater {
                model: page.tips
                Rectangle {
                    id: tc
                    required property var modelData
                    required property int index
                    width: (tipFlow.width - tipFlow.spacing * (tipFlow.cols - 1)) / tipFlow.cols
                    height: 196
                    radius: M3.Md.cornerXL
                    color: index === 0 ? M3.Md.tertiaryContainer : M3.Md.surfaceContainerHigh
                    readonly property color ink: index === 0 ? M3.Md.tertiaryContainerInk : M3.Md.surfaceInk
                    Blob { x: 20; y: 20; size: 44; lobes: [8, 5, 4][tc.index % 3]; fill: tc.index === 0 ? M3.Md.tertiary : M3.Md.accent(tc.modelData.accent)
                        M3.Icon { anchors.centerIn: parent; name: tc.modelData.icon; size: 22; filled: true; color: tc.index === 0 ? M3.Md.tertiaryInk : M3.Md.accentInk(tc.modelData.accent) } }
                    M3.IconButton { anchors { right: parent.right; top: parent.top; margins: 12 } icon: "close"; tip: Lang.t("Hide"); content: tc.ink
                        onClicked: page.dismissed = page.dismissed.concat([tc.modelData.id]) }
                    Column {
                        x: 20; y: 72
                        width: parent.width - 40
                        M3.Txt { width: parent.width; role: "titleMedium"; emphasized: true; text: tc.modelData.title; color: tc.ink }
                        M3.Txt { width: parent.width; role: "bodyMedium"; text: tc.modelData.text; color: tc.ink; opacity: 0.85; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                    }
                    M3.Button { anchors { left: parent.left; bottom: parent.bottom; leftMargin: 20; bottomMargin: 16 } variant: tc.index === 0 ? "filled" : "tonal"; text: tc.modelData.action
                        onClicked: Shell.openSettings(tc.modelData.go) }
                }
            }
        }
    }

    // ---- every area with its current state ----
    ColumnLayout {
        visible: search.text === ""
        Layout.fillWidth: true
        spacing: 12
        M3.Txt { Layout.leftMargin: 4; role: "titleMedium"; text: Lang.t("All areas") }
        Grid {
            id: areaGrid
            Layout.fillWidth: true
            columns: width >= 1100 ? 4 : width >= 640 ? 2 : 1
            spacing: 8
            Repeater {
                id: areaRep
                model: page.areas
                M3.Interactive {
                    id: at
                    required property var modelData
                    required property int index
                    readonly property int col: index % areaGrid.columns
                    readonly property int row: Math.floor(index / areaGrid.columns)
                    readonly property int rows: Math.ceil(page.areas.length / areaGrid.columns)
                    readonly property string state: page.now(modelData.id) || (Pages.pageOf(modelData.pages[0])?.hint ?? "")
                    width: (areaGrid.width - areaGrid.spacing * (areaGrid.columns - 1)) / areaGrid.columns
                    height: 88
                    // The grid's outer corners round large, inner ones small.
                    readonly property real big: M3.Md.cornerXL
                    readonly property real small: M3.Md.cornerS
                    restRadius: small
                    pressedRadius: small
                    topLeftRadius: hovered ? big : (row === 0 && col === 0 ? big : small)
                    topRightRadius: hovered ? big : (row === 0 && col === areaGrid.columns - 1 ? big : small)
                    bottomLeftRadius: hovered ? big : (row === rows - 1 && col === 0 ? big : small)
                    bottomRightRadius: hovered ? big : ((row === rows - 1 && col === areaGrid.columns - 1) || index === page.areas.length - 1 ? big : small)
                    Behavior on topLeftRadius { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    Behavior on topRightRadius { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    Behavior on bottomLeftRadius { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    Behavior on bottomRightRadius { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                    color: M3.Md.surfaceContainer
                    onClicked: Shell.openSettings(modelData.pages[0])
                    Keys.onRightPressed: if (index < page.areas.length - 1) areaRep.itemAt(index + 1).forceActiveFocus()
                    Keys.onLeftPressed: if (index > 0) areaRep.itemAt(index - 1).forceActiveFocus()
                    Keys.onDownPressed: if (index + areaGrid.columns < page.areas.length) areaRep.itemAt(index + areaGrid.columns).forceActiveFocus()
                    Keys.onUpPressed: if (index - areaGrid.columns >= 0) areaRep.itemAt(index - areaGrid.columns).forceActiveFocus()
                    Blob { x: 20; anchors.verticalCenter: parent.verticalCenter; size: 48; lobes: at.modelData.lobes; fill: M3.Md.accent(at.modelData.accent)
                        M3.Icon { anchors.centerIn: parent; name: at.modelData.icon; size: 24; filled: true; color: M3.Md.accentInk(at.modelData.accent) } }
                    Column {
                        x: 84
                        width: parent.width - 84 - 48
                        anchors.verticalCenter: parent.verticalCenter
                        M3.Txt { width: parent.width; role: "titleMedium"; text: at.modelData.label }
                        Row {
                            width: parent.width
                            spacing: 6
                            Row {   // the colour area shows the scheme itself
                                visible: at.modelData.id === "colours"
                                spacing: -4
                                anchors.verticalCenter: parent.verticalCenter
                                Repeater { model: [M3.Md.primary, M3.Md.secondary, M3.Md.tertiary]
                                    Rectangle { required property color modelData; width: 14; height: 14; radius: 7; color: modelData; border.width: 2; border.color: M3.Md.surfaceContainer } }
                            }
                            M3.Txt { width: parent.width - (at.modelData.id === "colours" ? 40 : 0); role: "bodyMedium"; color: M3.Md.surfaceVariantInk; text: at.state }
                        }
                    }
                    M3.Icon { anchors { right: parent.right; rightMargin: 20; verticalCenter: parent.verticalCenter } name: "chevron_right"; color: M3.Md.surfaceVariantInk; opacity: at.hovered ? 1 : 0.5 }
                }
            }
        }
    }
}
