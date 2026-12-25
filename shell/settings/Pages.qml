pragma Singleton

import Quickshell
import QtQuick
import qs.core
import qs.compositor

// The pages of Settings: what the list in the window shows, and what the
// launcher finds when you type "bluetooth" or "wallpaper".
Singleton {
    readonly property string wmName: Compositor.name === "niri" ? "Niri" : (Compositor.name === "hyprland" ? "Hyprland" : Lang.t("Window manager"))
    readonly property var all: [
        { id: "home", icon: "home", lobes: 9, label: Lang.t("Home"), hint: Lang.t("Overview and quick actions"), words: Lang.t("home overview start status attention quick"), view: "HomePage.qml" },
        { section: Lang.t("Connections") },
        { id: "network", icon: "wifi", lobes: 8, label: Lang.t("Network"), hint: Lang.t("Wi-Fi and wired"), words: Lang.t("network wifi wlan internet ethernet lan password"), view: "NetworkPage.qml" },
        { id: "devices", icon: "devices_other", lobes: 9, label: Lang.t("Overview"), hint: Lang.t("Connected, batteries, drives"), words: Lang.t("devices connected battery mouse headphones controller overview"), view: "DevicesPage.qml" },
        { id: "bluetooth", icon: "bluetooth", lobes: 0, label: "Bluetooth", hint: Lang.t("Headphones, mice, keyboards"), words: Lang.t("bluetooth pair headphones speaker mouse keyboard device"), view: "BluetoothPage.qml" },
        { id: "phone", icon: "smartphone", lobes: 5, label: Lang.t("Phone"), hint: Lang.t("KDE Connect"), words: Lang.t("phone smartphone android iphone kde connect gsconnect notifications sms ring find battery clipboard share files pair"), view: "PhonePage.qml" },
        { section: Lang.t("Personalisation") },
        { id: "colours", icon: "palette", lobes: 4, label: Lang.t("Wallpaper & colours"), hint: Lang.t("Theme, accent, wallpaper"), words: Lang.t("wallpaper colour color accent dark light theme palette scheme style apps gtk qt icons icon theme cursor pointer night light warm nautilus backup live engine"), view: "ColoursPage.qml" },
        { id: "style", icon: "dashboard_customize", lobes: 8, label: Lang.t("Style"), hint: "Voidline, Windows, macOS", words: Lang.t("style layout taskbar dock bar windows macos voidline"), view: "StylePage.qml" },
        { id: "desktop", icon: "desktop_windows", lobes: 5, label: Lang.t("Desktop"), hint: Lang.t("Style at full size, bar colour"), words: Lang.t("desktop bar colour color tone tinted accent glass opacity taskbar size dock preview"), view: "DesktopPage.qml" },
        { id: "screens", icon: "web_stories", lobes: 9, label: Lang.t("Shell screens"), hint: Lang.t("Welcome, lock, login, panels"), words: Lang.t("screens welcome intro lock login sddm games wallpaper notifications osd dialogs share switcher menus calendar clipboard emoji shortcuts keyboard preview gallery"), view: "ScreensPage.qml" },
        { id: "windows", icon: "select_window", lobes: 5, label: Lang.t("Windows & bar"), hint: Lang.t("Layout, gaps, bar, size"), words: Lang.t("windows bar interface size scale font workspaces motion animation window manager hyprland niri gaps border rounding corner blur shadow clock dock"), view: "WindowsPage.qml" },
        { id: "interface",icon: "tune", lobes: 5, label: Lang.t("Interface"), hint: Lang.t("Size, bar, motion"), words: Lang.t("interface size scale workspaces motion animation bar"), view: "InterfacePage.qml" },
        { id: "widgets", icon: "widgets", lobes: 8, label: Lang.t("Widgets"), hint: Lang.t("Desktop and bar"), words: Lang.t("widgets widget desktop bar system load cpu memory temperature heat power mode phone gadgets"), view: "WidgetsPage.qml" },
        { id: "lockscreen", icon: "lock", lobes: 5, label: Lang.t("Lock screen"), hint: Lang.t("Clock and widgets"), words: Lang.t("lock screen widgets clock password wallpaper media weather battery customise customize"), view: "LockScreenPage.qml" },
        { id: "menu", icon: "list_alt", lobes: 4, label: Lang.t("Start menu"), hint: Lang.t("Rename, hide, change icons"), words: Lang.t("start menu app menu launcher entries entry apps rename hide show icon command desktop file edit add new shortcut"), view: "MenuPage.qml" },
        { id: "appslook", icon: "format_paint", lobes: 8, label: Lang.t("Apps & startup"), hint: Lang.t("Icons, pointer, startup"), words: Lang.t("autostart startup start login"), view: "AppsLookPage.qml" },
        { section: Lang.t("Devices") },
        { id: "display", icon: "monitor", lobes: 4, label: Lang.t("Display"), hint: Lang.t("Resolution, refresh rate, scale"), words: Lang.t("display monitor screen resolution refresh rate hz scale brightness"), view: "DisplayPage.qml" },
        { id: "sound", icon: "volume_up", lobes: 5, label: Lang.t("Sound"), hint: Lang.t("Volume, devices, apps"), words: Lang.t("sound audio volume speaker microphone output input mute"), view: "SoundPage.qml" },
        { id: "equalizer", icon: "tune", lobes: 5, label: Lang.t("Equaliser"), hint: Lang.t("Bass, treble, presets"), words: Lang.t("equaliser equalizer eq bass treble preset sound"), view: "EqualizerPage.qml" },
        { id: "printers", icon: "print", lobes: 5, label: Lang.t("Printers"), hint: Lang.t("Add, print, queue"), words: Lang.t("printer printers print printing cups queue test page scanner paper"), view: "PrintersPage.qml" },
        { id: "drives", icon: "hard_drive", lobes: 5, label: Lang.t("Storage & drives"), hint: Lang.t("Disk space, USB drives"), words: Lang.t("storage disk drive usb stick mount eject unmount space free removable sd card"), view: "DrivesPage.qml" },
        { id: "tablet", icon: "stylus", lobes: 0, label: Lang.t("Drawing tablet"), hint: Lang.t("Pen, screen, OpenTabletDriver"), words: Lang.t("drawing tablet pen stylus wacom huion xp-pen opentabletdriver otd pressure pen display draw"), view: "TabletPage.qml" },
        { id: "streamdeck", icon: "grid_view", lobes: 4, label: "Stream Deck", hint: Lang.t("Keys, StreamController, actions"), words: Lang.t("stream deck elgato streamcontroller keys buttons macro pedal shortcut"), view: "StreamDeckPage.qml" },
        { section: Lang.t("Windows and keys") },
        { id: "wm", icon: "select_window", lobes: 0, label: wmName, hint: Lang.t("Windows, layout, input"), words: Lang.t("window manager hyprland niri gaps border rounding corner keyboard layout touchpad mouse pointer blur shadow animation vrr focus"), view: "WmPage.qml" },
        { id: "shortcuts", icon: "keyboard", lobes: 0, label: Lang.t("Keyboard & mouse"), hint: Lang.t("Layout, pointer, shortcuts"), words: Lang.t("keyboard shortcuts keybinds hotkeys keys bind launcher minimise minimize restore"), view: "InputPage.qml" },
        { id: "access", icon: "accessibility_new", lobes: 0, label: Lang.t("Accessibility"), hint: Lang.t("Larger text, less motion"), words: Lang.t("accessibility large text size zoom pointer motion contrast screen reader keyboard a11y"), view: "AccessPage.qml" },
        { section: Lang.t("Apps") },
        { id: "software", icon: "apps", lobes: 4, label: Lang.t("Apps"), hint: Lang.t("Install, defaults, start menu, autostart"), words: Lang.t("apps install software store package pacman flatpak flathub aur update updates installed default browser terminal start menu launcher entries rename hide autostart startup login snapshot firmware"), view: "AppsPage.qml" },
        { id: "install", icon: "download", lobes: 8, label: Lang.t("Install apps"), hint: Lang.t("Find, install, update"), words: Lang.t("install apps software store package pacman flatpak flathub update upgrade remove uninstall download program"), view: "InstallPage.qml" },
        { id: "apps", icon: "apps", lobes: 4, label: Lang.t("Default apps"), hint: Lang.t("Browser, files, terminal"), words: Lang.t("default apps applications browser file manager terminal editor image video music pdf mail open with"), view: "DefaultAppsPage.qml" },
        { id: "notifications", icon: "notifications", lobes: 8, label: Lang.t("Notifications"), hint: Lang.t("Popups, do not disturb"), words: Lang.t("notifications popup do not disturb dnd urgent bell alert"), view: "NotificationsPage.qml" },
        { id: "games", icon: "sports_esports", lobes: 4, label: Lang.t("Games"), hint: Lang.t("Game mode, library"), words: Lang.t("games gaming game mode steam library performance fps"), view: "GamesPage.qml" },
        { section: Lang.t("System") },
        { id: "power", icon: "battery_full", lobes: 8, label: Lang.t("Power & lock"), hint: Lang.t("Battery, sleep, auto lock"), words: Lang.t("battery power mode performance saver sleep suspend restart shutdown logout lock screen idle timeout lid password automatic ups screen off"), view: "PowerPage.qml" },
        { id: "users", icon: "person", lobes: 5, label: Lang.t("Account & time"), hint: Lang.t("You, language, date and time"), words: Lang.t("user account password keyring passwords secrets wallet seahorse language region locale scanner name"), view: "AccountPage.qml" },
        { id: "datetime", icon: "schedule", lobes: 5, label: Lang.t("Date & time"), hint: Lang.t("Time zone, clock"), words: Lang.t("date time clock timezone zone ntp automatic seconds 24 hour"), view: "AccountPage.qml" },
        { id: "about", icon: "info", lobes: 4, label: Lang.t("About"), hint: "Version " + Shell.version + " " + Shell.codename, words: Lang.t("about version system computer processor memory graphics kernel"), view: "AboutPage.qml" }
    ]
    // Starlight (0.4.2): the settings window shows these areas. Each one holds
    // one or more of the pages above (as tabs) until it has its own page.
    readonly property var areas: [
        { title: "", items: [
            { id: "home", icon: "home", label: Lang.t("Home"), pages: ["home"] }] },
        { title: Lang.t("Look"), items: [
            { id: "styles", icon: "dashboard_customize", label: Lang.t("Styles"), pages: ["style", "desktop", "screens"] },
            { id: "colours", icon: "palette", label: Lang.t("Wallpaper & colours"), pages: ["colours"] },
            { id: "windows", icon: "select_window", label: Lang.t("Windows & bar"), pages: ["windows"] },
            { id: "widgets", icon: "widgets", label: Lang.t("Widgets"), pages: ["widgets"] }] },
        { title: Lang.t("Connect"), items: [
            { id: "network", icon: "lan", label: Lang.t("Network"), pages: ["network"] },
            { id: "devices", icon: "devices_other", label: Lang.t("Devices"), pages: ["devices", "bluetooth", "phone", "printers", "drives", "tablet", "streamdeck"] },
            { id: "sound", icon: "volume_up", label: Lang.t("Sound"), pages: ["sound", "equalizer"] },
            { id: "displays", icon: "monitor", label: Lang.t("Displays"), pages: ["display"] }] },
        { title: Lang.t("Apps"), items: [
            { id: "apps", icon: "apps", label: Lang.t("Apps"), pages: ["software"] },
            { id: "games", icon: "sports_esports", label: Lang.t("Games"), pages: ["games"] },
            { id: "notifications", icon: "notifications", label: Lang.t("Notifications"), pages: ["notifications"] }] },
        { title: Lang.t("Control"), items: [
            { id: "input", icon: "keyboard", label: Lang.t("Keyboard & mouse"), pages: ["shortcuts"] },
            { id: "access", icon: "accessibility_new", label: Lang.t("Accessibility"), pages: ["access"] }] },
        { title: Lang.t("System"), items: [
            { id: "power", icon: "bolt", label: Lang.t("Power & lock"), pages: ["power", "lockscreen"] },
            { id: "account", icon: "person", label: Lang.t("Account & time"), pages: ["users"] },
            { id: "about", icon: "info", label: Lang.t("About"), pages: ["about"] }] }
    ]
    // The area a page (old id or alias) belongs to.
    function areaOf(id) {
        const pid = aliases[id] ?? id
        for (const g of areas) for (const a of g.items) if (a.pages.includes(pid)) return a
        return areas[0].items[0]
    }
    function pageOf(id) { return all.find(p => p.id === id) ?? null }

    // Old page ids that now live on another page.
    readonly property var aliases: ({ lock: "power", datetime: "users", interface: "windows", wm: "windows",
        install: "software", apps: "software", menu: "software", appslook: "software" })

    // Pages whose name or keywords contain the words, best first.
    function find(query) {
        const q = String(query).trim().toLowerCase()
        if (q.length < 2) return []
        const hits = []
        for (const p of all) {
            if (p.section) continue
            const label = p.label.toLowerCase()
            const score = label.startsWith(q) ? 0 : (label.includes(q) ? 1 : ((" " + p.words.toLowerCase()).includes(" " + q) ? 2 : -1))
            if (score >= 0) hits.push({ p: p, s: score })
        }
        // A page that now lives on another shows up once, as that page.
        const seen = {}
        return hits.sort((x, y) => x.s - y.s).map(h => pageOf(aliases[h.p.id] ?? h.p.id) ?? h.p)
            .filter(p => seen[p.id] ? false : (seen[p.id] = true))
    }
}
