import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.m3 as M3
import qs.services
import qs.widgets

// Find apps and install them, without a terminal. Searches the system's
// packages and, when Flatpak is there, Flathub.
ColumnLayout {
    id: page
    spacing: 24

    // Inside the Apps page, the search and the updates sit in its hero.
    property bool embedded: false
    function setQuery(t) { field.text = t; if (t.trim().length < 2) typed.stop(); else typed.restart() }
    // Removing needs a second click within three seconds.
    property string armed: ""
    Timer { id: disarm; interval: 3000; onTriggered: page.armed = "" }

    // "2026-12-11_01-02-03" -> "Fri 01:02" (or the date when not this week)
    readonly property string lastSnapshotText: {
        const m = Config.lastSnapshot.match(/^(\d{4})-(\d\d)-(\d\d)_(\d\d)-(\d\d)/)
        if (!m) return ""
        const d = new Date(+m[1], +m[2] - 1, +m[3], +m[4], +m[5])
        return Lang.date(d, Date.now() - d.getTime() < 6 * 86400000 ? "ddd HH:mm" : "d MMM yyyy")
    }

    Component.onCompleted: {
        Firmware.refresh()
        Backup.refresh()
        Packages.countUpdates()
        if (Shell.installQuery.length > 0) { field.text = Shell.installQuery; Shell.installQuery = ""; Packages.search(field.text) }
        if (!embedded) field.forceActiveFocus()
    }
    Connections {
        target: Shell
        function onInstallQueryChanged() {
            if (Shell.installQuery.length === 0) return
            field.text = Shell.installQuery
            Shell.installQuery = ""
            Packages.search(field.text)
        }
    }
    Timer { id: typed; interval: 450; onTriggered: Packages.search(field.text) }

    // The app's logo for a search result: an installed app's own icon, the
    // icon theme by its package name or app ID (Voidline and Papirus know
    // most apps), or Flathub's icon. "" when there is none: the row keeps
    // its plain symbol.
    function logo(r) {
        const names = [r.id, String(r.name).toLowerCase(), String(r.id).replace(/-(bin|git|appimage|nightly|beta|stable)$/, "")]
        // Only an installed app, or an icon named exactly like the package: the icon
        // lookup would otherwise hand "discord-rpc" the Discord logo.
        if (r.installed) {
            const app = DesktopEntries.applications.values.find(e => names.includes(e.id) || names.includes(String(e.id).toLowerCase()))
            if (app && app.icon && Quickshell.iconPath(app.icon, true).length > 0) return app.icon
        }
        if (r.logo) return r.logo
        for (const n of names) {
            const path = n ? Quickshell.iconPath(n, true) : ""
            if (path.replace(/^.*\//, "").replace(/\.[a-z]+$/, "") === n) return n
        }
        return ""
    }

    Label {
        Layout.fillWidth: true
        visible: !Packages.available
        wrapMode: Text.Wrap
        text: Lang.t("Installing apps from here needs pacman or Flatpak, and neither was found.")
        color: M3.Md.surfaceVariantInk
    }

    // ---- at a glance: updates, firmware, snapshot; the running job lives here too -------
    readonly property bool working: Packages.busy.length > 0
    readonly property string jobTitle: Packages.busyKind === "remove" ? Lang.t("Removing %1…", Packages.busy)
        : (Packages.busyKind === "update" ? (Packages.busy === Lang.t("System update") ? Lang.t("Updating everything…") : Packages.busy + "…")
        : Lang.t("Installing %1…", Packages.busy))
    // Keep the search and results in place as the first app is marked.
    readonly property bool reviewing: Packages.selectedApps.length > 0 && !working
    HeroCard {
        id: selection
        visible: page.reviewing
        icon: "shopping_bag"
        title: Lang.t("%1 selected", Packages.selectedApps.length)
        subtitle: overflow && !expanded ? Lang.t("Showing %1 of %2", slotsPerRow, Packages.selectedApps.length)
            : Lang.t("Keep searching to add more apps.")
        readonly property int slotsPerRow: width >= 800 ? 3 : width >= 540 ? 2 : 1
        property bool expanded: false
        readonly property bool overflow: Packages.selectedApps.length > slotsPerRow
        onOverflowChanged: if (!overflow) expanded = false
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Motion.effects } }

        Row {
            spacing: 8
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                visible: selection.overflow
                icon: selection.expanded ? "expand_less" : "expand_more"
                tonal: true
                size: 44
                label: selection.expanded ? Lang.t("Show less") : Lang.t("Show all %1 apps", Packages.selectedApps.length)
                onClicked: selection.expanded = !selection.expanded
            }
            IconBtn {
                anchors.verticalCenter: parent.verticalCenter
                icon: "clear_all"
                tonal: true
                size: 44
                label: Lang.t("Clear selection")
                onClicked: Packages.selectedApps = []
            }
            Pressable {
                width: action.implicitWidth + 40
                height: 48
                color: M3.Md.primary
                label: Lang.t("Install selected")
                onClicked: Packages.installSelected()
                Row {
                    id: action
                    anchors.centerIn: parent
                    spacing: 8
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "download"; size: 20; color: M3.Md.primaryInk }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Install selected"); font.weight: Font.Bold; color: M3.Md.primaryInk }
                }
            }
        }

        extra: ColumnLayout {
            Layout.fillWidth: true
            spacing: 10
            GridLayout {
                Layout.fillWidth: true
                columns: selection.slotsPerRow
                columnSpacing: 10
                rowSpacing: 10
                Repeater {
                    model: Packages.selectedApps.slice(0, selection.expanded ? Packages.selectedApps.length : selection.slotsPerRow)
                    Rectangle {
                        id: picked
                        required property var modelData
                        required property int index
                        readonly property string logo: page.logo(modelData)
                        Layout.fillWidth: true
                        Layout.preferredWidth: 1
                        implicitHeight: 104
                        radius: Theme.cornerXL
                        color: M3.Md.surfaceContainerHigh
                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 16
                            anchors.rightMargin: 10
                            spacing: 10
                            Item {
                                implicitWidth: 44
                                implicitHeight: 44
                                AppIcon { anchors.fill: parent; visible: picked.logo.length > 0; icon: picked.logo; name: picked.modelData.name; size: 44 }
                                Blob {
                                    anchors.fill: parent
                                    visible: !picked.logo
                                    lobes: [8, 0, 4, 5][picked.index % 4]
                                    fill: M3.Md.accent(picked.index % 6)
                                    MIcon {
                                        anchors.centerIn: parent
                                        icon: picked.modelData.source === "flatpak" ? "deployed_code" : picked.modelData.source === "aur" ? "construction" : "package_2"
                                        size: 22
                                        color: M3.Md.accentInk(picked.index % 6)
                                    }
                                }
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 3
                                Label { Layout.fillWidth: true; text: picked.modelData.name; elide: Text.ElideMiddle; font.weight: Font.Bold }
                                Label {
                                    Layout.fillWidth: true
                                    text: picked.modelData.source === "flatpak" ? "Flathub" : picked.modelData.repo
                                    elide: Text.ElideRight
                                    font.pixelSize: Theme.textLabel
                                    color: M3.Md.surfaceVariantInk
                                }
                            }
                            IconBtn {
                                icon: "close"
                                label: Lang.t("Deselect %1", picked.modelData.name)
                                onClicked: Packages.toggleApp(picked.modelData)
                            }
                        }
                    }
                }
            }
        }
    }

    HeroCard {
        visible: Packages.available && !page.reviewing && !page.embedded
        icon: page.working ? "downloading" : (Packages.updates > 0 ? "system_update_alt" : "verified")
        lobes: 9
        busy: page.working
        active: page.working || Packages.updates > 0 || Firmware.updates.length > 0
        title: page.working ? page.jobTitle
            : Packages.updates > 0 ? (Packages.updates === 1 ? Lang.t("1 update is waiting") : Lang.t("%1 updates are waiting", Packages.updates))
            : Packages.updates === 0 ? Lang.t("Everything is up to date") : Lang.t("Software")
        subtitle: page.working ? (Packages.status || Lang.t("Starting…"))
            : Lang.t("System packages, Flatpak apps") + (Packages.aurHelper.length > 0 ? Lang.t(" and AUR packages") : "")
                + (Backup.ready && Config.snapshotBeforeUpdate ? ". " + Lang.t("A snapshot is saved first.") : ".")

        Pressable {
            visible: !page.working
            width: go.implicitWidth + 40
            height: 48
            color: M3.Md.primary
            restRadius: Theme.cornerFull
            onClicked: Packages.updateAll()
            Label { id: go; anchors.centerIn: parent; text: Lang.t("Update"); font.weight: Font.Bold; color: M3.Md.primaryInk }
        }

        extra: ColumnLayout {
            Layout.fillWidth: true
            spacing: 12
            // Progress of the running job, and the program's own last line.
            ColumnLayout {
                Layout.fillWidth: true
                visible: page.working
                spacing: 6
                Rectangle {
                    Layout.fillWidth: true
                    visible: Packages.fraction >= 0
                    implicitHeight: 8
                    radius: 4
                    color: Theme.alpha(M3.Md.primaryContainerInk, 0.15)
                    Rectangle {
                        width: parent.width * Math.max(0, Packages.fraction)
                        height: parent.height
                        radius: 4
                        color: M3.Md.primary
                        Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    elide: Text.ElideRight
                    text: Packages.progress
                    font.pixelSize: Theme.textLabelS
                    color: Theme.alpha(M3.Md.primaryContainerInk, 0.6)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                StatTile {
                    icon: "package_2"; hue: 2; color: M3.Md.surfaceContainerHigh
                    value: Packages.updates > 0 ? String(Packages.updates) : (Packages.updates === 0 ? Lang.t("None") : "–")
                    label: Lang.t("Updates")
                }
                StatTile {
                    icon: "memory"; hue: 1; color: M3.Md.surfaceContainerHigh
                    value: !Firmware.installed ? Lang.t("Not set up") : (Firmware.updates.length > 0 ? String(Firmware.updates.length) : Lang.t("Current"))
                    label: Lang.t("Firmware")
                }
                StatTile {
                    icon: "settings_backup_restore"; hue: 3; color: M3.Md.surfaceContainerHigh
                    value: !Backup.ready ? Lang.t("Not set up") : (page.lastSnapshotText || Lang.t("None yet"))
                    label: Lang.t("Last snapshot")
                }
            }
        }
    }

    // How the last job went wrong.
    Rectangle {
        Layout.fillWidth: true
        visible: !page.working && Packages.problem.length > 0
        implicitHeight: problemRow.implicitHeight + 28
        radius: Theme.cornerXL
        color: M3.Md.errorContainer
        RowLayout {
            id: problemRow
            x: 18
            width: parent.width - 36
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            MIcon { icon: "error"; size: 26; color: M3.Md.errorContainerInk }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: Packages.problem
                font.weight: Font.DemiBold
                color: M3.Md.errorContainerInk
            }
        }
    }

    // Search
    Rectangle {
        Layout.fillWidth: true
        visible: Packages.available && !page.embedded
        implicitHeight: 58
        radius: field.activeFocus ? Theme.cornerL : height / 2
        color: M3.Md.surfaceContainer
        border.width: field.activeFocus ? 2 : 0
        border.color: M3.Md.primary
        Behavior on radius { Spring {} }

        MIcon { id: glass; x: 20; anchors.verticalCenter: parent.verticalCenter; icon: "search"; size: 24; color: M3.Md.surfaceVariantInk }
        TextInput {
            id: field
            anchors.left: glass.right
            anchors.leftMargin: 12
            anchors.right: spin.left
            anchors.rightMargin: 12
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            maximumLength: 60
            color: M3.Md.surfaceInk
            selectionColor: M3.Md.primaryContainer
            font.family: Theme.font
            font.features: ({ "liga": 0, "clig": 0 })
            font.pixelSize: Theme.textTitle
            clip: true
            onTextEdited: typed.restart()
            Keys.onReturnPressed: { typed.stop(); Packages.search(text) }
            Keys.onEnterPressed: { typed.stop(); Packages.search(text) }
            Label {
                visible: field.text.length === 0
                anchors.verticalCenter: parent.verticalCenter
                text: Lang.t("Which app are you looking for?")
                font.pixelSize: Theme.textTitle
                color: M3.Md.surfaceVariantInk
            }
        }
        MIcon {
            id: spin
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            icon: "progress_activity"
            size: 22
            color: M3.Md.primary
            opacity: Packages.searching ? 1 : 0
            Behavior on opacity { Fade {} }
            RotationAnimation on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: Packages.searching }
        }
    }

    // ---- popular apps, while nothing is searched ------------------------------------------
    // A click searches for the app, so the source can be picked from the results.
    readonly property var popular: [
        { name: "Firefox", query: "firefox", icon: "firefox", ids: ["firefox"] },
        { name: "Chromium", query: "chromium", icon: "chromium", ids: ["chromium"] },
        { name: "Thunderbird", query: "thunderbird", icon: "thunderbird", ids: ["thunderbird", "org.mozilla.thunderbird"] },
        { name: "VLC", query: "vlc", icon: "vlc", ids: ["vlc", "org.videolan.vlc"] },
        { name: "GIMP", query: "gimp", icon: "gimp", ids: ["gimp", "org.gimp.gimp"] },
        { name: "Krita", query: "krita", icon: "krita", ids: ["org.kde.krita", "krita"] },
        { name: "Blender", query: "blender", icon: "blender", ids: ["blender", "org.blender.blender"] },
        { name: "LibreOffice", query: "libreoffice-fresh", icon: "libreoffice-main", ids: ["libreoffice-startcenter", "startcenter"] },
        { name: "OBS Studio", query: "obs-studio", icon: "com.obsproject.Studio", ids: ["com.obsproject.studio"] },
        { name: "Steam", query: "steam", icon: "steam", ids: ["steam"] },
        { name: "Discord", query: "discord", icon: "discord", ids: ["discord", "com.discordapp.discord"] },
        { name: "VS Code", query: "code", icon: "visual-studio-code", ids: ["code", "code-oss", "visual-studio-code"] }
    ]
    // Groups shown as large cards; a click lists their apps below.
    readonly property var groups: [
        { id: "games", name: Lang.t("For gaming"), icon: "sports_esports", tone: 2, apps: [
            { name: "Heroic", query: "heroic-games-launcher", icon: "com.heroicgameslauncher.hgl", ids: ["heroic", "com.heroicgameslauncher.hgl"] },
            { name: "Lutris", query: "lutris", icon: "lutris", ids: ["net.lutris.lutris", "lutris"] },
            { name: "ProtonUp-Qt", query: "protonup-qt", icon: "net.davidotek.pupgui2", ids: ["net.davidotek.pupgui2", "protonup-qt"] },
            { name: "Bottles", query: "bottles", icon: "com.usebottles.bottles", ids: ["com.usebottles.bottles"] }] },
        { id: "creative", name: Lang.t("Creative"), icon: "brush", tone: 1, apps: [
            { name: "Krita", query: "krita", icon: "krita", ids: ["org.kde.krita", "krita"] },
            { name: "Blender", query: "blender", icon: "blender", ids: ["blender", "org.blender.blender"] },
            { name: "Kdenlive", query: "kdenlive", icon: "kdenlive", ids: ["org.kde.kdenlive", "kdenlive"] },
            { name: "Aseprite", query: "aseprite", icon: "aseprite", ids: ["aseprite"] }] },
        { id: "office", name: Lang.t("Office"), icon: "work", tone: 0, apps: [
            { name: "LibreOffice", query: "libreoffice-fresh", icon: "libreoffice-main", ids: ["libreoffice-startcenter", "startcenter"] },
            { name: "Obsidian", query: "obsidian", icon: "obsidian", ids: ["obsidian", "md.obsidian.obsidian"] },
            { name: "Thunderbird", query: "thunderbird", icon: "thunderbird", ids: ["thunderbird", "org.mozilla.thunderbird"] }] }
    ]
    property string group: ""
    readonly property var shownApps: group ? groups.find(g => g.id === group).apps : popular
    function groupFill(t) { return t === 2 ? M3.Md.tertiaryContainer : t === 1 ? M3.Md.secondaryContainer : M3.Md.primaryContainer }
    function groupInk(t) { return t === 2 ? M3.Md.tertiaryContainerInk : t === 1 ? M3.Md.secondaryContainerInk : M3.Md.primaryContainerInk }
    function hasApp(ids) {
        return DesktopEntries.applications.values.some(e => ids.includes(String(e.id).toLowerCase().replace(/\.desktop$/, "")))
    }
    function find(text) { field.text = text; typed.stop(); Packages.search(text) }
    readonly property int cols: width > 900 ? 4 : (width > 620 ? 3 : 2)

    GridLayout {
        Layout.fillWidth: true
        visible: Packages.available && field.text.trim().length < 2
        columns: page.width > 700 ? 3 : 1
        columnSpacing: 12; rowSpacing: 12
        Repeater {
            model: page.groups
            Pressable {
                id: grpCard
                required property var modelData
                readonly property bool open: page.group === modelData.id
                readonly property color ink: page.groupInk(modelData.tone)
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 168
                color: page.groupFill(modelData.tone)
                restRadius: Theme.cornerXL
                pressedRadius: Theme.cornerL
                onClicked: page.group = open ? "" : modelData.id
                Blob { x: 20; y: 20; size: 56; lobes: 9; fill: M3.Md.alpha(grpCard.ink, 0.15)
                    M3.Icon { anchors.centerIn: parent; size: 28; name: grpCard.modelData.icon; filled: true; color: grpCard.ink } }
                M3.Icon { visible: grpCard.open; x: parent.width - 44; y: 20; name: "check_circle"; filled: true; color: grpCard.ink }
                Column {
                    x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 20; width: parent.width - 40
                    M3.Txt { role: "titleLarge"; emphasized: true; text: grpCard.modelData.name; color: grpCard.ink }
                    M3.Txt { width: parent.width; role: "bodyMedium"; text: grpCard.modelData.apps.map(a => a.name).join(", "); color: grpCard.ink; opacity: 0.85; elide: Text.ElideRight }
                }
            }
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        visible: Packages.available && field.text.trim().length < 2
        spacing: 10
        Label {
            Layout.leftMargin: 4
            text: page.group ? page.groups.find(g => g.id === page.group).name : Lang.t("Popular apps")
            font.pixelSize: Theme.textLabel + 1
            font.weight: Font.Bold
            color: M3.Md.surfaceVariantInk
        }
        GridLayout {
            Layout.fillWidth: true
            columns: page.cols
            columnSpacing: 10
            rowSpacing: 10
            Repeater {
                model: page.shownApps
                Pressable {
                    id: pop
                    required property var modelData
                    readonly property bool have: page.hasApp(modelData.ids)
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 76
                    color: M3.Md.surfaceContainer
                    restRadius: Theme.cornerXL
                    pressedRadius: Theme.cornerL
                    onClicked: page.find(modelData.query)
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 16
                        anchors.rightMargin: 14
                        spacing: 14
                        AppIcon { size: 40; icon: pop.modelData.icon; name: pop.modelData.name }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0
                            Label { Layout.fillWidth: true; text: pop.modelData.name; elide: Text.ElideRight; font.weight: Font.Bold }
                            Label {
                                Layout.fillWidth: true
                                text: pop.have ? Lang.t("Installed") : Lang.t("Get")
                                elide: Text.ElideRight
                                font.pixelSize: Theme.textLabel
                                color: pop.have ? M3.Md.primary : M3.Md.surfaceVariantInk
                            }
                        }
                    }
                }
            }
        }
    }

    M3.ListGroup {
        visible: Packages.available && field.text.trim().length < 2
        Layout.fillWidth: true
        title: Lang.t("Updates")
        // ---- firmware -------------------------------------------------------------------
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "memory"; accent: 1; lobes: 0
            headline: Firmware.updates.length > 0 ? Lang.t("Firmware updates") : Lang.t("Firmware")
            supporting: !Firmware.read ? ""
                : !Firmware.installed ? Lang.t("Updates for the BIOS, SSD, dock and other devices, straight from their makers. Needs fwupd.")
                : Firmware.needsRestart ? Lang.t("Restart the computer to finish the firmware update.")
                : Firmware.updates.length > 0 ? Firmware.updates.map(u => u.name + "  " + u.from + " → " + u.to).join("\n")
                : Firmware.checking ? Lang.t("Asking the makers for new firmware…")
                : (Firmware.devices > 0 ? Lang.t("Up to date. %1 devices here get firmware this way.", Firmware.devices)
                    : Lang.t("No device here gets firmware this way."))
                    + (Firmware.checkedAt.length > 0 ? " " + Lang.t("Checked at %1.", Firmware.checkedAt) : "")
            trailing: Component {
                M3.Button {
                    visible: Firmware.read
                    variant: !Firmware.installed || Firmware.updates.length > 0 ? "filled" : "tonal"
                    text: !Firmware.installed ? Lang.t("Install")
                        : Firmware.updates.length > 0 ? Lang.t("Update")
                        : (Firmware.checking ? Lang.t("Checking…") : Lang.t("Check"))
                    interactive: Packages.busy.length === 0 && !Firmware.checking
                    opacity: interactive ? 1 : 0.5
                    onClicked: !Firmware.installed ? Packages.install({ source: "pacman", id: "fwupd", name: "fwupd" })
                        : (Firmware.updates.length > 0 ? Firmware.updateAll() : Firmware.check())
                }
            }
        }

        // ---- snapshots ------------------------------------------------------------------
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "settings_backup_restore"; accent: 3; lobes: 4
            headline: Lang.t("Snapshot before updating")
            supporting: !Backup.read ? ""
                : !Backup.installed ? Lang.t("Saves the system before each update, so a broken update can be undone. Your own files are not touched. Needs Timeshift.")
                : !Backup.ready ? Lang.t("Timeshift cannot make snapshots of this file system (%1).", Backup.fs)
                : page.lastSnapshotText.length > 0 ? Lang.t("Last snapshot: %1. The newest three are kept.", page.lastSnapshotText)
                : Backup.fs === "btrfs" ? Lang.t("Takes a moment and hardly needs space. The newest three are kept.")
                : Lang.t("The first one copies the system (about %1 GB, %2 GB are free); later ones only store what changed. The newest three are kept.", Backup.systemGb, Backup.freeGb)
            toggle: Backup.ready
            checked: Config.snapshotBeforeUpdate
            interactive: Backup.ready
            onClicked: Config.snapshotBeforeUpdate = !Config.snapshotBeforeUpdate
            trailing: Component {
                M3.Button {
                    visible: Backup.read && !Backup.installed
                    text: Lang.t("Install")
                    interactive: Packages.busy.length === 0
                    onClicked: Packages.install({ source: "pacman", id: "timeshift", name: "Timeshift" })
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            visible: Backup.ready
            icon: "history"; accent: 5; lobes: 8
            headline: Lang.t("Snapshots")
            supporting: Lang.t("See, restore or delete them in Timeshift. If the computer no longer starts, Timeshift on a live USB stick restores them too.")
            onClicked: Backup.openTimeshift()
            trailing: Component {
                Row {
                    spacing: 8
                    M3.Button {
                        anchors.verticalCenter: parent.verticalCenter
                        variant: "tonal"
                        text: Lang.t("Snapshot now")
                        interactive: Packages.busy.length === 0
                        onClicked: Backup.snapshotNow()
                    }
                    M3.Icon { anchors.verticalCenter: parent.verticalCenter; name: "arrow_outward"; size: 22; color: M3.Md.surfaceVariantInk }
                }
            }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "notifications"; accent: 4; lobes: 5
            headline: Lang.t("Tell me about updates")
            supporting: Lang.t("Looks twice a day and notifies you once when updates are waiting.")
            toggle: true; checked: Config.updateNotify
            onClicked: Config.updateNotify = !Config.updateNotify
        }
    }

    Label {
        Layout.fillWidth: true
        Layout.topMargin: 20
        visible: Packages.available && field.text.trim().length >= 2 && !Packages.searching && Packages.results.length === 0 && Packages.query === field.text.trim()
        horizontalAlignment: Text.AlignHCenter
        text: Lang.t("Nothing found for \"%1\".", field.text.trim())
        color: M3.Md.surfaceVariantInk
    }

    // ---- results: cards with the app's logo ----------------------------------------------
    GridLayout {
        Layout.fillWidth: true
        visible: Packages.results.length > 0 && field.text.trim().length >= 2
        columns: page.width > 700 ? 2 : 1
        columnSpacing: 10
        rowSpacing: 10
        Repeater {
            model: Packages.results
            Rectangle {
                id: row
                required property var modelData
                required property int index
                readonly property string key: modelData.source + ":" + modelData.id
                readonly property bool working: Packages.installingApps.some(a => Packages.sameApp(a, modelData))
                    || (Packages.busyKind === "remove" && Packages.busy === modelData.name)
                readonly property bool hot: page.armed === key
                readonly property string logo: page.logo(modelData)
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                implicitHeight: Math.max(132, card.implicitHeight + 36)
                radius: Theme.cornerXL
                color: modelData.installed ? Theme.alpha(M3.Md.secondaryContainer, 0.55)
                    : mark.selected ? M3.Md.secondaryContainer : M3.Md.surfaceContainer
                Behavior on color { Tint {} }
                // Cards arrive one after the other.
                NumberAnimation on opacity { from: 0; to: 1; duration: Motion.effectsSlow }
                transform: Translate { id: rise }
                NumberAnimation { target: rise; property: "y"; from: 14 + Math.min(row.index, 8) * 6; to: 0; running: true; duration: Motion.spatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve }

                ColumnLayout {
                    id: card
                    x: 18
                    y: 18
                    width: parent.width - 36
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14
                        Item {
                            implicitWidth: 52
                            implicitHeight: 52
                            AppIcon { anchors.fill: parent; visible: row.logo.length > 0; icon: row.logo; name: row.modelData.name; size: 52 }
                            Blob {
                                anchors.fill: parent
                                visible: row.logo.length === 0
                                lobes: [8, 0, 4, 5][row.index % 4]
                                fill: M3.Md.accent(row.index % 6)
                                MIcon {
                                    anchors.centerIn: parent
                                    icon: row.modelData.source === "flatpak" ? "deployed_code" : (row.modelData.source === "aur" ? "construction" : "package_2")
                                    size: 24
                                    color: M3.Md.accentInk(row.index % 6)
                                }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label { Layout.fillWidth: true; text: row.modelData.name; elide: Text.ElideRight; font.pixelSize: Theme.textTitle; font.weight: Font.Bold }
                            Label {
                                Layout.fillWidth: true
                                text: (row.modelData.source === "flatpak" ? "Flathub" : row.modelData.repo) + (row.modelData.version ? "  ·  " + row.modelData.version : "")
                                    + (row.modelData.source === "aur" ? "  ·  " + Lang.t("%1 votes", row.modelData.votes) : "")
                                elide: Text.ElideRight
                                font.pixelSize: Theme.textLabel
                                color: M3.Md.surfaceVariantInk
                            }
                        }
                        Pressable {
                            id: mark
                            Layout.alignment: Qt.AlignTop
                            implicitWidth: 40
                            implicitHeight: 40
                            visible: !row.modelData.installed
                            role: Accessible.CheckBox
                            checkable: true
                            selected: Packages.marked(row.modelData)
                            label: selected ? Lang.t("Deselect %1", row.modelData.name) : Lang.t("Select %1", row.modelData.name)
                            enabledInput: !page.working
                            onClicked: Packages.toggleApp(row.modelData)
                            Rectangle {
                                anchors.centerIn: parent
                                width: 24
                                height: width
                                radius: width / 2
                                color: mark.selected ? M3.Md.primary : "transparent"
                                border.width: 2
                                border.color: mark.selected || mark.hovered ? M3.Md.primary : Theme.alpha(M3.Md.surfaceVariantInk, 0.75)
                                MIcon {
                                    anchors.centerIn: parent
                                    visible: mark.selected
                                    icon: "check"
                                    size: 18
                                    color: M3.Md.primaryInk
                                }
                            }
                        }
                    }
                    Label {
                        Layout.fillWidth: true
                        text: (row.modelData.summary || row.modelData.id)
                            + (row.modelData.outOfDate ? "  ·  " + Lang.t("marked out of date") : "")
                        wrapMode: Text.Wrap
                        maximumLineCount: 2
                        elide: Text.ElideRight
                        font.pixelSize: Theme.textLabel + 1
                        color: M3.Md.surfaceVariantInk
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Label {
                            Layout.fillWidth: true
                            visible: row.modelData.installed
                            text: "✓ " + Lang.t("Installed")
                            font.pixelSize: Theme.textLabel
                            font.weight: Font.Bold
                            color: M3.Md.primary
                        }
                        Item { Layout.fillWidth: true; visible: !row.modelData.installed }
                        // AUR: look at the package's page (and its build script) first.
                        IconBtn {
                            visible: row.modelData.source === "aur"
                            icon: "open_in_new"
                            size: 40
                            tonal: true
                            onClicked: Apps.openUrl("https://aur.archlinux.org/packages/" + row.modelData.id)
                        }
                        Pressable {
                            visible: !row.modelData.installed || Packages.removable(row.modelData)
                            implicitWidth: act.implicitWidth + 36
                            implicitHeight: 42
                            enabledInput: Packages.busy.length === 0
                            opacity: enabledInput || row.working ? 1 : 0.5
                            color: row.modelData.installed ? (row.hot ? M3.Md.errorContainer : M3.Md.surfaceContainerHigh) : M3.Md.primary
                            restRadius: row.hot ? Theme.cornerM : Theme.cornerFull
                            Behavior on color { Tint {} }
                            onClicked: {
                                if (!row.modelData.installed) { Packages.install(row.modelData); return }
                                if (!row.hot) { page.armed = row.key; disarm.restart(); return }
                                page.armed = ""
                                Packages.remove(row.modelData)
                            }
                            Label {
                                id: act
                                anchors.centerIn: parent
                                text: row.working ? "…" : (!row.modelData.installed ? Lang.t("Install") : (row.hot ? Lang.t("Really remove?") : Lang.t("Remove")))
                                font.weight: Font.Bold
                                color: row.modelData.installed ? (row.hot ? M3.Md.errorContainerInk : M3.Md.surfaceInk) : M3.Md.primaryInk
                            }
                        }
                    }
                }
            }
        }
    }

    M3.ListGroup {
        visible: Packages.hasPacman
        Layout.fillWidth: true
        title: "AUR"
        M3.ListItem {
            width: parent?.width ?? 0
            icon: "construction"; accent: 5; lobes: 4
            headline: Lang.t("Also search the AUR")
            supporting: Lang.t("Packages that other Arch users made. Nobody checks them, and building one runs its script on your computer, so only install ones you trust. Each has a page to look at first.")
                + (Packages.aurHelper.length > 0 ? " " + Lang.t("Installed with %1.", Packages.aurHelper) : " " + Lang.t("Voidline builds them itself; updates for them come with an AUR helper such as paru."))
            toggle: true; checked: Config.aurSearch
            onClicked: { Config.aurSearch = !Config.aurSearch; if (field.text.trim().length > 1) Packages.search(field.text) }
        }
        M3.ListItem {
            width: parent?.width ?? 0
            visible: Packages.aurHelper.length === 0
            icon: "handyman"; accent: 2; lobes: 8
            headline: Lang.t("Set up an AUR helper")
            supporting: Lang.t("Installs paru, the helper most Arch users use. AUR packages then also get updates with \"Update everything\", and ones that need other AUR packages work too.")
            trailing: Component {
                M3.Button {
                    text: Lang.t("Set up")
                    interactive: Packages.busy.length === 0
                    opacity: interactive ? 1 : 0.5
                    onClicked: Packages.setupAurHelper()
                }
            }
        }
    }

    Label {
        Layout.fillWidth: true
        visible: Packages.available
        wrapMode: Text.Wrap
        font.pixelSize: Theme.textLabel
        color: M3.Md.surfaceVariantInk
        text: Packages.hasFlatpak ? Lang.t("Searches the system's packages and Flathub. System packages ask for your password.")
            : Lang.t("Searches the system's packages; installing asks for your password. Install the package flatpak to search Flathub as well.")
    }

    // A text button: tonal or filled.
}
