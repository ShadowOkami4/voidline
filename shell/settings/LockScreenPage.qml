import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.panels
import qs.services
import qs.widgets

// Lock screen: the cards of the desktop and the password field, placed
// freely. On top the lock screen itself, live and small (panels/LockFace.qml
// in its editor mode): drag cards and the field where you want them, click
// one to change it below. Kept in ~/.config/voidline/.widgets.json with the
// other widgets ("lockItems"). Nothing here weakens the lock: widgets that
// would start things or show private things (recording, phone) are not
// offered, the agenda keeps what its events are to itself unless told
// otherwise, notifications only say which app wrote, and a widget is only
// drawn, never given the password.
ColumnLayout {
    id: page
    spacing: 24

    // The card picked in the editor ("unlock" = the field, "" = none).
    property string sel: ""
    readonly property var entry: Widgets.lockItems.find(w => w.id === sel) ?? null
    readonly property bool fieldPicked: !!entry && entry.kind === "unlock"
    readonly property var fieldOpts: fieldPicked && entry.options ? entry.options : ({})
    readonly property var entryInfo: entry && !fieldPicked ? Widgets.info(entry.kind) : null
    readonly property var entryOptions: entry && !fieldPicked ? Widgets.lockOptions(entry) : ({})
    // What can be set on a card here (where it sits is dragged).
    readonly property var editable: !entry || fieldPicked ? [] : Widgets.optionsOf(entry.kind, "desktop")
        .filter(o => o.key !== "locked" && (!o.only || o.only.includes(page.entryOptions.style)))
    onEntryChanged: if (!entry && sel.length > 0) sel = ""

    // The screen the editor shows.
    property string screenName: ""
    readonly property var screen: Quickshell.screens.find(s => s.name === screenName) ?? Shell.mainScreen ?? Quickshell.screens[0] ?? null
    readonly property string mainName: Shell.mainScreen ? Shell.mainScreen.name : ""
    function asSeg(list) { return list.map(o => ({ id: o.value, label: o.label })) }
    // Where a card shows: the main screen, every screen, or one of them.
    readonly property var screenChoices: [{ id: "", label: Lang.t("Main screen") }, { id: "*", label: Lang.t("Every screen") }]
        .concat(Quickshell.screens.length > 1 ? Quickshell.screens.map(s => ({ id: s.name, label: s.name })) : [])

    // ---- the lock screen, live: the editor ---------------------------------------------------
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
                    Layout.fillWidth: true
                    role: "bodySmall"
                    color: M3.Md.surfaceVariantInk
                    wrapMode: Text.WordWrap
                    text: Lang.t("Drag the cards and the password field where you want them. Click one to change it.")
                }
            }
            M3.Button { variant: "text"; icon: "restart_alt"; text: Lang.t("Back to default"); onClicked: { page.sel = ""; Widgets.resetLock() } }
            M3.Button { variant: "tonal"; icon: "fullscreen"; text: Lang.t("Preview the lock screen"); onClicked: Shell.lockPreview() }
        }
        M3.Segmented {
            visible: Quickshell.screens.length > 1
            Layout.leftMargin: 16
            value: page.screen ? page.screen.name : ""
            options: Quickshell.screens.map(s => ({ id: s.name, label: s.name === page.mainName ? Lang.t("%1 · main", s.name) : s.name }))
            onPicked: id => page.screenName = id
        }

        ClippingRectangle {
            id: prev
            Layout.fillWidth: true
            readonly property real sw: page.screen ? page.screen.width : 1920
            readonly property real sh: page.screen ? page.screen.height : 1080
            implicitHeight: Math.round(width * sh / sw)
            radius: M3.Md.cornerXL
            color: "#000000"
            Item {
                width: prev.sw
                height: prev.sh
                scale: prev.width / prev.sw
                transformOrigin: Item.TopLeft
                LockFace {
                    anchors.fill: parent
                    editing: true
                    screenRef: page.screen
                    selected: page.sel
                    onPicked: id => page.sel = id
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
            columns: page.width >= 760 ? 3 : 2
            columnSpacing: 8
            rowSpacing: 8
            Repeater {
                model: Widgets.lockPresets.concat([{ id: "desktop", icon: "desktop_windows", label: Lang.t("Like the desktop"),
                    hint: Lang.t("The desktop's widgets, where they are there") }])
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
                    onClicked: {
                        page.sel = ""
                        if (modelData.id === "desktop") Widgets.lockFromDesktop()
                        else Widgets.applyLockPreset(modelData.id)
                    }
                    M3.Icon { x: 16; y: 14; name: preset.modelData.icon; size: 22; color: M3.Md.primary }
                    M3.Txt { x: 16; y: 42; width: parent.width - 32; role: "titleSmall"; text: preset.modelData.label; elide: Text.ElideRight }
                    M3.Txt { x: 16; y: 62; width: parent.width - 32; role: "bodySmall"; color: M3.Md.surfaceVariantInk; text: preset.modelData.hint; elide: Text.ElideRight }
                }
            }
        }
    }

    // ---- the picked card ---------------------------------------------------------------------
    ColumnLayout {
        visible: !!page.entry
        Layout.fillWidth: true
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            spacing: 4
            M3.Icon { name: page.fieldPicked ? "password" : page.entryInfo ? page.entryInfo.icon : "widgets"; size: 22; filled: true; color: M3.Md.primary }
            M3.Txt { Layout.fillWidth: true; Layout.leftMargin: 8; role: "titleMedium"; elide: Text.ElideRight
                text: page.fieldPicked ? Lang.t("Password field") : page.entryInfo ? page.entryInfo.label : "" }
            M3.IconButton { visible: !page.fieldPicked; icon: "delete"; tip: Lang.t("Remove widget"); onClicked: { const id = page.sel; page.sel = ""; Widgets.removeLock(id) } }
            M3.IconButton { icon: "close"; tip: Lang.t("Done"); onClicked: page.sel = "" }
        }
        M3.ListGroup {
            Layout.fillWidth: true
            visible: page.fieldPicked
            M3.ListItem {
                visible: page.fieldPicked
                width: parent?.width ?? 0
                icon: "monitor"; accent: 0; lobes: 5
                headline: Lang.t("Shows on")
                supporting: Lang.t("Cards move out of its way. A screen without it still shows what is typed there.")
                trailing: Component {
                    M3.Segmented {
                        value: page.fieldOpts.screens || "all"
                        options: [{ id: "all", label: Lang.t("Every screen") }, { id: "main", label: Lang.t("Main screen") }, { id: "mouse", label: Lang.t("Where the pointer is") }]
                        onPicked: id => Widgets.setLockOption("unlock", "screens", id)
                    }
                }
            }
        }
        // The field's looks, as chips.
        M3.Txt { visible: page.fieldPicked; Layout.leftMargin: 16; Layout.topMargin: 8; role: "titleSmall"; text: Lang.t("Look"); color: M3.Md.primary }
        Flow {
            visible: page.fieldPicked
            Layout.fillWidth: true
            spacing: 8
            Repeater {
                model: [
                    { id: "pill", icon: "password", label: Lang.t("Field") },
                    { id: "dots", icon: "lock", label: Lang.t("Lock and dots") },
                    { id: "shapes", icon: "interests", label: Lang.t("Shapes") },
                    { id: "bare", icon: "more_horiz", label: Lang.t("Dots only") },
                    { id: "line", icon: "horizontal_rule", label: Lang.t("Line") },
                    { id: "user", icon: "account_circle", label: Lang.t("Profile") }
                ]
                M3.Chip {
                    required property var modelData
                    icon: modelData.icon
                    text: modelData.label
                    selected: (page.fieldOpts.style || "pill") === modelData.id
                    onClicked: Widgets.setLockOption("unlock", "style", modelData.id)
                }
            }
        }
        M3.ListGroup {
            Layout.fillWidth: true
            visible: !page.fieldPicked
            M3.ListItem {
                visible: !page.fieldPicked
                width: parent?.width ?? 0
                icon: "monitor"; accent: 0; lobes: 5
                headline: Lang.t("Shows on")
                supporting: Lang.t("Where it was put on that screen, measured from its nearest edge.")
                trailing: Component {
                    M3.Segmented {
                        value: page.entry ? (page.entry.screen || "") : ""
                        options: page.screenChoices
                        onPicked: id => Widgets.setLockScreen(page.sel, id)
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
                model: Widgets.lockKinds.map(k => Widgets.info(k)).filter(i => !!i && (i.kind !== "battery" || Battery.available))
                M3.Chip {
                    required property var modelData
                    icon: modelData.icon
                    text: modelData.label
                    onClicked: page.sel = Widgets.addLock(modelData.kind, page.screen && page.screen.name !== page.mainName ? page.screen.name : "")
                }
            }
        }
        M3.Txt {
            Layout.fillWidth: true
            Layout.leftMargin: 16
            wrapMode: Text.WordWrap
            role: "bodySmall"
            color: M3.Md.surfaceVariantInk
            text: Lang.t("Recording, phone and network are not offered: they would start things or show private things on a locked screen. The agenda shows only when events are unless you turn that off, notifications only which app wrote.")
        }
    }
}
