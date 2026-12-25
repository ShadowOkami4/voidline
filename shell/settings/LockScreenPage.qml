import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Lock screen: the clock, and the same widgets the desktop has, in four zones
// around the password field. On top a live picture of it: your wallpaper,
// the clock and date, the widgets as pills (click one to change it) and the
// password field. Kept in ~/.config/voidline/.widgets.json with the other
// widgets. Nothing here weakens the lock: widgets that would show private
// things (agenda, phone clipboard) are not offered, and a widget is only
// drawn, never given the password.
ColumnLayout {
    id: page
    spacing: 24

    // The card picked in the preview or the list ("" = none).
    property string sel: ""
    readonly property var entry: Widgets.lock.find(w => w.id === sel) ?? null
    readonly property var entryInfo: entry ? Widgets.info(entry.kind) : null
    readonly property var entryOptions: entry ? Widgets.lockOptions(entry) : ({})
    // What can be set on a card here: switches and choices (not where it
    // sits, that is the zone).
    readonly property var editable: !entry ? [] : Widgets.optionsOf(entry.kind, "desktop")
        .filter(o => o.key !== "locked")
    onEntryChanged: if (!entry && sel.length > 0) sel = ""
    function asSeg(list) { return list.map(o => ({ id: o.value, label: o.label })) }

    // ---- the lock screen, live ----------------------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ColumnLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 16
                spacing: 0
                M3.Txt { role: "titleSmall"; text: Lang.t("Lock screen"); color: M3.Md.primary }
                M3.Txt {
                    role: "bodySmall"
                    color: M3.Md.surfaceVariantInk
                    text: Widgets.lock.length === 0 ? Lang.t("No widgets yet. Add one below.")
                        : Lang.t("%1 widgets · pick one to change it", Widgets.lock.length)
                }
            }
            M3.Button { variant: "text"; icon: "restart_alt"; text: Lang.t("Back to default"); onClicked: { page.sel = ""; Widgets.resetLock() } }
            M3.Button { variant: "tonal"; icon: "fullscreen"; text: Lang.t("Preview the lock screen"); onClicked: Shell.lockPreview() }
        }

        ClippingRectangle {
            id: prev
            Layout.fillWidth: true
            implicitHeight: Math.round(width * 9 / 16)
            radius: M3.Md.cornerXL
            color: "#000000"
            readonly property real u: width / 100

            Image {
                anchors.fill: parent
                source: Config.wallpaper.length > 0 ? "file://" + Config.wallpaperFor(Shell.mainScreen) : ""
                fillMode: Image.PreserveAspectCrop
                sourceSize.width: 1280
                asynchronous: true
            }
            Rectangle { anchors.fill: parent; color: M3.Md.alpha(M3.Md.scrim, 0.35) }

            // A widget on the lock screen, as a pill to pick.
            component Pill: M3.Interactive {
                id: pill
                required property var modelData
                readonly property bool picked: page.sel === modelData.id
                readonly property var info: Widgets.info(modelData.kind) || {}
                width: pillRow.implicitWidth + prev.u * 4
                height: prev.u * 6
                restRadius: height / 2
                pressedRadius: height / 3
                color: picked ? M3.Md.primary : M3.Md.alpha(M3.Md.surfaceContainerHigh, 0.8)
                ink: picked ? M3.Md.primaryInk : M3.Md.surfaceInk
                tip: info.label || modelData.kind
                onClicked: page.sel = picked ? "" : modelData.id
                Row {
                    id: pillRow
                    anchors.centerIn: parent
                    spacing: prev.u
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: pill.info.icon || "widgets"; size: prev.u * 3; filled: true; color: pill.picked ? M3.Md.primaryInk : M3.Md.primary }
                    M3.Txt { anchors.verticalCenter: parent.verticalCenter; text: pill.info.label || pill.modelData.kind; font.pixelSize: Math.max(1, Math.round(prev.u * 2.2)); color: pill.ink }
                }
            }
            // An empty zone says where it is.
            component Hint: M3.Txt {
                property string zone: ""
                visible: Widgets.lockIn(zone).length === 0
                text: (Widgets.lockZones.find(x => x.value === zone) || {}).label || zone
                font.pixelSize: Math.max(1, Math.round(prev.u * 1.8))
                color: "#FFFFFF"
                opacity: 0.45
            }

            // Clock, date, field and status, where the layout puts them.
            Column {
                id: core
                x: Widgets.lockLayout === "left" ? prev.width * 0.12 : (Widgets.lockLayout === "right" ? prev.width * 0.88 - width : (prev.width - width) / 2)
                anchors.verticalCenter: parent.verticalCenter
                spacing: prev.u * 1.2
                Behavior on x { NumberAnimation { duration: M3.Md.medium4; easing.type: Easing.BezierSpline; easing.bezierCurve: M3.Md.emphasized } }
                M3.Txt {
                    visible: Widgets.lockClock !== "off"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatTime(new Date(), Config.clock24h ? "HH:mm" : "h:mm")
                    color: "#FFFFFF"
                    font.pixelSize: Math.max(1, Math.round(prev.u * (({ large: 13, medium: 9, small: 6 })[Widgets.lockClock] ?? 13)))
                    font.weight: Font.Light
                    lineHeightMode: Text.ProportionalHeight
                    lineHeight: 1
                }
                M3.Txt {
                    visible: Widgets.lockClock !== "off"
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Lang.date(new Date(), "dddd, d MMMM")
                    color: "#FFFFFF"
                    font.pixelSize: Math.max(1, Math.round(prev.u * 2.4))
                }
                Item { width: 1; height: prev.u * 1.5 }
                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: prev.u * 30
                    height: prev.u * 6.5
                    radius: height / 2
                    color: M3.Md.alpha(M3.Md.surfaceContainerHighest, 0.85)
                    M3.Txt { x: prev.u * 2.5; anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Password"); font.pixelSize: Math.max(1, Math.round(prev.u * 2.2)); color: M3.Md.surfaceVariantInk }
                    Rectangle {
                        anchors.right: parent.right
                        anchors.rightMargin: prev.u * 0.8
                        anchors.verticalCenter: parent.verticalCenter
                        width: prev.u * 5
                        height: width
                        radius: width / 2
                        color: M3.Md.primary
                        M3.Icon { anchors.centerIn: parent; name: "arrow_forward"; size: prev.u * 2.8; color: M3.Md.primaryInk }
                    }
                }
                Row {
                    visible: Widgets.lockStatus
                    anchors.horizontalCenter: parent.horizontalCenter
                    spacing: prev.u
                    M3.Icon { name: "battery_5_bar"; size: prev.u * 2.4; color: "#FFFFFF"; opacity: 0.8 }
                    M3.Icon { name: "notifications"; size: prev.u * 2.4; color: "#FFFFFF"; opacity: 0.8 }
                }
            }

            Row {
                anchors.top: parent.top
                anchors.topMargin: prev.u * 3
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: prev.u * 1.5
                Hint { zone: "top" }
                Repeater { model: Widgets.lockIn("top"); Pill {} }
            }
            Column {
                anchors.left: parent.left
                anchors.leftMargin: prev.u * 3
                anchors.verticalCenter: parent.verticalCenter
                spacing: prev.u * 1.5
                Hint { zone: "left" }
                Repeater { model: Widgets.lockIn("left"); Pill {} }
            }
            Column {
                anchors.right: parent.right
                anchors.rightMargin: prev.u * 3
                anchors.verticalCenter: parent.verticalCenter
                spacing: prev.u * 1.5
                Hint { zone: "right"; anchors.right: parent.right }
                Repeater { model: Widgets.lockIn("right"); Pill { anchors.right: parent.right } }
            }
            Row {
                anchors.bottom: parent.bottom
                anchors.bottomMargin: prev.u * 3
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: prev.u * 1.5
                Hint { zone: "bottom" }
                Repeater { model: Widgets.lockIn("bottom"); Pill {} }
            }
            // What the wallpaper does here.
            Rectangle {
                x: 12
                y: 12
                width: badge.implicitWidth + 20
                height: 28
                radius: M3.Md.cornerS
                color: M3.Md.alpha(M3.Md.inverseSurface, 0.85)
                Row {
                    id: badge
                    anchors.centerIn: parent
                    spacing: 6
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: Wallpapers.wanted ? "motion_photos_on" : "image"; size: 16; filled: true; color: M3.Md.inverseSurfaceInk }
                    M3.Txt {
                        anchors.verticalCenter: parent.verticalCenter
                        role: "labelMedium"
                        color: M3.Md.inverseSurfaceInk
                        text: Wallpapers.wanted ? Lang.t("Wallpaper keeps running") + " · " + (Config.lockFps > 0 ? Config.lockFps + " fps" : Lang.t("Every frame")) : Lang.t("Still picture")
                    }
                }
            }
        }
    }

    // ---- looks to start from -----------------------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        M3.Txt { Layout.leftMargin: 16; role: "titleSmall"; text: Lang.t("Start from a look"); color: M3.Md.primary }
        GridLayout {
            Layout.fillWidth: true
            columns: page.width >= 760 ? 4 : 2
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: Widgets.lockPresets
                M3.Interactive {
                    id: preset
                    required property var modelData
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 92
                    restRadius: M3.Md.cornerL
                    pressedRadius: M3.Md.cornerM
                    color: M3.Md.surfaceContainer
                    tip: modelData.hint
                    onClicked: { page.sel = ""; Widgets.applyLockPreset(modelData.id) }
                    M3.Icon { x: 16; y: 14; name: preset.modelData.icon; size: 22; color: M3.Md.primary }
                    M3.Txt { x: 16; y: 42; width: parent.width - 32; role: "titleSmall"; text: preset.modelData.label; elide: Text.ElideRight }
                    M3.Txt { x: 16; y: 62; width: parent.width - 32; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: preset.modelData.hint; elide: Text.ElideRight }
                }
            }
        }
    }

    // ---- the picked widget ---------------------------------------------------------------------
    ColumnLayout {
        visible: !!page.entry
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            spacing: 4
            M3.Icon { name: page.entryInfo ? page.entryInfo.icon : "widgets"; size: 22; filled: true; color: M3.Md.primary }
            M3.Txt { Layout.fillWidth: true; Layout.leftMargin: 8; role: "titleMedium"; text: page.entryInfo ? page.entryInfo.label : ""; elide: Text.ElideRight }
            M3.IconButton { icon: "chevron_left"; tip: Lang.t("Earlier in the zone"); onClicked: Widgets.shiftLock(page.sel, -1) }
            M3.IconButton { icon: "chevron_right"; tip: Lang.t("Later in the zone"); onClicked: Widgets.shiftLock(page.sel, 1) }
            M3.IconButton { icon: "delete"; tip: Lang.t("Remove widget"); onClicked: { const id = page.sel; page.sel = ""; Widgets.removeLock(id) } }
        }
        M3.ListGroup {
            Layout.fillWidth: true
            M3.ListItem {
                width: parent?.width ?? 0
                icon: "dashboard_customize"; accent: 0; lobes: 5
                headline: Lang.t("Place")
                supporting: Lang.t("Beside the field there is only room on wide screens.")
                trailing: Component {
                    M3.Segmented {
                        value: page.entry ? page.entry.zone : ""
                        options: page.asSeg(Widgets.lockZones)
                        onPicked: id => Widgets.setLockZone(page.sel, id)
                    }
                }
            }
        }
        WidgetOptionList {
            Layout.fillWidth: true
            list: page.editable
            values: page.entryOptions
            onChanged: (key, value) => Widgets.setLockOption(page.sel, key, value)
        }
    }

    // ---- the clock and the line under the field ----------------------------------------------
    M3.ListGroup {
        Layout.fillWidth: true
        title: Lang.t("Clock and status")
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "schedule"; accent: 1; lobes: 9
            headline: Lang.t("Clock")
            supporting: Lang.t("The time and date above the password field.")
            trailing: Component {
                M3.Segmented { value: Widgets.lockClock; options: page.asSeg(Widgets.lockClocks); onPicked: id => Widgets.setLockClock(id) }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "align_horizontal_center"; accent: 0; lobes: 4
            headline: Lang.t("Position")
            supporting: Lang.t("Where the clock and the password field sit.")
            trailing: Component {
                M3.Segmented { value: Widgets.lockLayout; options: page.asSeg(Widgets.lockLayouts); onPicked: id => Widgets.setLockLayout(id) }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "notifications"; accent: 2; lobes: 8
            headline: Lang.t("Status line")
            supporting: Lang.t("Battery and how many notifications wait. What they say stays hidden.")
            toggle: true; checked: Widgets.lockStatus
            onClicked: Widgets.setLockStatus(!Widgets.lockStatus)
        }
    }

    // ---- the wallpaper on the lock screen ----------------------------------------------------
    M3.ListGroup {
        Layout.fillWidth: true
        title: Lang.t("Wallpaper on the lock screen")
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "speed"; accent: 3; lobes: 8
            headline: Lang.t("Frame rate")
            supporting: Lang.t("Of a Wallpaper Engine scene on the lock screen. Every frame is the smoothest and costs the most.")
            trailing: Component {
                M3.Segmented {
                    value: Config.lockFps
                    options: [{ id: 0, label: Lang.t("Every frame") }, { id: 120, label: "120" }, { id: 60, label: "60" }, { id: 30, label: "30" }, { id: 15, label: "15" }]
                    onPicked: id => Config.lockFps = id
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "high_quality"; accent: 0; lobes: 5
            headline: Lang.t("Sharpness")
            supporting: Lang.t("Width of the picture the scene hands to the lock screen. Lower is lighter.")
            trailing: Component {
                M3.Segmented {
                    value: Config.lockSharp
                    options: [{ id: 0, label: Lang.t("Full screen") }, { id: 1920, label: "1920" }, { id: 1280, label: "1280" }, { id: 640, label: "640" }]
                    onPicked: id => Config.lockSharp = id
                }
            }
        }
    }

    // ---- add ---------------------------------------------------------------------------------
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        M3.Txt { Layout.leftMargin: 16; role: "titleSmall"; text: Lang.t("Add a widget"); color: M3.Md.primary }
        Flow {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: Widgets.lockKinds.map(k => Widgets.info(k)).filter(i => !!i)
                M3.Chip {
                    required property var modelData
                    icon: modelData.icon
                    text: modelData.label
                    onClicked: page.sel = Widgets.addLock(modelData.kind, "bottom")
                }
            }
        }
        M3.Txt {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            wrapMode: Text.WordWrap
            role: "bodySmall"
            color: M3.Md.surfaceVariantInk
            text: Lang.t("Agenda and phone are not offered here: they would show private things on a locked screen.")
        }
    }
}
