import Quickshell
import QtQuick
import QtQuick.Controls as QQC
import QtQuick.Layouts
import qs.core
import qs.compositor
import qs.services
import qs.widgets

// Voidline Settings, Material 3 Expressive list-detail layout: categories with
// shaped colour icons on the left, the selected page in a large rounded pane
// on the right. Every control writes straight to Config.
Window {
    id: window

    title: "Voidline Settings"
    flags: Qt.Window | Qt.FramelessWindowHint
    visible: true
    color: "transparent"
    width: 1080
    height: 760
    minimumWidth: 820
    minimumHeight: 520

    property alias page: state.page
    // Follows Shell.settingsPage in both directions: a click in the list must
    // not stop "open Settings on page X" from working afterwards.
    QtObject { id: state; property string page: Shell.settingsPage; onPageChanged: Shell.settingsPage = page }
    // Keyboard: the sidebar entry of the open page, and whether a page chosen
    // from the keyboard takes the focus once it is loaded. F6 switches sides.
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
    readonly property var current: pages.find(p => p.id === page) ?? pages[1]
    readonly property var shown: {
        const q = search.text.trim().toLowerCase()
        let hue = 0
        const all = pages.map(p => p.section ? p : Object.assign({ hue: hue++ }, p))
        return q.length === 0 ? all : all.filter(p => !p.section && (p.label + " " + p.hint + " " + p.words).toLowerCase().includes(q))
    }
    Component.onCompleted: Wallpapers.refresh()
    onVisibleChanged: if (!visible) Shell.settingsOpen = false

    readonly property bool expanded: visibility === Window.Maximized || visibility === Window.FullScreen
    function toggleSize() {
        if (expanded) showNormal()
        else showMaximized()
    }
    function park() {
        // Wayland compositors may ignore a native minimize request.
        const win = Compositor.windows.find(w => w.title === title && w.appId === "org.quickshell" && !w.minimized)
        if (win && Compositor.supported) Compositor.minimize(win.id)
        else showMinimized()
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.surface
        // The managed Niri window rule already clips to the focus ring.
        radius: window.expanded || (Compositor.name === "niri" && Config.desktop.managed) ? 0 : Theme.cornerXL
    }

    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 60
        Row {
            anchors { left: parent.left; leftMargin: 24; verticalCenter: parent.verticalCenter }
            spacing: 12
            MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "settings"; size: 25; color: Theme.primary }
            Label {
                anchors.verticalCenter: parent.verticalCenter
                text: Lang.t("Settings")
                font.pixelSize: 22
                font.weight: Font.Bold
            }
        }
        MouseArea {
            anchors.fill: parent
            onPressed: window.startSystemMove()
            onDoubleClicked: window.toggleSize()
        }
        Row {
            anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter }
            spacing: 6
            IconBtn { icon: "remove"; label: Lang.t("Minimise"); onClicked: window.park() }
            IconBtn {
                icon: window.expanded ? "filter_none" : "crop_square"
                label: window.expanded ? Lang.t("Restore window") : Lang.t("Maximise")
                onClicked: window.toggleSize()
            }
            IconBtn {
                icon: "close"
                label: Lang.t("Close")
                color: hovered ? Theme.errorContainer : Theme.surfaceContainerHigh
                onClicked: window.close()
            }
        }
    }

    // Ask the compositor to resize so pointer grabs and scaling stay native.
    Repeater {
        model: window.expanded ? [] : [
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

    RowLayout {
        anchors.fill: parent
        anchors.margins: 12
        anchors.topMargin: header.height
        spacing: 12

        // ---- list pane ----------------------------------------------------------
        ColumnLayout {
            Layout.fillHeight: true
            Layout.preferredWidth: 300
            Layout.maximumWidth: 300
            spacing: 14

            // Search
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 52
                radius: search.activeFocus ? Theme.cornerL : height / 2
                color: Theme.surfaceContainerHigh
                Behavior on radius { Spring {} }

                MIcon { id: glass; x: 18; anchors.verticalCenter: parent.verticalCenter; icon: "search"; size: 22; color: Theme.inkMuted }
                TextInput {
                    id: search
                    anchors.left: glass.right
                    anchors.leftMargin: 12
                    anchors.right: parent.right
                    anchors.rightMargin: 18
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.ink
                    selectionColor: Theme.primaryContainer
                    font.family: Theme.font
                    font.features: ({ "liga": 0, "clig": 0 })
                    font.pixelSize: Theme.textBody
                    clip: true
                    Keys.onEscapePressed: text = ""
                    Keys.onReturnPressed: if (window.shown.length > 0) window.page = window.shown[0].id
                    Label {
                        visible: search.text.length === 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: Lang.t("Search settings")
                        color: Theme.inkMuted
                    }
                }
            }

            // Categories, grouped into sections
            Flickable {
                id: categoriesView
                Layout.fillWidth: true
                Layout.fillHeight: true
                contentHeight: list.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                SettingsWheel { id: categoriesViewWheel; view: categoriesView }
                Keys.priority: Keys.AfterItem
                Keys.onPressed: event => categoriesViewWheel.pageKey(event)
                QQC.ScrollBar.vertical: SettingsScrollBar {}

                Column {
                    id: list
                    width: parent.width
                    spacing: 2

                    Repeater {
                        model: window.shown

                        Item {
                            id: row
                            required property var modelData
                            readonly property bool header: !!modelData.section
                            readonly property bool current: !header && window.page === modelData.id
                            width: list.width
                            height: header ? 34 : 60

                            Label {
                                visible: row.header
                                x: 14
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 6
                                text: row.modelData.section ?? ""
                                font.pixelSize: Theme.textLabel
                                font.weight: Font.Bold
                                color: Theme.primary
                            }

                            Pressable {
                                id: navBtn
                                visible: !row.header
                                anchors.fill: parent
                                color: row.current ? Theme.secondaryContainer : "transparent"
                                restRadius: row.current ? Theme.cornerFull : Theme.cornerXL
                                pressedRadius: Theme.cornerL
                                Behavior on color { Tint {} }
                                role: Accessible.PageTab
                                selected: row.current
                                Component.onCompleted: if (row.current) window.currentNav = navBtn
                                Connections {
                                    target: row
                                    function onCurrentChanged() { if (row.current) window.currentNav = navBtn }
                                }
                                Keys.onPressed: event => { if (event.key === Qt.Key_F6) { window.focusPage(); event.accepted = true } }
                                onClicked: {
                                    if (activeFocus) {
                                        if (window.page === row.modelData.id) window.focusPage()
                                        else window.jumpIn = true
                                    }
                                    window.page = row.modelData.id
                                }

                                Item {
                                    id: badge
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 40
                                    height: 40
                                    Blob {
                                        anchors.fill: parent
                                        lobes: row.modelData.lobes ?? 0
                                        fill: row.current ? Theme.primary : Theme.hueContainer(row.modelData.hue ?? 0)
                                    }
                                    MIcon {
                                        anchors.centerIn: parent
                                        icon: row.modelData.icon ?? ""
                                        size: 21
                                        filled: true
                                        color: row.current ? Theme.inkOnPrimary : Theme.hueInk(row.modelData.hue ?? 0)
                                    }
                                }
                                Column {
                                    anchors.left: badge.right
                                    anchors.leftMargin: 14
                                    anchors.right: parent.right
                                    anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    Label {
                                        width: parent.width
                                        text: row.modelData.label ?? ""
                                        font.pixelSize: Theme.textBody + 1
                                        font.weight: row.current ? Font.Bold : Font.DemiBold
                                        color: row.current ? Theme.inkOnSecondaryContainer : Theme.ink
                                    }
                                    Label {
                                        width: parent.width
                                        text: row.modelData.hint ?? ""
                                        font.pixelSize: Theme.textLabel
                                        color: row.current ? Theme.inkOnSecondaryContainer : Theme.inkMuted
                                        opacity: 0.85
                                    }
                                }
                            }
                        }
                    }

                    Label {
                        visible: window.shown.length === 0
                        leftPadding: 14
                        topPadding: 10
                        text: Lang.t("Nothing found")
                        color: Theme.inkMuted
                    }
                }
            }
        }
        // ---- detail pane ----------------------------------------------------------
        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: Theme.cornerXL
            color: Theme.surfaceContainerLow
            clip: true

            Keys.onPressed: event => {
                if (event.key === Qt.Key_F6 && window.currentNav) { window.currentNav.forceActiveFocus(Qt.TabFocusReason); event.accepted = true }
            }

            Flickable {
                id: flick
                anchors.fill: parent
                contentHeight: detail.implicitHeight + 56
                boundsBehavior: Flickable.StopAtBounds
                SettingsWheel { id: flickWheel; view: flick }
                Keys.priority: Keys.AfterItem
                Keys.onPressed: event => flickWheel.pageKey(event)
                QQC.ScrollBar.vertical: SettingsScrollBar {}

                ColumnLayout {
                    id: detail
                    x: 28
                    y: 26
                    width: flick.width - 56
                    spacing: 22

                    Label {
                        text: window.current.label
                        font.pixelSize: 30
                        font.weight: Font.Black
                        font.letterSpacing: -0.5
                    }

                    Loader {
                        id: content
                        Layout.fillWidth: true
                        source: window.current.view
                        onSourceChanged: { flick.contentY = 0; enter.restart() }
                        onLoaded: if (window.jumpIn) { window.jumpIn = false; Qt.callLater(window.focusPage) }

                        // Pages spring up into place.
                        transform: Translate { id: shift }
                        ParallelAnimation {
                            id: enter
                            Spring { target: shift; property: "y"; from: 28; to: 0; duration: Motion.spatial; easing.bezierCurve: Motion.spatialCurve }
                            Fade { target: content; property: "opacity"; from: 0; to: 1 }
                        }
                    }
                }
            }
        }
    }
}
