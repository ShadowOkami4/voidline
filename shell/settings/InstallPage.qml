import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

// Find apps and install them, without a terminal. Searches the system's
// packages and, when Flatpak is there, Flathub.
ColumnLayout {
    id: page
    spacing: 24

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
        field.forceActiveFocus()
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
        color: Theme.inkMuted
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
                color: Theme.primary
                label: Lang.t("Install selected")
                onClicked: Packages.installSelected()
                Row {
                    id: action
                    anchors.centerIn: parent
                    spacing: 8
                    MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "download"; size: 20; color: Theme.inkOnPrimary }
                    Label { anchors.verticalCenter: parent.verticalCenter; text: Lang.t("Install selected"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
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
                        color: Theme.surfaceContainerHighest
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
                                    fill: Theme.hueContainer(picked.index % 6)
                                    MIcon {
                                        anchors.centerIn: parent
                                        icon: picked.modelData.source === "flatpak" ? "deployed_code" : picked.modelData.source === "aur" ? "construction" : "package_2"
                                        size: 22
                                        color: Theme.hueInk(picked.index % 6)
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
                                    color: Theme.inkMuted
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
        visible: Packages.available && !page.reviewing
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
            color: Theme.primary
            restRadius: Theme.cornerFull
            onClicked: Packages.updateAll()
            Label { id: go; anchors.centerIn: parent; text: Lang.t("Update"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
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
                    color: Theme.alpha(Theme.inkOnPrimaryContainer, 0.15)
                    Rectangle {
                        width: parent.width * Math.max(0, Packages.fraction)
                        height: parent.height
                        radius: 4
                        color: Theme.primary
                        Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                    }
                }
                Label {
                    Layout.fillWidth: true
                    visible: text.length > 0
                    elide: Text.ElideRight
                    text: Packages.progress
                    font.pixelSize: Theme.textLabelS
                    color: Theme.alpha(Theme.inkOnPrimaryContainer, 0.6)
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 10
                StatTile {
                    icon: "package_2"; hue: 2; color: Theme.surfaceContainerHighest
                    value: Packages.updates > 0 ? String(Packages.updates) : (Packages.updates === 0 ? Lang.t("None") : "–")
                    label: Lang.t("Updates")
                }
                StatTile {
                    icon: "memory"; hue: 1; color: Theme.surfaceContainerHighest
                    value: !Firmware.installed ? Lang.t("Not set up") : (Firmware.updates.length > 0 ? String(Firmware.updates.length) : Lang.t("Current"))
                    label: Lang.t("Firmware")
                }
                StatTile {
                    icon: "settings_backup_restore"; hue: 3; color: Theme.surfaceContainerHighest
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
        color: Theme.errorContainer
        RowLayout {
            id: problemRow
            x: 18
            width: parent.width - 36
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            MIcon { icon: "error"; size: 26; color: Theme.inkOnErrorContainer }
            Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                text: Packages.problem
                font.weight: Font.DemiBold
                color: Theme.inkOnErrorContainer
            }
        }
    }

    // Search
    Rectangle {
        Layout.fillWidth: true
        visible: Packages.available
        implicitHeight: 58
        radius: field.activeFocus ? Theme.cornerL : height / 2
        color: Theme.surfaceContainerHigh
        border.width: field.activeFocus ? 2 : 0
        border.color: Theme.primary
        Behavior on radius { Spring {} }

        MIcon { id: glass; x: 20; anchors.verticalCenter: parent.verticalCenter; icon: "search"; size: 24; color: Theme.inkMuted }
        TextInput {
            id: field
            anchors.left: glass.right
            anchors.leftMargin: 12
            anchors.right: spin.left
            anchors.rightMargin: 12
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            maximumLength: 60
            color: Theme.ink
            selectionColor: Theme.primaryContainer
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
                color: Theme.inkMuted
            }
        }
        MIcon {
            id: spin
            anchors.right: parent.right
            anchors.rightMargin: 20
            anchors.verticalCenter: parent.verticalCenter
            icon: "progress_activity"
            size: 22
            color: Theme.primary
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
    function hasApp(ids) {
        return DesktopEntries.applications.values.some(e => ids.includes(String(e.id).toLowerCase().replace(/\.desktop$/, "")))
    }
    function find(text) { field.text = text; typed.stop(); Packages.search(text) }
    readonly property int cols: width > 900 ? 4 : (width > 620 ? 3 : 2)

    ColumnLayout {
        Layout.fillWidth: true
        visible: Packages.available && field.text.trim().length < 2
        spacing: 10
        Label {
            Layout.leftMargin: 4
            text: Lang.t("Popular apps")
            font.pixelSize: Theme.textLabel + 1
            font.weight: Font.Bold
            color: Theme.inkMuted
        }
        GridLayout {
            Layout.fillWidth: true
            columns: page.cols
            columnSpacing: 10
            rowSpacing: 10
            Repeater {
                model: page.popular
                Pressable {
                    id: pop
                    required property var modelData
                    readonly property bool have: page.hasApp(modelData.ids)
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 76
                    color: Theme.surfaceContainerHigh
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
                                color: pop.have ? Theme.primary : Theme.inkMuted
                            }
                        }
                    }
                }
            }
        }
    }

    SegGroup {
        visible: Packages.available && field.text.trim().length < 2
        title: Lang.t("Updates")
        // ---- firmware -------------------------------------------------------------------
        SegItem {
            icon: "memory"
            hue: 1
            lobes: 0
            title: Firmware.updates.length > 0 ? Lang.t("Firmware updates") : Lang.t("Firmware")
            description: !Firmware.read ? ""
                : !Firmware.installed ? Lang.t("Updates for the BIOS, SSD, dock and other devices, straight from their makers. Needs fwupd.")
                : Firmware.needsRestart ? Lang.t("Restart the computer to finish the firmware update.")
                : Firmware.updates.length > 0 ? Firmware.updates.map(u => u.name + "  " + u.from + " → " + u.to).join("\n")
                : Firmware.checking ? Lang.t("Asking the makers for new firmware…")
                : (Firmware.devices > 0 ? Lang.t("Up to date. %1 devices here get firmware this way.", Firmware.devices)
                    : Lang.t("No device here gets firmware this way."))
                    + (Firmware.checkedAt.length > 0 ? " " + Lang.t("Checked at %1.", Firmware.checkedAt) : "")
            Btn {
                visible: Firmware.read
                filled: !Firmware.installed || Firmware.updates.length > 0
                text: !Firmware.installed ? Lang.t("Install")
                    : Firmware.updates.length > 0 ? Lang.t("Update")
                    : (Firmware.checking ? Lang.t("Checking…") : Lang.t("Check"))
                enabledInput: Packages.busy.length === 0 && !Firmware.checking
                onClicked: !Firmware.installed ? Packages.install({ source: "pacman", id: "fwupd", name: "fwupd" })
                    : (Firmware.updates.length > 0 ? Firmware.updateAll() : Firmware.check())
            }
        }

        // ---- snapshots ------------------------------------------------------------------
        SegItem {
            icon: "settings_backup_restore"
            hue: 3
            lobes: 4
            title: Lang.t("Snapshot before updating")
            description: !Backup.read ? ""
                : !Backup.installed ? Lang.t("Saves the system before each update, so a broken update can be undone. Your own files are not touched. Needs Timeshift.")
                : !Backup.ready ? Lang.t("Timeshift cannot make snapshots of this file system (%1).", Backup.fs)
                : page.lastSnapshotText.length > 0 ? Lang.t("Last snapshot: %1. The newest three are kept.", page.lastSnapshotText)
                : Backup.fs === "btrfs" ? Lang.t("Takes a moment and hardly needs space. The newest three are kept.")
                : Lang.t("The first one copies the system (about %1 GB, %2 GB are free); later ones only store what changed. The newest three are kept.", Backup.systemGb, Backup.freeGb)
            Btn {
                visible: Backup.read && !Backup.installed
                filled: true
                text: Lang.t("Install")
                enabledInput: Packages.busy.length === 0
                onClicked: Packages.install({ source: "pacman", id: "timeshift", name: "Timeshift" })
            }
            Toggle {
                visible: Backup.ready
                checked: Config.snapshotBeforeUpdate
                onToggled: v => Config.snapshotBeforeUpdate = v
            }
        }
        SegItem {
            visible: Backup.ready
            icon: "history"
            hue: 5
            lobes: 8
            title: Lang.t("Snapshots")
            description: Lang.t("See, restore or delete them in Timeshift. If the computer no longer starts, Timeshift on a live USB stick restores them too.")
            clickable: true
            onClicked: Backup.openTimeshift()
            Row {
                spacing: 10
                Btn {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Lang.t("Snapshot now")
                    enabledInput: Packages.busy.length === 0
                    onClicked: Backup.snapshotNow()
                }
                MIcon { anchors.verticalCenter: parent.verticalCenter; icon: "arrow_outward"; size: 22; color: Theme.inkMuted }
            }
        }

        SegItem {
            icon: "notifications"
            hue: 4
            lobes: 5
            title: Lang.t("Tell me about updates")
            description: Lang.t("Looks twice a day and notifies you once when updates are waiting.")
            Toggle { checked: Config.updateNotify; onToggled: v => Config.updateNotify = v }
        }
    }

    Label {
        Layout.fillWidth: true
        Layout.topMargin: 20
        visible: Packages.available && field.text.trim().length >= 2 && !Packages.searching && Packages.results.length === 0 && Packages.query === field.text.trim()
        horizontalAlignment: Text.AlignHCenter
        text: Lang.t("Nothing found for \"%1\".", field.text.trim())
        color: Theme.inkMuted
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
                color: modelData.installed ? Theme.alpha(Theme.secondaryContainer, 0.55)
                    : mark.selected ? Theme.secondaryContainer : Theme.surfaceContainerHigh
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
                                fill: Theme.hueContainer(row.index % 6)
                                MIcon {
                                    anchors.centerIn: parent
                                    icon: row.modelData.source === "flatpak" ? "deployed_code" : (row.modelData.source === "aur" ? "construction" : "package_2")
                                    size: 24
                                    color: Theme.hueInk(row.index % 6)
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
                                color: Theme.inkMuted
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
                                color: mark.selected ? Theme.primary : "transparent"
                                border.width: 2
                                border.color: mark.selected || mark.hovered ? Theme.primary : Theme.alpha(Theme.inkMuted, 0.75)
                                MIcon {
                                    anchors.centerIn: parent
                                    visible: mark.selected
                                    icon: "check"
                                    size: 18
                                    color: Theme.inkOnPrimary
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
                        color: Theme.inkMuted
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
                            color: Theme.primary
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
                            color: row.modelData.installed ? (row.hot ? Theme.errorContainer : Theme.surfaceContainerHighest) : Theme.primary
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
                                color: row.modelData.installed ? (row.hot ? Theme.inkOnErrorContainer : Theme.ink) : Theme.inkOnPrimary
                            }
                        }
                    }
                }
            }
        }
    }

    SegGroup {
        visible: Packages.hasPacman
        title: "AUR"
        SegItem {
            icon: "construction"
            hue: 5
            lobes: 4
            title: Lang.t("Also search the AUR")
            description: Lang.t("Packages that other Arch users made. Nobody checks them, and building one runs its script on your computer, so only install ones you trust. Each has a page to look at first.")
                + (Packages.aurHelper.length > 0 ? " " + Lang.t("Installed with %1.", Packages.aurHelper) : " " + Lang.t("Voidline builds them itself; updates for them come with an AUR helper such as paru."))
            Toggle { checked: Config.aurSearch; onToggled: v => { Config.aurSearch = v; if (field.text.trim().length > 1) Packages.search(field.text) } }
        }
        SegItem {
            visible: Packages.aurHelper.length === 0
            icon: "handyman"
            hue: 2
            lobes: 8
            title: Lang.t("Set up an AUR helper")
            description: Lang.t("Installs paru, the helper most Arch users use. AUR packages then also get updates with \"Update everything\", and ones that need other AUR packages work too.")
            Pressable {
                width: setupLabel.implicitWidth + 36
                height: 44
                enabledInput: Packages.busy.length === 0
                opacity: enabledInput ? 1 : 0.5
                color: Theme.primary
                restRadius: Theme.cornerFull
                onClicked: Packages.setupAurHelper()
                Label { id: setupLabel; anchors.centerIn: parent; text: Lang.t("Set up"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
            }
        }
    }

    Label {
        Layout.fillWidth: true
        visible: Packages.available
        wrapMode: Text.Wrap
        font.pixelSize: Theme.textLabel
        color: Theme.inkMuted
        text: Packages.hasFlatpak ? Lang.t("Searches the system's packages and Flathub. System packages ask for your password.")
            : Lang.t("Searches the system's packages; installing asks for your password. Install the package flatpak to search Flathub as well.")
    }

    // A text button: tonal or filled.
    component Btn: Pressable {
        id: btn
        property string text: ""
        property bool filled: false
        width: Math.max(92, btnLabel.implicitWidth + 36)
        height: 40
        opacity: enabledInput ? 1 : 0.5
        color: filled ? Theme.primary : Theme.surfaceContainerHighest
        tint: filled ? Theme.inkOnPrimary : Theme.ink
        Label {
            id: btnLabel
            anchors.centerIn: parent
            text: btn.text
            font.pixelSize: Theme.textLabel + 1
            font.weight: Font.DemiBold
            color: btn.filled ? Theme.inkOnPrimary : Theme.ink
        }
    }
}
