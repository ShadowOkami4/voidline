import Quickshell
import QtQuick
import qs.bar
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// The desktop of the chosen style at real size (1920 × 1200, scale it down
// from outside): your wallpaper, an app window, and the real bar (and dock)
// exactly as the shell draws them now, in the bar's tone. Only the window
// and the panels are pictures. Takes no clicks but on the bar's own two
// buttons, which open the launcher or quick settings in the picture.
Item {
    id: d
    property string panel: ""          // "" | "launcher" | "quick"
    signal panelAsked(string which)
    property var screen: Shell.mainScreen
    width: 1920; height: 1200
    clip: true

    readonly property var pal: M3.Md.barPal
    readonly property bool voidline: Style.voidline
    readonly property bool windows: Style.windows
    readonly property bool macos: Style.macos
    readonly property bool dockHidden: macos && Config.macDockAutoHide
    // room the chrome takes: top, bottom
    readonly property real roomTop: Style.barEdge === "top" ? Style.barHeight : 0
    readonly property real roomBottom: windows ? Style.barHeight : macos && !dockHidden ? Style.dockHeight + 12 : voidline ? Style.frameWidth : 0

    // ---- wallpaper ----
    Image {
        anchors.fill: parent
        source: Config.wallpaper.length > 0 && d.screen ? "file://" + Config.wallpaperFor(d.screen) : ""
        fillMode: Image.PreserveAspectCrop
        sourceSize.width: 1920
        asynchronous: true; cache: true
    }

    // ---- an app window: a file manager ----
    Rectangle {
        id: win
        width: 1040; height: 640
        x: (d.width - width) / 2 + (d.macos ? -60 : 0)
        y: d.roomTop + (d.height - d.roomTop - d.roomBottom - height) / 2
        radius: d.windows ? 12 : M3.Md.cornerL
        color: M3.Md.surface
        border.width: 1; border.color: M3.Md.alpha(M3.Md.outline, 0.25)
        // title row
        Item {
            id: title
            width: parent.width; height: d.windows ? 44 : 52
            M3.Txt { x: d.windows ? 20 : (parent.width - width) / 2; anchors.verticalCenter: parent.verticalCenter
                role: "titleSmall"; emphasized: true; text: Lang.t("Files") }
            // window buttons: macOS lights left, harmonized; others right
            Row {
                visible: d.macos
                x: 20; anchors.verticalCenter: parent.verticalCenter; spacing: 8
                Repeater { model: ["#FF5F57", "#FEBC2E", "#28C840"]
                    Rectangle { required property string modelData; width: 13; height: 13; radius: 6.5; color: M3.Md.harmonize(modelData) } }
            }
            Row {
                visible: d.voidline
                anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } spacing: 8
                Repeater { model: ["remove", "crop_square", "close"]
                    Rectangle { required property string modelData; required property int index
                        width: 28; height: 28; radius: 14; color: index === 2 ? M3.Md.primaryContainer : M3.Md.surfaceContainerHigh
                        M3.Icon { anchors.centerIn: parent; name: parent.modelData; size: 16; color: parent.index === 2 ? M3.Md.primaryContainerInk : M3.Md.surfaceVariantInk } } }
            }
            Row {
                visible: d.windows
                anchors { right: parent.right; top: parent.top }
                Repeater { model: ["remove", "crop_square", "close"]
                    Item { required property string modelData
                        width: 48; height: title.height
                        M3.Icon { anchors.centerIn: parent; name: parent.modelData; size: 17; color: M3.Md.surfaceInk } } }
            }
        }
        // sidebar
        Column {
            x: 12; y: title.height + 4
            spacing: 4
            Repeater {
                model: [["home", Lang.t("Home folder")], ["description", Lang.t("Documents")], ["image", Lang.t("Pictures")], ["download", Lang.t("Downloads")], ["music_note", Lang.t("Music")]]
                Rectangle {
                    required property var modelData
                    required property int index
                    width: 220; height: 44; radius: 22
                    color: index === 0 ? M3.Md.secondaryContainer : "transparent"
                    M3.Icon { x: 16; anchors.verticalCenter: parent.verticalCenter; name: parent.modelData[0]; size: 22; filled: parent.index === 0; color: parent.index === 0 ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                    M3.Txt { x: 52; anchors.verticalCenter: parent.verticalCenter; role: "labelLarge"; text: parent.modelData[1]; color: parent.index === 0 ? M3.Md.secondaryContainerInk : M3.Md.surfaceVariantInk }
                }
            }
        }
        Rectangle {   // content
            x: 244; y: title.height
            width: parent.width - 256; height: parent.height - title.height - 12
            radius: M3.Md.cornerL
            color: M3.Md.surfaceContainerLow
            Grid {
                x: 20; y: 20
                columns: 5; spacing: 16
                Repeater {
                    model: [Lang.t("Projects"), Lang.t("Music"), Lang.t("Photos"), Lang.t("Games"), Lang.t("Notes"), Lang.t("Holiday.png"), "Steam", Lang.t("Backups"), Lang.t("Videos"), "Arch"]
                    Column {
                        required property string modelData
                        required property int index
                        spacing: 6
                        Rectangle {
                            width: 136; height: 96; radius: M3.Md.cornerL
                            color: parent.index === 5 ? M3.Md.primaryContainer : M3.Md.surfaceContainerHigh
                            border.width: parent.index === 5 ? 3 : 0; border.color: M3.Md.primary
                            M3.Icon { anchors.centerIn: parent; name: parent.parent.index === 5 ? "image" : "folder"; size: 40; filled: true
                                color: parent.parent.index === 5 ? M3.Md.primaryContainerInk : M3.Md.accentInk([1, 2, 0, 3, 1, 0, 4, 2, 3, 0][parent.parent.index]) }
                        }
                        M3.Txt { width: 136; horizontalAlignment: Text.AlignHCenter; role: "labelMedium"; text: parent.modelData; elide: Text.ElideRight }
                    }
                }
            }
        }
    }

    // ================= the real bar =================
    // Voidline: the frame around the screen continues the bar, rounded on
    // the inside like the joins at both of its ends.
    Item {
        visible: d.voidline
        y: Style.barHeight
        width: d.width; height: d.height - y
        clip: true
        Rectangle {
            x: Style.frameWidth - 40; y: -40
            width: d.width - 2 * Style.frameWidth + 80; height: parent.height - Style.frameWidth + 80
            radius: 40 + Style.frameRadius
            color: "transparent"
            border.width: 40; border.color: M3.Md.barColor
        }
    }
    BarBody {
        id: barBody
        enabled: false
        y: barBody.atBottom ? d.height - Style.barHeight : 0
        width: d.width
        height: Style.barHeight
        screen: d.screen
        window: null
    }

    // ================= the real dock (macOS) =================
    DockPlate {
        visible: d.macos
        enabled: false
        x: (d.width - width) / 2
        y: d.dockHidden ? d.height + 8 : d.height - Style.dockHeight - 12
        screen: d.screen
        Behavior on y { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
    }
    Rectangle {   // where the hidden dock comes back
        visible: d.dockHidden
        anchors.horizontalCenter: parent.horizontalCenter
        y: d.height - 8; width: 160; height: 4; radius: 2
        color: M3.Md.alpha(M3.Md.surfaceInk, 0.5)
    }

    // ---- the panel open in the picture: launcher or quick settings ----
    Loader {
        anchors.fill: parent
        active: d.panel !== ""
        sourceComponent: DeskPanels { desk: d; which: d.panel }
    }
    // the bar's own buttons open them
    component Opener: MouseArea {
        property string what
        cursorShape: Qt.PointingHandCursor
        onClicked: d.panelAsked(d.panel === what ? "" : what)
    }
    Opener {   // launcher button
        what: "launcher"
        x: d.voidline ? (d.width - 60) / 2 - 40 : d.windows ? (d.width - 600) / 2 : 0
        y: d.windows ? d.height - Style.barHeight : d.macos ? (d.dockHidden ? 0 : d.height - 80) : 0
        width: d.voidline ? 60 : d.windows ? 120 : d.dockHidden ? 60 : d.width
        height: d.windows ? Style.barHeight : d.macos ? (d.dockHidden ? 34 : 70) : Style.barHeight
    }
    Opener {   // status symbols
        what: "quick"
        x: d.width - 330
        y: d.windows ? d.height - Style.barHeight : 0
        width: 200
        height: d.windows ? Style.barHeight : Style.barHeight
    }
}
