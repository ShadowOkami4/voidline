import Quickshell
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets
import qs.m3 as M3

// Voidline Settings, Starlight (0.4.2): Material 3 Expressive frame. A
// navigation drawer with the areas of Pages.areas (a rail on narrow
// windows), the page in a large rounded pane. Areas that hold several of
// the older pages show them as tabs until they get their own page. `page`
// stays an old page id, so "open Settings on page X" keeps working.
Window {
    id: window

    title: "Voidline Settings"
    flags: Qt.Window | Qt.FramelessWindowHint
    visible: true
    color: "transparent"
    width: 1180
    height: 800
    minimumWidth: 640
    minimumHeight: 520

    property alias page: state.page
    // For tests/page-shot.sh: the loaded page and the whole scrolling column.
    readonly property alias pageItem: content.item
    readonly property alias pageBody: detail
    property alias searchText: search.text
    // Follows Shell.settingsPage in both directions.
    QtObject { id: state; property string page: Shell.settingsPage; onPageChanged: Shell.settingsPage = page }
    property Item currentNav: null
    property bool jumpIn: false
    function focusPage() {
        const first = content.nextItemInFocusChain(true)
        if (first && first !== currentNav) first.forceActiveFocus(Qt.TabFocusReason)
    }
    Connections {
        target: Shell
        function onSettingsPageChanged() { if (state.page !== Shell.settingsPage) state.page = Shell.settingsPage }
        function onSettingsScrollAsked(where) { flick.contentY = Math.max(0, flick.contentHeight - flick.height) * Math.max(0, Math.min(1, where)) }
    }
    readonly property string wmName: Pages.wmName
    readonly property var pages: Pages.all
    readonly property var current: Pages.pageOf(Pages.aliases[page] ?? page) ?? pages[0]
    readonly property var area: Pages.areaOf(current.id)
    readonly property bool sub: area.pages[0] !== current.id
    // The tab last open in each area, so going back lands where you were.
    property var lastTab: ({})
    onCurrentChanged: { const t = Object.assign({}, lastTab); t[area.id] = current.id; lastTab = t }
    function openArea(a) { page = a.pages[0] }

    // Search: the older pages by name and keywords; a hit opens its area.
    readonly property string query: search.text.trim()
    readonly property var hits: {
        if (query.length === 0 || rail) return []
        // A page that now lives on another shows up once, as that page.
        const seen = {}
        return pages.filter(p => !p.section && (p.label + " " + p.hint + " " + p.words).toLowerCase().includes(query.toLowerCase()))
            .map(p => Pages.pageOf(Pages.aliases[p.id] ?? p.id) ?? p)
            .filter(p => seen[p.id] ? false : (seen[p.id] = true))
    }

    Component.onCompleted: Wallpapers.refresh()
    onVisibleChanged: if (!visible) Shell.settingsOpen = false

    readonly property bool rail: width < 1000
    readonly property bool expanded: visibility === Window.Maximized || visibility === Window.FullScreen
    // Settings tiles like any window; only a floating one draws its own
    // corners and has edges to drag.
    readonly property var wmWindow: Compositor.windows.find(w => w.title === title && w.appId === "org.quickshell") ?? null
    readonly property bool floating: !expanded && (wmWindow ? wmWindow.floating : false)
    function move() { if (floating) startSystemMove() }
    function toggleSize() {
        if (expanded) showNormal()
        else showMaximized()
    }
    function park() {
        if (!Config.experimentalMinimize) return
        const win = Compositor.windows.find(w => w.title === title && w.appId === "org.quickshell" && !w.minimized)
        if (win && Compositor.supported) Compositor.minimize(win.id)
        else showMinimized()
    }

    Rectangle {
        anchors.fill: parent
        color: M3.Md.surfaceContainer
        radius: !window.floating || (Compositor.name === "niri" && Config.desktop.managed) ? 0 : M3.Md.cornerXL
    }

    Shortcut { sequences: ["Ctrl+K", "Ctrl+F"]; onActivated: { if (window.rail) window.page = "home"; else search.forceActiveFocus() } }

    // Ask the compositor to resize so pointer grabs and scaling stay native.
    Repeater {
        model: !window.floating ? [] : [
            Qt.LeftEdge, Qt.RightEdge, Qt.TopEdge, Qt.BottomEdge,
            Qt.LeftEdge | Qt.TopEdge, Qt.RightEdge | Qt.TopEdge,
            Qt.LeftEdge | Qt.BottomEdge, Qt.RightEdge | Qt.BottomEdge
        ]
        MouseArea {
            required property int modelData
            readonly property bool side: !!(modelData & (Qt.LeftEdge | Qt.RightEdge))
            readonly property bool endEdge: !!(modelData & (Qt.TopEdge | Qt.BottomEdge))
            readonly property bool corner: side && endEdge
            z: 5
            width: corner ? 14 : side ? 6 : parent.width - 28
            height: corner ? 14 : endEdge ? 6 : parent.height - 28
            x: !side ? 14 : (modelData & Qt.LeftEdge) ? 0 : parent.width - width
            y: !endEdge ? 14 : (modelData & Qt.TopEdge) ? 0 : parent.height - height
            cursorShape: !corner ? (side ? Qt.SizeHorCursor : Qt.SizeVerCursor)
                : (modelData === (Qt.LeftEdge | Qt.TopEdge) || modelData === (Qt.RightEdge | Qt.BottomEdge))
                    ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
            onPressed: window.startSystemResize(modelData)
        }
    }

    // ---- navigation drawer / rail ------------------------------------------------
    Item {
        id: nav
        width: window.rail ? 96 : 300
        Behavior on width { NumberAnimation { duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
        height: parent.height

        // Headline: logo, name, version with the release name. Drags the window.
        Item {
            id: headline
            width: parent.width; height: 76
            MouseArea { anchors.fill: parent; onPressed: window.move(); onDoubleClicked: window.toggleSize() }
            LogoMark { id: logo; x: window.rail ? (parent.width - size) / 2 : 28; size: 32; anchors.verticalCenter: parent.verticalCenter }
            Column {
                visible: !window.rail
                anchors { left: logo.right; leftMargin: 12; verticalCenter: parent.verticalCenter }
                M3.Txt { role: "titleMedium"; text: Lang.t("Settings") }
                Row {
                    spacing: 3
                    M3.Txt { role: "labelMedium"; text: "Voidline " + Shell.version; color: M3.Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                    M3.Icon { name: "auto_awesome"; size: 13; filled: true; color: M3.Md.primary; anchors.verticalCenter: parent.verticalCenter }
                    M3.Txt { role: "labelMedium"; text: Shell.codename; color: M3.Md.surfaceVariantInk; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }

        // Search field (drawer only; the rail sends Ctrl+K to Home).
        Rectangle {
            id: searchBox
            visible: !window.rail
            x: 16; y: headline.height
            width: parent.width - 32; height: 56
            radius: search.activeFocus ? M3.Md.cornerL : height / 2
            Behavior on radius { NumberAnimation { duration: M3.Md.short4 } }
            color: M3.Md.surfaceContainerHighest
            M3.Icon { id: glass; x: 16; anchors.verticalCenter: parent.verticalCenter; name: "search"; color: M3.Md.surfaceVariantInk }
            TextInput {
                id: search
                anchors { left: glass.right; leftMargin: 12; right: clearBtn.left; rightMargin: 4; verticalCenter: parent.verticalCenter }
                color: M3.Md.surfaceInk
                selectionColor: M3.Md.primaryContainer
                font.family: M3.Md.font
                font.pixelSize: M3.Md.type.bodyLarge.size
                clip: true
                Keys.onEscapePressed: text = ""
                Keys.onReturnPressed: if (window.hits.length > 0) { window.page = window.hits[0].id; text = "" }
                Keys.onDownPressed: navFlick.contentItem.nextItemInFocusChain(true)?.forceActiveFocus()
                M3.Txt {
                    visible: search.text.length === 0
                    anchors.verticalCenter: parent.verticalCenter
                    role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("Search settings")
                }
            }
            M3.IconButton {
                id: clearBtn
                visible: search.text.length > 0
                anchors { right: parent.right; rightMargin: 8; verticalCenter: parent.verticalCenter }
                icon: "close"
                onClicked: search.text = ""
            }
        }

        Flickable {
            id: navFlick
            anchors { top: window.rail ? headline.bottom : searchBox.bottom; topMargin: window.rail ? 0 : 8; bottom: parent.bottom; left: parent.left; right: parent.right }
            contentHeight: navCol.height + 16
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { view: navFlick }
            QQC.ScrollBar.vertical: SettingsScrollBar {}

            Column {
                id: navCol
                x: window.rail ? 4 : 12
                width: navFlick.width - (window.rail ? 8 : 32)

                // Search results: the older pages, each with the area it is in.
                Repeater {
                    model: window.hits
                    M3.Interactive {
                        id: hit
                        required property var modelData
                        readonly property var hitArea: Pages.areaOf(modelData.id)
                        width: navCol.width; height: 64
                        restRadius: M3.Md.cornerL
                        onClicked: { window.page = modelData.id; search.text = "" }
                        Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
                        Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                        M3.Icon { id: hitIcon; x: 16; anchors.verticalCenter: parent.verticalCenter; name: hit.modelData.icon; color: M3.Md.surfaceVariantInk }
                        Column {
                            anchors { left: hitIcon.right; leftMargin: 12; right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            M3.Txt { width: parent.width; role: "labelLarge"; text: hit.modelData.label }
                            M3.Txt { width: parent.width; role: "bodySmall"; color: M3.Md.surfaceVariantInk
                                text: hit.hitArea.label === hit.modelData.label ? (hit.modelData.hint ?? "") : hit.hitArea.label }
                        }
                    }
                }
                M3.Txt {
                    visible: window.query.length > 0 && !window.rail && window.hits.length === 0
                    leftPadding: 16; topPadding: 12
                    role: "bodyMedium"; color: M3.Md.surfaceVariantInk
                    text: Lang.t("Nothing found")
                }

                // Areas, grouped.
                Repeater {
                    model: window.query.length > 0 && !window.rail ? [] : Pages.areas
                    Column {
                        id: group
                        required property var modelData
                        required property int index
                        width: navCol.width
                        Rectangle {
                            visible: group.index > 1
                            x: window.rail ? 20 : 16; width: parent.width - 2 * x; height: 1
                            color: M3.Md.outlineVariant
                        }
                        Item {
                            visible: group.modelData.title !== "" && !window.rail
                            width: parent.width; height: 44
                            M3.Txt { x: 16; anchors.verticalCenter: parent.verticalCenter; role: "titleSmall"; text: group.modelData.title; color: M3.Md.surfaceVariantInk }
                        }
                        Item { visible: window.rail && group.index > 1; width: 1; height: 8 }
                        Repeater {
                            model: group.modelData.items
                            M3.Interactive {
                                id: dest
                                required property var modelData
                                readonly property bool current: window.area.id === modelData.id
                                width: navCol.width; height: window.rail ? 64 : 56
                                showLayer: !window.rail
                                color: current && !window.rail ? M3.Md.secondaryContainer : "transparent"
                                ink: current ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
                                tip: window.rail ? modelData.label : ""
                                Behavior on color { ColorAnimation { duration: M3.Md.short3 } }
                                Component.onCompleted: if (current) window.currentNav = dest
                                onCurrentChanged: if (current) window.currentNav = dest
                                onClicked: {
                                    if (activeFocus) {
                                        if (window.area.id === modelData.id) window.focusPage()
                                        else window.jumpIn = true
                                    }
                                    window.openArea(modelData)
                                }
                                Keys.onUpPressed: nextItemInFocusChain(false).forceActiveFocus()
                                Keys.onDownPressed: nextItemInFocusChain(true).forceActiveFocus()
                                Keys.onPressed: e => { if (e.key === Qt.Key_F6) { window.focusPage(); e.accepted = true } }

                                // Drawer: icon and label in the pill.
                                M3.Icon {
                                    id: ic
                                    visible: !window.rail
                                    x: 16; anchors.verticalCenter: parent.verticalCenter
                                    name: dest.modelData.icon; filled: dest.current
                                    color: dest.current ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
                                }
                                M3.Txt {
                                    visible: !window.rail
                                    anchors { left: ic.right; leftMargin: 12; right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
                                    role: "labelLarge"; emphasized: dest.current
                                    text: dest.modelData.label
                                    color: dest.current ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk
                                }
                                // Rail: a small pill around the icon, the label under it.
                                Rectangle {
                                    id: railPill
                                    visible: window.rail
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 6; width: 56; height: 32; radius: 16
                                    color: dest.current ? M3.Md.secondaryContainer : M3.Md.alpha(M3.Md.surfaceInk, dest.hovered ? M3.Md.hoverOpacity : 0)
                                    M3.Icon { anchors.centerIn: parent; name: dest.modelData.icon; filled: dest.current
                                        color: dest.current ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                                }
                                M3.Txt {
                                    visible: window.rail
                                    anchors { top: railPill.bottom; topMargin: 4; horizontalCenter: parent.horizontalCenter }
                                    width: parent.width - 4; horizontalAlignment: Text.AlignHCenter
                                    role: "labelSmall"; emphasized: dest.current
                                    text: dest.modelData.label
                                    color: dest.current ? M3.Md.surfaceInk : M3.Md.surfaceVariantInk
                                }
                            }
                        }
                        Item { width: 1; height: 8 }
                    }
                }
            }
        }
    }

    // ---- page pane -------------------------------------------------------------------
    Rectangle {
        id: pane
        anchors { left: nav.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: 8; leftMargin: 0 }
        radius: M3.Md.cornerXL
        color: M3.Md.surface
        clip: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_F6 && window.currentNav) { window.currentNav.forceActiveFocus(Qt.TabFocusReason); event.accepted = true }
        }

        // Small top app bar: the area, window buttons; tonal once scrolled.
        Rectangle {
            id: appBar
            z: 10
            width: parent.width; height: 64
            topLeftRadius: M3.Md.cornerXL; topRightRadius: M3.Md.cornerXL
            readonly property bool lifted: flick.contentY > 4
            color: lifted ? M3.Md.surfaceContainer : M3.Md.surface
            Behavior on color { ColorAnimation { duration: M3.Md.medium2 } }
            MouseArea { anchors.fill: parent; onPressed: window.move(); onDoubleClicked: window.toggleSize() }
            // A detail page under an area (like the drawing tablet under
            // Devices) shows a back arrow and its own name.
            Row {
                x: window.sub ? 12 : 28; anchors.verticalCenter: parent.verticalCenter
                width: winButtons.x - x - 12
                spacing: 4
                M3.IconButton {
                    visible: window.sub
                    icon: "arrow_back"
                    tip: Lang.t("Back to %1", window.area.label)
                    onClicked: window.page = window.area.pages[0]
                }
                M3.Txt {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - (window.sub ? 52 : 0)
                    elide: Text.ElideRight
                    role: "titleLarge"
                    text: window.sub ? (window.current.label ?? "") : window.area.label
                }
            }
            Row {
                id: winButtons
                anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                spacing: 4
                M3.IconButton { icon: Config.dark ? "light_mode" : "dark_mode"; tip: Config.dark ? Lang.t("Light") : Lang.t("Dark"); onClicked: Config.dark = !Config.dark }
                M3.IconButton { icon: "remove"; visible: Config.experimentalMinimize; tip: Lang.t("Minimise"); onClicked: window.park() }
                M3.IconButton { icon: window.expanded ? "filter_none" : "crop_square"; tip: window.expanded ? Lang.t("Restore window") : Lang.t("Maximise"); onClicked: window.toggleSize() }
                M3.IconButton { icon: "close"; tip: Lang.t("Close"); onClicked: window.close() }
            }
        }

        // Tabs: the older pages an area still holds (primary tabs).
        Item {
            id: tabs
            z: 10
            anchors.top: appBar.bottom
            width: parent.width
            height: visible ? 48 : 0
            visible: false   // no tabs: every area is one page, details open as sub-pages
            Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: M3.Md.outlineVariant }
            Rectangle { anchors.fill: parent; color: appBar.color; z: -1 }
            Flickable {
                anchors.fill: parent
                contentWidth: tabRow.width
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                Row {
                    id: tabRow
                    x: 12
                    height: parent.height
                    Repeater {
                        model: window.area.pages
                        M3.Interactive {
                            id: tab
                            required property string modelData
                            readonly property var info: Pages.pageOf(modelData)
                            readonly property bool on: window.current.id === modelData
                            width: tabLabel.implicitWidth + 32; height: tabs.height
                            restRadius: 0
                            ink: on ? M3.Md.primary : M3.Md.surfaceInk
                            onClicked: window.page = modelData
                            Keys.onLeftPressed: nextItemInFocusChain(false).forceActiveFocus()
                            Keys.onRightPressed: nextItemInFocusChain(true).forceActiveFocus()
                            M3.Txt {
                                id: tabLabel
                                anchors.centerIn: parent
                                role: "titleSmall"
                                text: tab.info?.label ?? tab.modelData
                                color: tab.on ? M3.Md.primary : M3.Md.surfaceVariantInk
                            }
                            Rectangle {
                                visible: tab.on
                                anchors { bottom: parent.bottom; horizontalCenter: parent.horizontalCenter }
                                width: tabLabel.implicitWidth; height: 3
                                topLeftRadius: 3; topRightRadius: 3
                                color: M3.Md.primary
                            }
                        }
                    }
                }
            }
        }

        Flickable {
            id: flick
            anchors { top: tabs.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
            contentHeight: detail.implicitHeight + 48
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            SettingsWheel { id: flickWheel; view: flick }
            Keys.priority: Keys.AfterItem
            Keys.onPressed: event => flickWheel.pageKey(event)
            QQC.ScrollBar.vertical: SettingsScrollBar {}

            ColumnLayout {
                id: detail
                // A page keeps a readable width on big windows and stays in the middle.
                readonly property real room: flick.width - 56
                width: Math.min(room, 1200)
                x: 28 + (room - width) / 2
                y: 16
                spacing: 18

                // What the page is about (its old name, when it is a tab).
                M3.Txt {
                    visible: false
                    Layout.fillWidth: true
                    role: "bodyLarge"; color: M3.Md.surfaceVariantInk
                    text: window.current.hint ?? ""
                }

                Loader {
                    id: content
                    Layout.fillWidth: true
                    source: window.current.view
                    onSourceChanged: { flick.contentY = 0; through.restart() }
                    onLoaded: if (window.jumpIn) { window.jumpIn = false; Qt.callLater(window.focusPage) }
                    transformOrigin: Item.Top
                    // Fade through: the new page fades in and grows from 96 %.
                    ParallelAnimation {
                        id: through
                        NumberAnimation { target: content; property: "opacity"; from: 0; to: 1; duration: M3.Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasizedDecelerate }
                        NumberAnimation { target: content; property: "scale"; from: 0.96; to: 1; duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasizedDecelerate }
                    }
                }
            }
        }
    }
}
