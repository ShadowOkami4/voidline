import QtQuick
import QtQuick.Window

// The settings window, adaptive by window size class: a standard drawer
// from 1000 dp, a navigation rail below. The page sits in a pane with
// extra large corners; its small top app bar takes the surface-container
// tone once the page scrolls (tonal elevation). Top-level page changes use
// the fade-through transition.
Window {
    id: win
    title: "Voidline Settings (Prototyp)"
    width: 1180
    height: 800
    minimumWidth: 640
    minimumHeight: 520
    visible: true
    color: Md.surfaceContainer
    readonly property bool drawer: width >= 1000
    readonly property alias pageItem: pages.item
    readonly property alias body: frame
    property string snackText: ""
    function snack(text) { snackText = text; snackTimer.restart() }

    Item {
        id: frame
        anchors.fill: parent
        focus: true
        Rectangle { anchors.fill: parent; color: Md.surfaceContainer }
        Keys.onPressed: e => {
            if (!(e.modifiers & Qt.ControlModifier)) return
            const go = { [Qt.Key_1]: "home", [Qt.Key_2]: "styles", [Qt.Key_3]: "colours", [Qt.Key_4]: "network", [Qt.Key_5]: "devices", [Qt.Key_6]: "apps", [Qt.Key_7]: "input", [Qt.Key_8]: "power", [Qt.Key_9]: "about" }[e.key]
            if (go) { Proto.page = go; e.accepted = true }
            else if (e.key === Qt.Key_K || e.key === Qt.Key_F) { Proto.page = "home"; Qt.callLater(() => pages.item?.focusSearch?.()); e.accepted = true }
        }

        NavDrawer { id: drawerNav; visible: win.drawer; width: 300; height: parent.height }
        NavRail { id: railNav; visible: !win.drawer; width: 88; height: parent.height }

        Rectangle {
            id: pane
            anchors { left: win.drawer ? drawerNav.right : railNav.right; right: parent.right; top: parent.top; bottom: parent.bottom; margins: 8; leftMargin: 0 }
            radius: Md.cornerXL
            color: Md.surface
            clip: true

            // Small top app bar.
            Rectangle {
                id: appBar
                z: 10
                width: parent.width; height: 64
                topLeftRadius: Md.cornerXL; topRightRadius: Md.cornerXL
                readonly property bool lifted: pages.item?.scrolled ?? false
                color: lifted ? Md.surfaceContainer : Md.surface
                Behavior on color { ColorAnimation { duration: Md.medium2 } }
                Row {
                    x: Proto.subpages[Proto.page] ? 12 : 24; anchors.verticalCenter: parent.verticalCenter
                    spacing: 4
                    IconButton { visible: !!Proto.subpages[Proto.page]; icon: "arrow_back"; tip: "Zurück zu " + (Proto.itemOf(Proto.parentOf(Proto.page))?.label ?? ""); onClicked: Proto.page = Proto.parentOf(Proto.page) }
                    Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "titleLarge"
                        text: Proto.itemOf(Proto.page)?.label ?? ""
                    }
                }
                Row {
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    spacing: 4
                    IconButton { visible: Proto.page !== "home"; icon: "search"; tip: "Suchen (Strg+K)"; onClicked: { Proto.page = "home"; Qt.callLater(() => pages.item?.focusSearch?.()) } }
                    IconButton { icon: Proto.dark ? "light_mode" : "dark_mode"; tip: Proto.dark ? "Helles Design" : "Dunkles Design"; onClicked: Proto.dark = !Proto.dark }
                }
            }

            Loader {
                id: pages
                anchors { top: appBar.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
                source: Proto.built.includes(Proto.page) ? ({ home: "HomePage.qml", styles: "StylesPage.qml", colours: "ColoursPage.qml", windows: "WindowsPage.qml", widgets: "WidgetsPage.qml", network: "NetworkPage.qml", devices: "DevicesPage.qml", streamdeck: "StreamDeckPage.qml", tablet: "TabletPage.qml", desktop: "DesktopPage.qml", screens: "ScreensPage.qml", sound: "SoundPage.qml", displays: "DisplaysPage.qml", apps: "AppsPage.qml", games: "GamesPage.qml", notifications: "NotificationsPage.qml", input: "InputPage.qml", access: "AccessPage.qml", power: "PowerPage.qml", account: "AccountPage.qml", about: "AboutPage.qml" })[Proto.page] : "SoonPage.qml"
                onLoaded: through.restart()
                // Fade through: the new page fades in and grows from 92 %.
                ParallelAnimation {
                    id: through
                    NumberAnimation { target: pages.item; property: "opacity"; from: 0; to: 1; duration: Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate }
                    NumberAnimation { target: pages.item; property: "scale"; from: 0.92; to: 1; duration: Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: Md.emphasizedDecelerate }
                }
            }

            // Snackbar: inverse surface, Body Medium, extra-small corners.
            Rectangle {
                z: 20
                anchors.horizontalCenter: parent.horizontalCenter
                y: snackTimer.running ? parent.height - height - 24 : parent.height + 12
                Behavior on y { NumberAnimation { duration: Md.medium2; easing.type: Easing.BezierSpline; easing.bezierCurve: snackTimer.running ? Md.emphasizedDecelerate : Md.emphasizedAccelerate } }
                width: Math.min(parent.width - 48, snackT.implicitWidth + 32)
                height: 48
                radius: Md.cornerXS
                color: Md.inverseSurface
                Txt { id: snackT; anchors.centerIn: parent; role: "bodyMedium"; text: win.snackText; color: Md.inverseSurfaceInk }
                Timer { id: snackTimer; interval: 4000 }
            }
        }
    }
}
