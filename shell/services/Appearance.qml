pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.core
import qs.m3 as M3

// How other apps look: dark or light, icon theme, mouse pointer. These are the
// desktop-wide settings GTK, libadwaita, Qt and Electron apps read (gsettings),
// plus night light.
Singleton {
    id: root

    property bool available: false          // gsettings present
    property bool read: false               // the settings below have been read
    property string iconTheme: ""
    property string cursorTheme: ""
    property int cursorSize: 24
    property var iconThemes: []
    property var cursorThemes: []
    property string nightTool: ""           // "hyprsunset" | "gammastep" | ""

    function gset(key, value) {
        Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", key, String(value)])
    }
    // The shell's own app icons follow too: Qt takes the theme only at start,
    // so the shell restarts briefly (start.sh reads the new one).
    function setIconTheme(name) {
        iconTheme = name
        Quickshell.execDetached(["sh", "-c", "gsettings set org.gnome.desktop.interface icon-theme \"$1\" && sleep 0.3 && exec sh \"$2\"",
            "sh", String(name), Quickshell.shellDir + "/start.sh"])
    }
    function setCursor(name, size) {
        cursorTheme = name
        cursorSize = size
        gset("cursor-theme", name)
        gset("cursor-size", size)
        keepCursor()
    }
    // gsettings alone does not last: the window manager starts with its own
    // pointer and goes back to it on every config reload, and X11 apps read
    // ~/.icons/default. So the pointer is put everywhere it is looked for:
    // the window manager's config (WmConfig), the session's environment
    // for apps started later, and the X11 default theme. The latter only
    // when there is none yet or Voidline wrote it.
    readonly property bool cursorSet: cursorTheme.length > 0 && cursorTheme !== "default"
    function keepCursor() {
        if (!cursorSet) return
        const name = cursorTheme, size = String(cursorSize)
        if (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE"))
            Quickshell.execDetached(["hyprctl", "setcursor", name, size])
        Quickshell.execDetached(["sh", "-c", `
d="$HOME/.icons/default"
if [ ! -e "$d/index.theme" ] || grep -q "Voidline" "$d/index.theme"; then
    mkdir -p "$d" && printf '[Icon Theme]\\nName=Default\\nComment=Written by Voidline (Settings > Apps & startup)\\nInherits=%s\\n' "$1" > "$d/index.theme"
fi
systemctl --user set-environment XCURSOR_THEME="$1" XCURSOR_SIZE="$2" 2>/dev/null
command -v dbus-update-activation-environment >/dev/null && dbus-update-activation-environment XCURSOR_THEME="$1" XCURSOR_SIZE="$2" 2>/dev/null
exit 0`, "sh", name, size])
    }

    Process {
        running: true
        command: ["sh", "-c", `
command -v gsettings >/dev/null || exit 0
echo "ok=1"
g() { gsettings get org.gnome.desktop.interface "$1" 2>/dev/null | tr -d "'"; }
echo "icon=$(g icon-theme)"; echo "cursor=$(g cursor-theme)"; echo "size=$(g cursor-size)"
for d in /usr/share/icons "$HOME/.local/share/icons" "$HOME/.icons"; do
    for t in "$d"/*/; do
        [ -d "$t" ] || continue
        n=$(basename "$t")
        [ -d "$t/cursors" ] && echo "c=$n"
        [ -f "$t/index.theme" ] && grep -q '^Directories=' "$t/index.theme" && [ "$n" != hicolor ] && [ "$n" != default ] && [ "$n" != locolor ] && echo "i=$n"
    done
done
command -v hyprsunset >/dev/null && echo "night=hyprsunset"
command -v gammastep >/dev/null && echo "night=gammastep"
exit 0`]
        stdout: StdioCollector {
            onStreamFinished: {
                const icons = [], cursors = []
                let night = "", ok = false
                for (const line of text.split("\n")) {
                    const i = line.indexOf("=")
                    if (i < 0) continue
                    const k = line.slice(0, i), v = line.slice(i + 1).trim()
                    if (k === "ok") ok = true
                    else if (k === "icon") root.iconTheme = v
                    else if (k === "cursor") root.cursorTheme = v
                    else if (k === "size") root.cursorSize = parseInt(v) || 24
                    else if (k === "i" && !icons.includes(v)) icons.push(v)
                    else if (k === "c" && !cursors.includes(v)) cursors.push(v)
                    else if (k === "night" && (night === "" || (v === "hyprsunset" && Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")))) night = v
                }
                // The pointer again everywhere, for a session that started without it.
                root.keepCursor()
                root.iconThemes = icons.sort()
                root.cursorThemes = cursors.sort()
                root.nightTool = night
                root.available = ok
                root.read = true
            }
        }
    }

    // ---- colours for GTK apps -----------------------------------------------------------
    // GTK 4 / libadwaita apps (Files, and most GNOME apps) read named colours
    // from ~/.config/gtk-4.0/gtk.css. Voidline writes its palette to a file of
    // its own (voidline.css) and adds one @import line to gtk.css, so anything
    // already in there stays. Apps pick the colours up when they are started.
    function hex(c) { return String(c).substring(0, 7) }
    readonly property string gtkCss: {
        const t = Theme
        const d = (name, colour) => `@define-color ${name} ${hex(colour)};\n`
        return "/* Written by Voidline (Settings > Apps & startup). Changes are overwritten. */\n"
            + d("accent_color", t.primary) + d("accent_bg_color", t.primary) + d("accent_fg_color", t.inkOnPrimary)
            + d("destructive_color", t.error) + d("destructive_bg_color", t.error) + d("destructive_fg_color", t.surface)
            + d("window_bg_color", t.surface) + d("window_fg_color", t.ink)
            + d("view_bg_color", t.surfaceContainerLow) + d("view_fg_color", t.ink)
            + d("headerbar_bg_color", t.surface) + d("headerbar_fg_color", t.ink)
            + d("headerbar_backdrop_color", t.surface) + d("headerbar_shade_color", t.surface)
            + d("sidebar_bg_color", t.surface) + d("sidebar_fg_color", t.ink)
            + d("sidebar_backdrop_color", t.surface) + d("sidebar_shade_color", t.surface)
            + d("secondary_sidebar_bg_color", t.surfaceContainerLow) + d("secondary_sidebar_fg_color", t.ink)
            + d("secondary_sidebar_backdrop_color", t.surfaceContainerLow)
            + d("card_bg_color", t.surfaceContainerHigh) + d("card_fg_color", t.ink)
            + d("dialog_bg_color", t.surfaceContainerHigh) + d("dialog_fg_color", t.ink)
            + d("popover_bg_color", t.surfaceContainerHigh) + d("popover_fg_color", t.ink)
            + d("thumbnail_bg_color", t.surfaceContainerHigh) + d("thumbnail_fg_color", t.ink)
            // GTK 3 names, for older apps
            + d("theme_selected_bg_color", t.primary) + d("theme_selected_fg_color", t.inkOnPrimary)
            + d("voidline_container", t.surfaceContainerHigh) + d("voidline_container_high", t.surfaceContainerHighest)
            + d("voidline_selected", t.secondaryContainer) + d("voidline_on_selected", t.inkOnSecondaryContainer)
            + d("voidline_tonal", t.primaryContainer) + d("voidline_on_tonal", t.inkOnPrimaryContainer)
            + d("voidline_muted", t.inkMuted) + d("voidline_outline", t.outlineVariant)
            + shapes
    }

    // GTK 3 knows none of the colour names above: its Adwaita has the colours
    // written into every rule. These rules repaint what GTK 3 apps show most,
    // above all the file chooser and "Open with" dialogs every app opens
    // (xdg-desktop-portal-gtk). Only written for GTK 3: libadwaita has its
    // own names for all of it.
    readonly property string gtk3Css: gtkCss + `
/* ---- GTK 3: file chooser, "Open with", older apps ------------------------ */
window.background, dialog.background, .background, messagedialog.background { background-color: @window_bg_color; color: @window_fg_color; }
headerbar, .titlebar, headerbar:backdrop, .titlebar:backdrop {
    background: @headerbar_bg_color; color: @window_fg_color; border-color: transparent; box-shadow: none; }
headerbar .title, headerbar .subtitle, headerbar label { color: @window_fg_color; text-shadow: none; }
label, image { text-shadow: none; -gtk-icon-shadow: none; }
label:disabled { color: alpha(@window_fg_color, 0.45); }
.dim-label, headerbar .subtitle { color: @voidline_muted; }
separator { background-color: alpha(@voidline_outline, 0.6); min-width: 1px; min-height: 1px; }

/* lists and the file view */
.view, iconview, treeview.view, textview text, list, .view:backdrop, treeview.view:backdrop {
    background-color: @view_bg_color; color: @view_fg_color; }
filechooser .view, filechooser treeview.view { background-color: @view_bg_color; }
treeview.view:hover { background-color: alpha(@window_fg_color, 0.06); }
.view:selected, iconview:selected, treeview.view:selected, treeview.view:selected:focus, treeview.view:selected:backdrop,
list row:selected, row:selected, row:selected:backdrop {
    background-color: @voidline_selected; color: @voidline_on_selected; border-radius: 12px; }
row:hover { background-color: alpha(@window_fg_color, 0.06); }
treeview header button, treeview header button:hover, treeview header button:backdrop {
    background: @view_bg_color; color: @voidline_muted; border: none; box-shadow: none; font-weight: 700; }
treeview.view.separator { color: @voidline_outline; }
filechooser paned > separator, paned > separator { background: @window_bg_color; }
filechooser .dialog-action-box, filechooser actionbar, actionbar, .action-bar {
    background-color: @window_bg_color; border-color: alpha(@voidline_outline, 0.6); }

/* the places on the left */
placessidebar, placessidebar list, .sidebar, stacksidebar, stacksidebar list, .sidebar:backdrop {
    background-color: @window_bg_color; color: @window_fg_color; border: none; }
placessidebar row { border-radius: 9999px; margin: 1px 8px; min-height: 38px; }
placessidebar row:hover { background-color: alpha(@window_fg_color, 0.07); }
placessidebar row:selected, placessidebar row:selected:backdrop { background-color: @voidline_selected; color: @voidline_on_selected; }
placessidebar row:selected label, placessidebar row:selected image { color: @voidline_on_selected; }

/* buttons */
button, button:backdrop, .path-bar button, headerbar button {
    background: @voidline_container; color: @window_fg_color; border: none; box-shadow: none; text-shadow: none; -gtk-icon-shadow: none; }
button:hover { background: @voidline_container_high; }
button:active, button:checked { background: @voidline_tonal; color: @voidline_on_tonal; }
button:disabled, button:disabled:backdrop { background: alpha(@voidline_container, 0.5); color: alpha(@window_fg_color, 0.4); }
button.suggested-action, button.default, button.suggested-action:backdrop { background: @accent_bg_color; color: @accent_fg_color; }
button.suggested-action:hover { background: shade(@accent_bg_color, 1.08); }
button.suggested-action:disabled { background: alpha(@accent_bg_color, 0.35); color: alpha(@accent_fg_color, 0.6); }
button.destructive-action { background: @destructive_bg_color; color: @destructive_fg_color; }
button.flat, button.flat:backdrop, button.image-button.flat { background: transparent; }
button.flat:hover { background: alpha(@window_fg_color, 0.08); }
.path-bar button:checked, .path-bar button:checked:backdrop { background: @voidline_tonal; color: @voidline_on_tonal; font-weight: 800; }
.linked > button { border-radius: 9999px; margin: 0 2px; }

/* text fields */
entry, entry:backdrop, spinbutton, spinbutton:not(.vertical) {
    background: @voidline_container; color: @window_fg_color; border: none; box-shadow: none; border-radius: 9999px; min-height: 36px; padding: 0 14px; }
entry:focus { box-shadow: inset 0 0 0 2px @accent_bg_color; }
entry selection, label selection, textview text selection, selection { background-color: alpha(@accent_bg_color, 0.45); color: @window_fg_color; }
entry image { color: @voidline_muted; }

/* checks, switches, combo boxes */
check, radio { background: @voidline_container_high; border: none; box-shadow: none; color: @accent_fg_color; }
check:checked, radio:checked, check:indeterminate { background: @accent_bg_color; color: @accent_fg_color; }
check { border-radius: 6px; }
combobox button, combobox button:backdrop { background: @voidline_container; border-radius: 9999px; }

/* menus and popovers */
menu, .menu, .context-menu, popover, popover.background, popover:backdrop {
    background-color: @popover_bg_color; color: @popover_fg_color; border: none; box-shadow: 0 6px 18px alpha(black, 0.35); }
menuitem:hover, modelbutton:hover, popover modelbutton:hover { background-color: alpha(@window_fg_color, 0.08); }
tooltip, tooltip.background { background-color: @voidline_container_high; color: @window_fg_color; text-shadow: none; }

/* scrollbars and the search bar */
scrollbar, scrollbar:backdrop { background: transparent; border: none; }
searchbar, searchbar > revealer > box { background: @window_bg_color; border: none; box-shadow: none; }
infobar, infobar > revealer > box { background: @voidline_tonal; color: @voidline_on_tonal; border: none; }

/* a window without the focus keeps its colours: Adwaita writes its own grey
   for :backdrop into rules that would otherwise win over the ones above */
.background:backdrop, window.background:backdrop, dialog.background:backdrop, messagedialog.background:backdrop {
    background-color: @window_bg_color; color: @window_fg_color; }
.view:selected:backdrop, iconview:selected:backdrop, treeview.view:selected:backdrop, .view:selected:focus:backdrop {
    background-color: @voidline_selected; color: @voidline_on_selected; }
iconview:backdrop, textview text:backdrop, list:backdrop { background-color: @view_bg_color; color: @view_fg_color; }
label:backdrop, headerbar label:backdrop, headerbar .title:backdrop { color: @window_fg_color; }
.dim-label:backdrop, headerbar .subtitle:backdrop { color: @voidline_muted; }
button:hover:backdrop { background: @voidline_container; }
button:checked:backdrop, button:active:backdrop { background: @voidline_tonal; color: @voidline_on_tonal; }
entry:focus:backdrop { box-shadow: none; }

/* questions (empty the trash, replace a file, delete for good): a rounded
   card with the title on top and pill buttons apart, not Adwaita's joined
   square ones */
messagedialog.background, messagedialog.background:backdrop { background-color: @dialog_bg_color; color: @dialog_fg_color; }
messagedialog .titlebar, messagedialog .titlebar:backdrop, messagedialog headerbar, messagedialog headerbar:backdrop {
    background: @dialog_bg_color; border: none; box-shadow: none; min-height: 0; }
messagedialog .dialog-vbox { padding: 22px 26px 6px; }
messagedialog label.title { font-weight: 800; font-size: 1.3em; color: @dialog_fg_color; }
messagedialog label { color: @dialog_fg_color; }
messagedialog .dialog-action-area, messagedialog .dialog-action-box { padding: 14px 20px 20px; margin: 0; border: none; background: transparent; }
messagedialog .dialog-action-area button, messagedialog .dialog-action-area button:backdrop,
messagedialog.csd .dialog-action-area button, messagedialog.csd .dialog-action-area button:first-child,
messagedialog.csd .dialog-action-area button:last-child, messagedialog.csd .dialog-action-area button:only-child {
    background: @voidline_container_high; color: @dialog_fg_color; border: none; border-radius: 9999px;
    box-shadow: none; min-height: 40px; padding: 0 22px; margin: 0 4px; font-weight: 700; }
messagedialog .dialog-action-area button:hover { background: shade(@voidline_container_high, 1.12); }
messagedialog .dialog-action-area button.suggested-action, messagedialog.csd .dialog-action-area button.suggested-action {
    background: @accent_bg_color; color: @accent_fg_color; }
messagedialog .dialog-action-area button.destructive-action, messagedialog.csd .dialog-action-area button.destructive-action {
    background: @destructive_bg_color; color: @destructive_fg_color; }
dialog .dialog-action-area button, dialog .dialog-action-area button:backdrop { border-radius: 9999px; min-height: 38px; padding: 0 18px; }

/* Thunar */
window.thunar toolbar, window.thunar .toolbar, window.thunar menubar { background: @window_bg_color; border: none; box-shadow: none; padding: 6px 8px; }
window.thunar toolbar button, window.thunar toolbar button:backdrop { background: transparent; border-radius: 9999px; min-width: 36px; min-height: 36px; }
window.thunar toolbar button:hover { background: alpha(@window_fg_color, 0.08); }
/* the side pane as a Material navigation drawer: a raised rounded panel,
   roomy rows, the open place as a tonal pill */
window.thunar scrolledwindow.sidebar, window.thunar .sidebar-pane, window.thunar paned > scrolledwindow:first-child {
    background-color: @voidline_container; border: 10px solid @voidline_container; border-radius: 26px; margin: 2px 0 10px 10px; }
window.thunar treeview.sidebar, window.thunar treeview.sidebar.view, window.thunar .sidebar treeview.view {
    background-color: transparent; color: @window_fg_color; padding: 7px 6px; font-weight: 500;
    -GtkTreeView-vertical-separator: 0; -GtkTreeView-horizontal-separator: 4px; }
window.thunar treeview.sidebar:hover, window.thunar .sidebar treeview.view:hover { background-color: alpha(@window_fg_color, 0.07); border-radius: 9999px; }
window.thunar treeview.sidebar:selected, window.thunar treeview.sidebar:selected:focus, window.thunar treeview.sidebar:selected:backdrop,
window.thunar .sidebar treeview.view:selected, window.thunar .sidebar treeview.view:selected:focus, window.thunar .sidebar treeview.view:selected:backdrop {
    background-color: @voidline_tonal; color: @voidline_on_tonal; border-radius: 9999px; font-weight: 700; }
window.thunar .sidebar scrollbar { opacity: 0; }
/* the file view as a rounded panel beside it */
window.thunar notebook, window.thunar notebook > stack, window.thunar notebook > stack:not(:only-child) {
    background: transparent; background-color: transparent; border: none; box-shadow: none; }
/* what sits inside the panel draws no square background of its own */
window.thunar notebook > stack > * > *, window.thunar notebook > stack > * > * > viewport {
    background: transparent; background-color: transparent; }
window.thunar scrolledwindow.standard-view, window.thunar .standard-view {
    background-color: @view_bg_color; border: 10px solid @view_bg_color; border-radius: 26px; margin: 2px 10px 10px 0; }
window.thunar .standard-view iconview, window.thunar .standard-view treeview.view, window.thunar .standard-view viewport {
    background-color: transparent; }
window.thunar .standard-view treeview header button { background: transparent; }
/* its scroll bar floats inside the round corners, without a track */
window.thunar .standard-view scrollbar, window.thunar .standard-view scrollbar trough,
window.thunar .standard-view scrollbar:backdrop, window.thunar .standard-view junction,
window.thunar .standard-view undershoot, window.thunar .standard-view overshoot {
    background: transparent; background-color: transparent; background-image: none; border: none; box-shadow: none; }
window.thunar .standard-view scrollbar { margin: 18px 2px; }
window.thunar iconview:selected, window.thunar iconview:selected:focus, window.thunar iconview:selected:backdrop {
    background-color: @voidline_selected; color: @voidline_on_selected; border-radius: 16px; }
window.thunar paned > separator { background: transparent; background-image: none; min-width: 10px; border: none; }
window.thunar statusbar, window.thunar .statusbar { color: @voidline_muted; padding: 2px 12px; }
window.thunar notebook > header, window.thunar notebook > header.top { background: @window_bg_color; border: none; box-shadow: none; }
window.thunar notebook > header tab { border-radius: 9999px; padding: 4px 14px; margin: 4px 2px; }
window.thunar notebook > header tab:checked { background: @voidline_tonal; color: @voidline_on_tonal; }
/* Thunar: the path as pill buttons, the location and search as one pill,
   round toolbar buttons, roomy file tiles and a soft rubber band */
window.thunar .path-bar button, window.thunar .location-button {
    border-radius: 9999px; padding: 4px 12px; margin: 0 1px; min-height: 32px; background: transparent; }
window.thunar .path-bar button:hover { background: @voidline_container_high; }
window.thunar .path-bar button:checked, window.thunar .location-button:checked,
window.thunar .path-bar button:checked:backdrop, window.thunar .location-button:checked:backdrop {
    background: @voidline_tonal; color: @voidline_on_tonal; font-weight: 800; }
window.thunar toolbar entry, window.thunar .location-entry, window.thunar .search-entry {
    border-radius: 9999px; min-height: 36px; padding: 0 16px; background: @voidline_container; }
window.thunar toolbar entry:focus { box-shadow: inset 0 0 0 2px @accent_bg_color; }
window.thunar toolbar button.toggle:checked, window.thunar toolbar .linked > button:checked {
    background: @voidline_tonal; color: @voidline_on_tonal; }
window.thunar iconview { padding: 6px; }
window.thunar iconview:hover { background-color: alpha(@window_fg_color, 0.06); border-radius: 16px; }
window.thunar iconview:selected:hover { background-color: shade(@voidline_selected, 1.06); }
window.thunar treeview.view:selected, window.thunar treeview.view:selected:focus, window.thunar treeview.view:selected:backdrop {
    background-color: @voidline_selected; color: @voidline_on_selected; border-radius: 12px; }
window.thunar .rubberband, window.thunar rubberband, window.thunar iconview.rubberband {
    background-color: alpha(@accent_bg_color, 0.18); border: 1px solid alpha(@accent_bg_color, 0.7); border-radius: 12px; }
window.thunar .sidebar treeview.view header button, window.thunar .shortcuts-pane label.heading {
    color: @voidline_muted; font-weight: 800; }
window.thunar scrollbar slider { background-color: alpha(@window_fg_color, 0.3); border-radius: 9999px; min-width: 6px; min-height: 6px; }
window.thunar scrollbar slider:hover { background-color: alpha(@window_fg_color, 0.5); }
window.thunar infobar, window.thunar .trash-infobar { border-radius: 16px; margin: 6px 8px; }
window.thunar progressbar progress { background: @accent_bg_color; border-radius: 9999px; }
window.thunar progressbar trough { background: @voidline_container_high; border-radius: 9999px; min-height: 6px; }
`

    // Shapes and details, the same for every colour scheme. The first part
    // applies to all GTK 4 apps, the second is written for Files (Nautilus)
    // and uses the names from its own stylesheet.
    readonly property string shapes: `
/* ---- every app ---------------------------------------------------------- */
window.csd { border-radius: 20px; }
headerbar { min-height: 52px; }
button, entry, spinbutton, dropdown > button, .linked > button { border-radius: 14px; }
button.circular, button.pill, button.image-button, headerbar button, menubutton > button,
entry.search, searchbar entry, .search-entry { border-radius: 9999px; }
button.suggested-action, button.destructive-action { border-radius: 9999px; font-weight: 700; }
popover > contents, menu, .menu { border-radius: 20px; padding: 6px; }
popover modelbutton, popover .model, menu menuitem { border-radius: 12px; min-height: 34px; }
.card, list.boxed-list, .boxed-list { border-radius: 20px; }
tooltip, tooltip.background { border-radius: 12px; background-color: @voidline_container_high; color: @window_fg_color; }
scrollbar slider { border-radius: 9999px; min-width: 6px; min-height: 6px; background-color: alpha(@accent_bg_color, 0.55); }
scrollbar slider:hover { background-color: @accent_bg_color; }
rubberband, .rubberband { border-radius: 10px; border: 1px solid @accent_bg_color; background-color: alpha(@accent_bg_color, 0.18); }
switch { border-radius: 9999px; }
switch:checked { background-color: @accent_bg_color; }
progressbar trough, progressbar progress, levelbar trough, levelbar block, scale trough, scale highlight { border-radius: 9999px; min-height: 8px; }
progressbar progress, levelbar block.filled, scale highlight { background-color: @accent_bg_color; }
tabbar tab, .tab-bar tab { border-radius: 14px; }
tabbar tab:selected { background-color: @voidline_selected; color: @voidline_on_selected; }
dialog.background, window.dialog, window.messagedialog { border-radius: 26px; }

/* sidebars: pill rows, the selected one filled */
.navigation-sidebar { padding: 6px; }
.navigation-sidebar row, .sidebar-row { border-radius: 9999px; min-height: 42px; margin: 1px 2px; }
.navigation-sidebar row:hover { background-color: alpha(@window_fg_color, 0.07); }
.navigation-sidebar row:selected { background-color: @voidline_selected; color: @voidline_on_selected; font-weight: 700; }

/* ---- Files (Nautilus) --------------------------------------------------- */
/* where you are: one pill, the current folder filled */
.nautilus-pathbar { background-color: @voidline_container; border-radius: 9999px; padding: 3px 5px; min-height: 38px; }
.nautilus-path-button { border-radius: 9999px; padding: 4px 12px; margin: 0 1px; font-weight: 600; color: @voidline_muted; }
.nautilus-path-button:hover { background-color: alpha(@window_fg_color, 0.08); color: @window_fg_color; }
.nautilus-path-button.current-dir, .nautilus-path-button.current-dir:not(:drop(active)) {
    background-color: @voidline_tonal; color: @voidline_on_tonal; font-weight: 800; }

/* icon view: roomy tiles with a soft selection */
.nautilus-grid-view gridview { padding: 14px; }
.nautilus-grid-view gridview > child { border-radius: 24px; padding: 8px 4px; margin: 3px; transition: background-color 140ms ease-out; }
.nautilus-grid-view gridview > child:hover { background-color: alpha(@window_fg_color, 0.06); }
.nautilus-grid-view gridview > child:selected { background-color: @voidline_selected; color: @voidline_on_selected; }
.nautilus-grid-view gridview > child:selected:hover { background-color: shade(@voidline_selected, 1.12); }
.nautilus-grid-view .nautilus-view-cell { border-radius: 20px; }
.nautilus-grid-view:drop(active), .nautilus-list-view .nautilus-view-cell:drop(active) {
    border-radius: 20px; box-shadow: inset 0 0 0 2px @accent_bg_color; background-color: alpha(@accent_bg_color, 0.12); }

/* list view */
.nautilus-list-view columnview > listview > row { border-radius: 16px; }
.nautilus-list-view columnview > listview > row:hover { background-color: alpha(@window_fg_color, 0.06); }
.nautilus-list-view columnview > listview > row:selected { background-color: @voidline_selected; color: @voidline_on_selected; }
.nautilus-list-view columnview > header > button { border-radius: 12px; font-weight: 700; color: @voidline_muted; }

/* pictures get soft corners, hidden files step back */
.nautilus-image.file-thumbnail { border-radius: 12px; }
.view .hidden-file { opacity: 0.5; }
button.star:hover, button.star.interacted.starred image { color: @accent_color; }

/* the little status bubble in the corner */
.floating-bar { background-color: @voidline_tonal; color: @voidline_on_tonal; border: none; border-radius: 9999px;
    padding: 6px 16px; margin: 12px; font-weight: 600; box-shadow: 0 4px 14px alpha(black, 0.3); }
.floating-bar:backdrop { background-color: @voidline_container; color: @voidline_muted; }
.floating-bar button { border-radius: 9999px; }

/* disk space in properties and the sidebar */
.disk-space-used { color: @accent_bg_color; }
.disk-space-free { color: @voidline_container_high; }
.batch-rename-preview { border-radius: 14px; }
.nautilus-network-view listview, placesview list { border-radius: 20px; }
`

    // Coalesce palette and scheme changes into a single ownership-aware write.
    readonly property string backupDir: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/voidline/theme-backup"
    property bool themeError: false
    property bool themeReady: false
    readonly property bool includeModern: Config.tintGtk4
    onIncludeModernChanged: gtkWrite.restart()
    readonly property string appScheme: Config.themeExternal && Config.syncAppTheme
        ? (Config.dark ? "dark" : "light") : "off"
    readonly property bool gtkWanted: Config.themeExternal && Config.appColors
    onGtk3CssChanged: gtkWrite.restart()
    onGtkWantedChanged: gtkWrite.restart()
    onAppSchemeChanged: gtkWrite.restart()
    Connections {
        target: Config
        function onLoadedChanged() { gtkWrite.restart() }
    }
    Timer {
        id: gtkWrite
        running: true
        interval: 600
        onTriggered: {
            if (!Config.loaded) return
            if (writer.running) { restart(); return }
            writer.command = ["python3", Quickshell.shellDir + "/app-theme.py", root.appScheme,
                root.gtkWanted ? "on" : "off", root.includeModern ? "on" : "off", root.gtkCss, root.gtk3Css]
            writer.running = true
        }
    }
    Process {
        id: writer
        onExited: code => {
            root.themeError = code !== 0
            if (code === 0) root.themeReady = true
            else console.warn("Could not update external app colours")
        }
    }

    // ---- colours for the terminal (Ghostty) ----------------------------------------------
    // The sixteen terminal colours from the shell palette: background and text
    // are the surface roles, the six hues keep their meaning (red stays red)
    // but lean up to 15° towards the accent and take its strength, as
    // Material's "harmonize" does. terminal-theme.py writes them to
    // ~/.config/ghostty/themes/voidline and asks open windows to reload.
    readonly property bool terminalWanted: Config.themeExternal && Config.terminalColors
    function harmonized(h) {
        const s = M3.Md.key.h
        const d = ((s - h + 540) % 360) - 180
        return (h + Math.sign(d) * Math.min(15, Math.abs(d) * 0.5) + 360) % 360
    }
    readonly property string terminalTheme: {
        const m = M3.Md, dk = m.dark
        const c = Math.max(30, Math.min(60, 46 * m.k))
        const hue = h => ({ h: harmonized(h), c: c })
        const hues = [40, 140, 95, 285, 330, 200]          // red green yellow blue magenta cyan (Lab)
        const normal = hues.map(h => hex(m.tone(hue(h), dk ? 72 : 42)))
        const bright = hues.map(h => hex(m.tone(hue(h), dk ? 84 : 32)))
        const n = m.pNeutral, nv = m.pNeutralVariant
        const pal = [hex(m.tone(n, dk ? 20 : 22))].concat(normal, [hex(m.tone(nv, dk ? 80 : 40)),
            hex(m.outline)], bright, [hex(m.tone(n, dk ? 96 : 99))])
        // The mode and role lines are for the zsh prompt (config/zsh): its chip is
        // the bar's container colour, its text the shell's own accent roles.
        let out = "# Written by Voidline (Settings > Apps & startup). Changes are overwritten.\n"
            + "# Voidline mode: " + (dk ? "dark" : "light") + "\n"
            + "# Voidline chip: " + hex(m.surfaceContainerHigh) + "\n"
            + "# Voidline primary: " + hex(m.primary) + "\n"
            + "# Voidline secondary: " + hex(m.secondary) + "\n"
            + "# Voidline tertiary: " + hex(m.tertiary) + "\n"
            + "# Voidline error: " + hex(m.error) + "\n"
            + "# Voidline outline: " + hex(m.outline) + "\n"
        pal.forEach((col, i) => out += "palette = " + i + "=" + col + "\n")
        out += "background = " + hex(m.surface) + "\n"
            + "foreground = " + hex(m.surfaceInk) + "\n"
            + "cursor-color = " + hex(m.primary) + "\n"
            + "cursor-text = " + hex(m.primaryInk) + "\n"
            + "selection-background = " + hex(m.secondaryContainer) + "\n"
            + "selection-foreground = " + hex(m.secondaryContainerInk) + "\n"
            + "split-divider-color = " + hex(m.outlineVariant) + "\n"
            // A little more air between lines, as in the shell's own text.
            + "adjust-cell-height = 20%\n"
            + "window-padding-x = 12\n"
            + "window-padding-y = 8\n"
            + "window-padding-balance = true\n"
        return out
    }
    // The same palette as a yazi flavor (~/.config/yazi/flavors/voidline.yazi):
    // tabs, mode and status in rounded pills like the zsh prompt, the hovered
    // file in the selection colour, folders in the accent.
    readonly property string yaziFlavor: {
        const m = M3.Md, dk = m.dark
        const c = Math.max(30, Math.min(60, 46 * m.k))
        const hue = h => hex(m.tone({ h: harmonized(h), c: c }, dk ? 72 : 42))
        const red = hue(40), green = hue(140), yellow = hue(95), cyan = hue(200)
        const q = v => '"' + v + '"'
        const st = (fg, bg, more) => "{ " + [fg ? "fg = " + q(fg) : "", bg ? "bg = " + q(bg) : "", more || ""].filter(x => x).join(", ") + " }"
        const P = hex(m.primary), Pi = hex(m.primaryInk), T = hex(m.tertiary), Ti = hex(m.tertiaryInk)
        const E = hex(m.error), Ei = hex(m.errorInk), S = hex(m.secondary)
        const chip = hex(m.surfaceContainerHigh), ink = hex(m.surfaceInk), muted = hex(m.surfaceVariantInk)
        const line = hex(m.outlineVariant), out = hex(m.outline)
        const sel = hex(m.secondaryContainer), selInk = hex(m.secondaryContainerInk)
        const pill = '{ open = "\ue0b6", close = "\ue0b4" }'
        return "# Written by Voidline (Settings > Apps & startup). Changes are overwritten.\n"
            + "[mgr]\n"
            + "cwd = " + st(P, "", "bold = true") + "\n"
            + "find_keyword = " + st(T, "", "bold = true, underline = true") + "\n"
            + "find_position = " + st(S, "", "bold = true, italic = true") + "\n"
            + "marker_copied = " + st(green, green) + "\n"
            + "marker_cut = " + st(red, red) + "\n"
            + "marker_marked = " + st(T, T) + "\n"
            + "marker_selected = " + st(P, P) + "\n"
            + "count_copied = " + st(Pi, green) + "\n"
            + "count_cut = " + st(Ei, red) + "\n"
            + "count_selected = " + st(Pi, P) + "\n"
            + "border_style = " + st(line) + "\n"
            + "\n[tabs]\n"
            + "active = " + st(Pi, P, "bold = true") + "\n"
            + "inactive = " + st(muted, chip) + "\n"
            + "sep_inner = " + pill + "\n"
            + "sep_outer = " + pill + "\n"
            + "\n[mode]\n"
            + "normal_main = " + st(Pi, P, "bold = true") + "\n"
            + "normal_alt = " + st(P, chip) + "\n"
            + "select_main = " + st(Ti, T, "bold = true") + "\n"
            + "select_alt = " + st(T, chip) + "\n"
            + "unset_main = " + st(Ei, E, "bold = true") + "\n"
            + "unset_alt = " + st(E, chip) + "\n"
            + "\n[indicator]\n"
            + "parent = " + st(ink, chip) + "\n"
            + "current = " + st(selInk, sel, "bold = true") + "\n"
            + "preview = " + st("", "", "underline = true") + "\n"
            + "\n[status]\n"
            + "sep_left = " + pill + "\n"
            + "sep_right = " + pill + "\n"
            + "perm_sep = " + st(out) + "\n"
            + "perm_type = " + st(P) + "\n"
            + "perm_read = " + st(yellow) + "\n"
            + "perm_write = " + st(red) + "\n"
            + "perm_exec = " + st(green) + "\n"
            + "progress_label = " + st(ink, "", "bold = true") + "\n"
            + "progress_normal = " + st(P, chip) + "\n"
            + "progress_error = " + st(E, chip) + "\n"
            + "\n[which]\n"
            + "border = " + st(line) + "\n"
            + "cand = " + st(P) + "\n"
            + "rest = " + st(out) + "\n"
            + "desc = " + st(T) + "\n"
            + "separator_style = " + st(out) + "\n"
            + ["confirm", "spot", "pick", "input", "cmp", "tasks", "help"].map(sec =>
                "\n[" + sec + "]\nborder = " + st(line) + "\n"
                + (sec === "confirm" || sec === "spot" ? "title = " + st(P, "", "bold = true") + "\n" : "")
                + (sec === "pick" || sec === "tasks" ? "active = " + st(P, "", "bold = true") + "\n" : "")
                + (sec === "tasks" ? "hovered = " + st(P, "", "bold = true") + "\n" : "")
                + (sec === "help" ? "chord = " + st(T) + "\nhovered = " + st(selInk, sel, "bold = true") + "\n" : "")
                + (sec === "spot" ? "tbl_col = " + st(P) + "\ntbl_cell = " + st(selInk, sel) + "\n" : "")).join("")
            + "\n[notify]\n"
            + "title_info = " + st(green) + "\ntitle_warn = " + st(yellow) + "\ntitle_error = " + st(E) + "\n"
            + "\n[filetype]\nrules = [\n"
            + "  { mime = \"**/image/*\", fg = " + q(T) + " },\n"
            + "  { mime = \"**/{audio,video}/*\", fg = " + q(S) + " },\n"
            + "  { mime = \"**/application/{zip,rar,7z*,tar,gzip,xz,zstd,bzip*,lzma,compress,archive,cpio,arj,xar,ms-cab*}\", fg = " + q(red) + " },\n"
            + "  { mime = \"**/application/{pdf,doc,rtf}\", fg = " + q(cyan) + " },\n"
            + "  { mime = \"vfs/{absent,stale}\", fg = " + q(out) + " },\n"
            + "  { url = \"*\", is = \"orphan\", fg = " + q(E) + ", italic = true },\n"
            + "  { url = \"*\", is = \"exec\", fg = " + q(green) + " },\n"
            + "  { url = \"*/\", fg = " + q(P) + ", bold = true },\n"
            + "]\n"
            // Folder icons in the accent too (yazi's own are blue).
            + "\n[icon]\nprepend_conds = [\n"
            + "  { if = \"dir\", text = \"\uf07b\", fg = " + q(P) + " },\n"
            + "]\n"
    }
    onYaziFlavorChanged: termWrite.restart()
    onTerminalThemeChanged: termWrite.restart()
    onTerminalWantedChanged: termWrite.restart()
    Timer {
        id: termWrite
        running: true
        interval: 800
        onTriggered: {
            if (!Config.loaded) return
            if (termWriter.running) { restart(); return }
            termWriter.command = ["python3", Quickshell.shellDir + "/terminal-theme.py",
                root.terminalWanted ? "on" : "off", root.terminalTheme, root.yaziFlavor]
            termWriter.running = true
        }
    }
    Process {
        id: termWriter
        onExited: code => { if (code !== 0) console.warn("Could not update the terminal colours") }
    }

    // ---- the Voidline icon theme in the accent ------------------------------------------
    // Folders, drives and devices take the accent's palette, file types lean
    // towards it (icons/build.py). The installed theme is rewritten in place;
    // when it is the one in use, GTK apps are asked to load it again.
    readonly property string iconColours: Config.themeExternal
        ? Math.round(M3.Md.pPrimary.h) + " " + Math.round(M3.Md.pPrimary.c) : ""
    onIconColoursChanged: iconWrite.restart()
    Timer {
        id: iconWrite
        running: true
        interval: 1500
        onTriggered: {
            if (!Config.loaded || root.iconColours === "") return
            if (iconWriter.running) { restart(); return }
            const hc = root.iconColours.split(" ")
            iconWriter.command = ["sh", "-c", `d="\${XDG_DATA_HOME:-$HOME/.local/share}/icons/Voidline"
[ -f "$d/index.theme" ] || exit 0
out=$(python3 "$1" --install --hue "$2" --chroma "$3" "$d") || exit 1
case $out in "0 of"*) exit 0 ;; esac
i=org.gnome.desktop.interface
if [ "$(gsettings get $i icon-theme)" = "'Voidline'" ]; then
    gsettings set $i icon-theme hicolor; sleep 0.5; gsettings set $i icon-theme Voidline
fi`, "sh", Quickshell.shellDir + "/icons/build.py", hc[0], hc[1]]
            iconWriter.running = true
        }
    }
    Process {
        id: iconWriter
        onExited: code => { if (code !== 0) console.warn("Could not recolour the Voidline icons") }
    }

    // Light by day, dark at night.
    function followClock() {
        if (!Config.loaded || !Config.autoTheme) return
        const h = new Date().getHours()
        const dark = !(h >= 7 && h < 19)
        if (Config.dark !== dark) Config.dark = dark
    }
    Timer { interval: 60000; running: Config.autoTheme; repeat: true; triggeredOnStart: true; onTriggered: root.followClock() }

    // Night light: a warmer screen. The tool runs only while it is on.
    readonly property bool nightAvailable: nightTool.length > 0
    readonly property int nightTemp: Math.max(2500, Math.min(6000, Config.nightLightTemp))
    Process {
        id: night
        command: root.nightTool === "hyprsunset" ? ["hyprsunset", "-t", String(root.nightTemp)]
            : ["gammastep", "-O", String(root.nightTemp)]
        running: root.nightAvailable && Config.loaded && Config.nightLight
        onCommandChanged: if (running) { running = false; again.restart() }
    }
    Timer { id: again; interval: 300; onTriggered: night.running = Qt.binding(() => root.nightAvailable && Config.loaded && Config.nightLight) }
}
