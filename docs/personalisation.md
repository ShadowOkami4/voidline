# Personalisation

## External apps

Open **Settings → Personalisation → External apps**. The master switch suspends both colour controls and remembers the choices. Disable **Include Files (Nautilus) and GTK 4 apps** to keep GTK 3 styling while removing the shared GTK 4 palette. GTK 4 has one stylesheet for all apps, so this also affects other GTK 4 apps. Restart running apps to pick up CSS changes.

The first sync saves a private snapshot in `$XDG_STATE_HOME/voidline/theme-backup` (normally `~/.local/state/voidline/theme-backup`). The page can open this folder. It holds the original GTK 3 and 4 settings and stylesheets where present, plus a manifest of files, links and desktop appearance preferences. An upgrade can only capture what exists at upgrade time. A missing or damaged file in an existing backup stops syncing.

Switching off removes managed imports and generated sheets and restores recorded scheme and GTK dark preferences only if they still match the last write. Voidline skips symlinks, unknown stylesheets and subsequently edited generated files. The snapshot stays intact. If a sheet was modified by hand, compare it with the backup and remove only the unwanted rules. Icon and pointer settings are separate explicit choices in Apps & startup. Qt apps can follow the desktop preference. Voidline does not edit qt5ct, qt6ct or Kvantum themes.

## Bar, dock and colours

Use **Interface** for the clock and workspace zones, layout, spacing and order. The order and pair spacing apply when both share a zone. Style default uses the original position, including the Windows workspace visibility preference. On narrow screens, move long clocks and named workspaces into separate zones. The width of third-party tray icons and custom widgets is variable.

A custom bar tint or low opacity adds a contrasting background behind controls. The macOS-style dock has independent opacity and blur. Blur is a Wayland background-effect request. Its appearance depends on compositor support and any forced layer rules. A fully opaque surface hides the blur. Reset the tint and opacity with the reset button beside the bar colour. **Wallpaper & colours** offers accent presets, a hex preview and reset. Turn off wallpaper colours to use the manual accent.

The bell can sit on the left, right or in the centre. Tray menu-first mode exchanges left and right for items with a menu. Middle click remains the secondary action. Menu-only applications still open their menu.

## Window actions

Assign shortcuts in **Shortcuts**. Both actions start unbound. Super+M and Super+D are possible choices if free in your compositor. The generator deduplicates managed bindings. Check any separately maintained compositor bindings yourself.

- `qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell toggleMinimize` remembers one window globally. Both automatic and deliberate focus changes leave it armed, including across outputs. The next invocation restores that ID. A close or separate restore clears it. Niri prefers the original workspace, then its output. Hyprland restores to the current workspace. Separate minimize and restore actions remain available.
- Use `showDesktop` instead of `toggleMinimize` in the same command to visit an empty workspace on the focused output. Press again to return to the original focused window if still present, otherwise the original workspace if it still has an original window. No windows move. Pinned windows may remain visible. Leaving that workspace or changing output cancels the return. A shell reload clears both actions’ in-memory state.

## Colour picker

Use the Quick Settings picker or the colour shortcut. Each output is captured once in memory before any overlay opens. The lens shows a 13 × 13 pixel area with a crosshair and hexadecimal value. Left click copies the pixel. Escape or right click cancels. The frozen view expires after two minutes or a monitor change. The magnifier needs grim, wl-clipboard, Python, PyGObject, pycairo and gtk4-layer-shell. A minimal installation can use slurp without the magnifier.
