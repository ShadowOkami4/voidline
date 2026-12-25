import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Apps: installing, the installed apps, the default apps, the start menu
// and autostart, on one page. The search on top finds apps to install, or
// filters the installed apps and the menu; five sections below.
ColumnLayout {
    id: page
    spacing: 24

    // Which section an old page id opens.
    readonly property var sectionOf: ({ install: "install", apps: "defaults", menu: "menu", appslook: "auto" })
    property string section: sectionOf[Shell.settingsPage] ?? "install"
    Connections {
        target: Shell
        function onSettingsPageChanged() { if (page.sectionOf[Shell.settingsPage]) page.section = page.sectionOf[Shell.settingsPage] }
    }
    property string query: ""
    onQueryChanged: {
        if (section === "install" && sectionLoader.item) sectionLoader.item.setQuery(query)
        if (section === "menu" && sectionLoader.item) sectionLoader.item.query = query
    }
    Component.onCompleted: { Autostart.refresh(); Packages.countUpdates() }

    readonly property var shownApps: Apps.all.filter(e => !e.noDisplay)
    readonly property var found: {
        const q = query.trim().toLowerCase()
        return (q ? shownApps.filter(e => String(e.name).toLowerCase().includes(q) || String(e.genericName ?? "").toLowerCase().includes(q)) : shownApps)
            .slice().sort((a, b) => String(a.name).localeCompare(String(b.name)))
    }
    property bool showAll: false

    // ---- what is going on with updates --------------------------------------------------
    readonly property bool working: Packages.busy.length > 0
    readonly property string jobTitle: Packages.busyKind === "remove" ? Lang.t("Removing %1…", Packages.busy)
        : (Packages.busyKind === "update" ? (Packages.busy === Lang.t("System update") ? Lang.t("Updating everything…") : Packages.busy + "…")
        : Lang.t("Installing %1…", Packages.busy))

    M3.Hero {
        Layout.fillWidth: true
        icon: page.working ? "downloading" : "apps"
        label: Lang.t("%1 apps on this PC", page.shownApps.length)
        big: page.working ? page.jobTitle : Lang.t("Find apps")
        text: page.working ? (Packages.status || Lang.t("Starting…"))
            : !Packages.available ? Lang.t("Installing apps from here needs pacman or Flatpak, and neither was found.")
            : (Packages.hasFlatpak ? Lang.t("From the Arch packages and Flathub.") : Lang.t("From the Arch packages."))
              + " " + (Packages.updates > 0 ? (Packages.updates === 1 ? Lang.t("1 update is waiting") : Lang.t("%1 updates are waiting", Packages.updates)) + "."
                : Packages.updates === 0 ? Lang.t("Everything is up to date") + "." : "")
        sideWidth: 0.55
        slotHeight: 132
        Column {
            anchors.fill: parent
            spacing: 12
            M3.SearchBar {
                id: search
                width: parent.width
                placeholder: page.section === "install" ? Lang.t("Find or install an app") : Lang.t("Find an app")
                onTextChanged: {
                    page.query = text
                    if (text.length > 0 && page.section !== "install" && page.section !== "menu") page.section = "installed"
                }
            }
            Row {
                spacing: 8
                M3.Button {
                    visible: Packages.available
                    variant: "filled"
                    icon: "system_update"
                    text: Packages.updates > 0 ? Lang.t("Update all") : Lang.t("Update")
                    enabled: !page.working
                    onClicked: Packages.updateAll()
                }
                M3.Button {
                    visible: Backup.ready
                    variant: "tonal"
                    icon: "history"
                    text: Lang.t("Snapshots")
                    onClicked: Backup.openTimeshift()
                }
            }
            // The running job.
            Rectangle {
                visible: page.working && Packages.fraction >= 0
                width: parent.width
                height: 8
                radius: 4
                color: M3.Md.alpha(M3.Md.primary, 0.2)
                Rectangle {
                    width: parent.width * Math.max(0, Packages.fraction)
                    height: parent.height
                    radius: 4
                    color: M3.Md.primary
                    Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                }
            }
        }
    }

    // How the last job went wrong.
    Rectangle {
        Layout.fillWidth: true
        visible: !page.working && Packages.problem.length > 0 && page.section !== "install"
        implicitHeight: problemTxt.implicitHeight + 32
        radius: M3.Md.cornerXL
        color: M3.Md.errorContainer
        M3.Icon { x: 18; anchors.verticalCenter: parent.verticalCenter; name: "error"; size: 24; color: M3.Md.errorContainerInk }
        M3.Txt {
            id: problemTxt
            x: 56
            width: parent.width - 74
            anchors.verticalCenter: parent.verticalCenter
            wrapMode: Text.WordWrap
            role: "bodyMedium"
            color: M3.Md.errorContainerInk
            text: Packages.problem
        }
    }

    M3.Segmented {
        Layout.fillWidth: true
        fill: true
        value: page.section
        onPicked: id => page.section = id
        options: [{ id: "install", label: Lang.t("Discover"), icon: "explore" }, { id: "installed", label: Lang.t("Installed"), icon: "inventory_2" },
            { id: "defaults", label: Lang.t("Default"), icon: "star" }, { id: "menu", label: Lang.t("Start menu"), icon: "list_alt" },
            { id: "auto", label: Lang.t("Autostart"), icon: "rocket_launch" }]
    }

    // The bigger sections are their own pages, loaded only while shown.
    Loader {
        id: sectionLoader
        Layout.fillWidth: true
        active: page.section === "install" || page.section === "defaults" || page.section === "menu"
        visible: active
        source: page.section === "install" ? "InstallPage.qml" : page.section === "defaults" ? "DefaultAppsPage.qml" : page.section === "menu" ? "MenuPage.qml" : ""
        onLoaded: {
            if (item.embedded !== undefined) item.embedded = true
            if (page.section === "install" && page.query.length > 0) item.setQuery(page.query)
            if (page.section === "menu") item.query = page.query
        }
    }

    // ---- installed ----
    ColumnLayout {
        visible: page.section === "installed"
        Layout.fillWidth: true
        spacing: 2
        M3.Txt {
            Layout.leftMargin: 16
            Layout.bottomMargin: 8
            role: "labelLarge"
            color: M3.Md.surfaceVariantInk
            text: page.query ? Lang.t("%1 found for “%2”", page.found.length, page.query) : Lang.t("%1 apps", page.found.length)
        }
        Repeater {
            model: page.section === "installed" ? (page.showAll || page.query ? page.found : page.found.slice(0, 30)) : []
            Rectangle {
                id: ir
                required property var modelData
                required property int index
                readonly property int lastIndex: (page.showAll || page.query ? page.found.length : Math.min(30, page.found.length)) - 1
                Layout.fillWidth: true
                implicitHeight: 64
                topLeftRadius: index === 0 ? M3.Md.cornerL : M3.Md.cornerXS
                topRightRadius: topLeftRadius
                bottomLeftRadius: index === lastIndex ? M3.Md.cornerL : M3.Md.cornerXS
                bottomRightRadius: bottomLeftRadius
                color: M3.Md.surfaceContainer
                AppIcon { x: 16; anchors.verticalCenter: parent.verticalCenter; size: 36; icon: ir.modelData.icon; name: ir.modelData.name }
                Column {
                    x: 68
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 68 - 72
                    M3.Txt { width: parent.width; role: "bodyLarge"; text: ir.modelData.name; elide: Text.ElideRight }
                    M3.Txt {
                        width: parent.width
                        visible: text !== ""
                        role: "bodySmall"
                        color: M3.Md.surfaceVariantInk
                        text: ir.modelData.comment || ir.modelData.genericName || ""
                        elide: Text.ElideRight
                    }
                }
                M3.IconButton {
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    icon: "open_in_new"
                    tip: Lang.t("Open")
                    onClicked: Apps.launch(ir.modelData)
                }
            }
        }
        M3.Button {
            visible: !page.showAll && !page.query && page.found.length > 30
            Layout.topMargin: 8
            variant: "tonal"
            icon: "expand_more"
            text: Lang.t("Show all %1 apps", page.found.length)
            onClicked: page.showAll = true
        }
    }

    // ---- autostart ----
    property bool adding: false
    ColumnLayout {
        visible: page.section === "auto"
        Layout.fillWidth: true
        spacing: 12
        M3.ListGroup {
            Layout.fillWidth: true
            title: Lang.t("Start with the session")
            Repeater {
                model: Autostart.entries
                M3.ListItem {
                    id: startItem
                    required property var modelData
                    required property int index
                    // The installed app this starts, for its real name: an entry
                    // an app wrote itself may only carry an ID like com.example.App.
                    readonly property var app: DesktopEntries.applications.values.find(e => e.id.length > 3
                        && (e.id === modelData.name || String(modelData.exec).includes(e.id.replace(/\.desktop$/, "")))) ?? null
                    readonly property bool background: /(--daemon|--background|--minimized|--hidden|--tray|\s-b(\s|$))/.test(modelData.exec)
                    width: parent?.width ?? 0
                    icon: "rocket_launch"; accent: index; lobes: [8, 5, 4, 9][index % 4]
                    headline: app ? app.name : modelData.name
                    supporting: (background ? Lang.t("Starts in the background") : Lang.t("Opens a window")) + "  ·  " + modelData.exec
                    trailing: Component {
                        M3.IconButton { icon: "delete"; tip: Lang.t("Remove"); onClicked: Autostart.remove(startItem.modelData.file) }
                    }
                }
            }
            M3.ListItem {
                width: parent?.width ?? 0
                icon: "add"; accent: 0; lobes: 4
                headline: Lang.t("Add an app")
                supporting: Autostart.entries.length === 0 ? Lang.t("Nothing starts on its own yet.") : ""
                chevron: true
                onClicked: page.adding = !page.adding
            }
        }
        ListView {
            id: appList
            visible: page.adding
            Layout.fillWidth: true
            implicitHeight: 320
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            SettingsWheel { view: appList }
            model: page.adding ? page.found : []
            delegate: M3.Interactive {
                id: appRow
                required property var modelData
                width: ListView.view.width
                height: 52
                restRadius: M3.Md.cornerM
                pressedRadius: M3.Md.cornerS
                color: M3.Md.surfaceContainerLow
                onClicked: { Autostart.add(modelData); page.adding = false }
                AppIcon { id: appIcon; x: 14; anchors.verticalCenter: parent.verticalCenter; size: 28; icon: appRow.modelData.icon; name: appRow.modelData.name }
                M3.Txt { anchors.left: appIcon.right; anchors.leftMargin: 14; anchors.verticalCenter: parent.verticalCenter; role: "bodyLarge"; text: appRow.modelData.name }
            }
        }
    }
}
