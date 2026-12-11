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

    // What is happening right now, or how the last job ended.
    Rectangle {
        Layout.fillWidth: true
        visible: Packages.busy.length > 0 || Packages.problem.length > 0
        implicitHeight: status.implicitHeight + 28
        radius: Theme.cornerXL
        color: Packages.busy.length > 0 ? Theme.secondaryContainer : Theme.errorContainer
        Behavior on color { Tint {} }
        RowLayout {
            id: status
            x: 18
            width: parent.width - 36
            anchors.verticalCenter: parent.verticalCenter
            spacing: 14
            MIcon {
                icon: Packages.busy.length > 0 ? "progress_activity" : "error"
                size: 26
                color: Packages.busy.length > 0 ? Theme.inkOnSecondaryContainer : Theme.inkOnErrorContainer
                RotationAnimation on rotation { from: 0; to: 360; duration: 900; loops: Animation.Infinite; running: Packages.busy.length > 0 }
                onIconChanged: rotation = 0
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 2
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    text: Packages.busy.length === 0 ? Packages.problem
                        : (Packages.busyKind === "remove" ? Lang.t("Removing %1…", Packages.busy)
                            : (Packages.busyKind === "update" ? Lang.t("Updating everything…") : Lang.t("Installing %1…", Packages.busy)))
                    font.weight: Font.DemiBold
                    color: Packages.busy.length > 0 ? Theme.inkOnSecondaryContainer : Theme.inkOnErrorContainer
                }
                // What it is doing, with sizes and speed where known.
                Label {
                    Layout.fillWidth: true
                    visible: Packages.busy.length > 0 && text.length > 0
                    wrapMode: Text.Wrap
                    text: Packages.status
                    color: Theme.inkOnSecondaryContainer
                }
                Rectangle {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    Layout.bottomMargin: 4
                    visible: Packages.busy.length > 0 && Packages.fraction >= 0
                    implicitHeight: 6
                    radius: 3
                    color: Qt.alpha(Theme.inkOnSecondaryContainer, 0.15)
                    Rectangle {
                        width: parent.width * Math.max(0, Packages.fraction)
                        height: parent.height
                        radius: 3
                        color: Theme.inkOnSecondaryContainer
                        Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
                    }
                }
                // The program's own last line, for those who want to know.
                Label {
                    Layout.fillWidth: true
                    visible: Packages.busy.length > 0 && text.length > 0
                    elide: Text.ElideRight
                    text: Packages.progress
                    font.pixelSize: Theme.textLabelS
                    color: Theme.inkOnSecondaryContainer
                    opacity: 0.6
                }
            }
        }
    }

    SegGroup {
        visible: Packages.available && field.text.trim().length < 2
        title: Lang.t("Up to date")
        SegItem {
            icon: "system_update_alt"
            hue: 2
            lobes: 8
            title: Lang.t("Update everything")
            description: Packages.updates > 0 ? Lang.t("%1 updates are waiting.", Packages.updates)
                : (Packages.updates === 0 ? Lang.t("Everything is up to date.") : Lang.t("Brings the system and all apps up to date."))
            Pressable {
                width: go.implicitWidth + 36
                height: 44
                enabledInput: Packages.busy.length === 0
                opacity: enabledInput ? 1 : 0.5
                color: Theme.primary
                restRadius: Theme.cornerFull
                onClicked: Packages.updateAll()
                Label { id: go; anchors.centerIn: parent; text: Lang.t("Update"); font.weight: Font.Bold; color: Theme.inkOnPrimary }
            }
        }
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

    SegGroup {
        visible: Packages.results.length > 0 && field.text.trim().length >= 2
        title: Lang.t("Found")
        Repeater {
            model: Packages.results
            SegItem {
                id: row
                required property var modelData
                required property int index
                readonly property string key: modelData.source + ":" + modelData.id
                readonly property bool working: Packages.busy === modelData.name
                readonly property bool hot: page.armed === key
                readonly property string logo: page.logo(modelData)
                appIcon: logo
                icon: logo.length > 0 ? "" : (modelData.installed ? "check_circle" : (modelData.source === "flatpak" ? "deployed_code" : (modelData.source === "aur" ? "construction" : "package_2")))
                hue: index % 6
                lobes: [8, 0, 4, 5][index % 4]
                title: modelData.name
                description: (modelData.summary || modelData.id) + "\n" + (modelData.source === "flatpak" ? "Flathub" : modelData.repo) + (modelData.version ? "  ·  " + modelData.version : "")
                    + (modelData.source === "aur" ? "  ·  " + Lang.t("%1 votes", modelData.votes) + (modelData.outOfDate ? "  ·  " + Lang.t("marked out of date") : "") : "")
                    + (modelData.installed ? "  ·  " + Lang.t("Installed") : "")
                // Rows arrive one after the other.
                NumberAnimation on opacity { from: 0; to: 1; duration: Motion.effectsSlow }
                transform: Translate { id: rise }
                NumberAnimation { target: rise; property: "y"; from: 14 + Math.min(row.index, 8) * 6; to: 0; running: true; duration: Motion.spatial; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.spatialCurve }

                // AUR: look at the package's page (and its build script) first.
                IconBtn {
                    visible: row.modelData.source === "aur"
                    anchors.right: action.left
                    anchors.rightMargin: 6
                    anchors.verticalCenter: action.verticalCenter
                    icon: "open_in_new"
                    size: 40
                    tonal: true
                    onClicked: Apps.openUrl("https://aur.archlinux.org/packages/" + row.modelData.id)
                }
                Pressable {
                    id: action
                    x: row.modelData.source === "aur" ? 46 : 0
                    visible: !row.modelData.installed || Packages.removable(row.modelData)
                    width: act.implicitWidth + 36
                    height: 44
                    enabledInput: Packages.busy.length === 0
                    opacity: enabledInput || row.working ? 1 : 0.5
                    color: row.modelData.installed ? (row.hot ? Theme.errorContainer : Theme.surfaceContainerHighest) : Theme.primary
                    restRadius: row.hot ? Theme.cornerM : Theme.cornerFull
                    Behavior on color { Tint {} }
                    Behavior on width { Spring {} }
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
