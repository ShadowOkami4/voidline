import Quickshell
import QtQuick
import QtQuick.Layouts
import qs.core
import qs.services
import qs.widgets

ColumnLayout {
    spacing: 24
    SegGroup {
        title: Lang.t("External apps")
        SegItem {
            icon: "palette"
            hue: 0
            lobes: 8
            title: Lang.t("Theme other apps")
            description: Lang.t("Turn off to undo Voidline’s theme changes. Your choices below are remembered.")
            Toggle { checked: Config.themeExternal; onToggled: v => Config.themeExternal = v }
        }
        SegItem {
            enabled: Config.themeExternal
            opacity: enabled ? 1 : 0.55
            icon: "contrast"
            hue: 5
            lobes: 5
            title: Lang.t("Apps follow dark and light")
            description: Lang.t("Sync the desktop colour scheme and the GTK 3 dark preference.")
            Toggle { checked: Config.syncAppTheme; onToggled: v => Config.syncAppTheme = v }
        }
        SegItem {
            enabled: Config.themeExternal
            opacity: enabled ? 1 : 0.55
            icon: "format_color_fill"
            hue: 4
            lobes: 4
            title: Lang.t("Apps use Voidline's colours")
            description: Lang.t("Apply the shell palette to GTK apps and file dialogs.")
            Toggle { checked: Config.appColors; onToggled: v => Config.appColors = v }
        }
        SegItem {
            enabled: Config.themeExternal && Config.appColors
            opacity: enabled ? 1 : 0.55
            icon: "folder"
            hue: 1
            lobes: 0
            title: Lang.t("Include Files (Nautilus) and GTK 4 apps")
            description: Lang.t("GTK 4 shares a stylesheet. This affects other GTK 4 apps too.")
            Toggle { checked: Config.tintGtk4; onToggled: v => Config.tintGtk4 = v }
        }
        SegItem {
            enabled: Config.themeExternal
            opacity: enabled ? 1 : 0.55
            icon: "terminal"
            hue: 3
            lobes: 7
            title: Lang.t("Terminal uses Voidline's colours")
            description: Lang.t("Ghostty takes the palette and switches with it, also in windows already open.")
            Toggle { checked: Config.terminalColors; onToggled: v => Config.terminalColors = v }
        }
    }

    SegGroup {
        title: Lang.t("Theme backup")
        SegItem {
            icon: Appearance.themeError ? "warning" : "backup"
            hue: 2
            lobes: 6
            title: Appearance.themeError ? Lang.t("Could not apply the app theme")
                : Appearance.themeReady ? Lang.t("Original snapshot saved") : Lang.t("Checking theme backup…")
            description: Appearance.themeError ? Lang.t("Check the backup and file permissions before retrying.")
                : Lang.t("Saved once before syncing. Existing installations may already include Voidline colours. Later edits are kept.")
            IconBtn {
                icon: "folder_open"
                label: Lang.t("Open backup folder")
                enabled: Appearance.themeReady
                onClicked: Quickshell.execDetached(["xdg-open", Appearance.backupDir])
            }
        }
    }
}
