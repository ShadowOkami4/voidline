# Troubleshooting

Most problems fall into one of the cases below. If yours does not, open an
issue with the bug report form; it asks for exactly what helps.

## First: what is missing?

```bash
voidlinectl doctor
```

It checks the compositor, Quickshell, the icon font and the shell files, and
says how to fix what is missing. `voidlinectl` is built by the installer when
Rust is installed. Without it, run the installer again: it lists the packages
that are not installed.

## Where the shell writes what went wrong

```bash
qs log -c voidline          # the log of the running shell
qs log -c voidline -f       # keep following it
```

Updates from Settings → About write to `~/.cache/voidline/update.log`.

## The bar does not show up after logging in

1. Start it by hand and look at what it prints:
   ```bash
   sh ~/.config/quickshell/voidline/start.sh
   ```
2. **"qs: command not found"**: Quickshell is not installed
   (`sudo pacman -S quickshell`).
3. **Icons show up as words or boxes**: the icon font is missing
   (`sudo pacman -S ttf-material-symbols-variable`), then restart the shell.
4. **Hyprland**: Voidline needs the Lua config (Hyprland 0.55 or newer). Check
   that `~/.config/hypr/hyprland.lua` ends with `require("voidline")`.
5. **Niri**: check that `~/.config/niri/config.kdl` contains
   `include "voidline.kdl"` and run `niri validate`.

## Back to a plain desktop

To stop Voidline from starting, remove its line from your compositor config:
`require("voidline")` in `hyprland.lua`, or `include "voidline.kdl"` in
`config.kdl`. Log out and back in.

To remove it completely:

```bash
./install.sh --uninstall
```

This removes the shell, the lines it added and the changes it made for screen
sharing, and keeps your settings (`~/.config/voidline`) and wallpapers. Every
file the installer changes is backed up first, next to the file, as
`*.voidline-bak-<date>`.

## Settings look wrong or the shell keeps crashing

Settings live in `~/.config/voidline/config.json`. To start over, move it away
and restart the shell:

```bash
mv ~/.config/voidline/config.json ~/.config/voidline/config.json.old
sh ~/.config/quickshell/voidline/start.sh
```

The first-run welcome shows again. If the problem is gone, the old file had a
value that caused it; please attach that file to a bug report.

## Everything is too big or too small

Settings → Interface → Size. Or in the config: `"uiScale": 0.75` (0.5 to
1.5); the shell restarts itself.

## Apps open in the wrong terminal, or none

Apps that run in a terminal use the one set in Settings → Default apps →
Terminal (default: Ghostty). If that one is not installed, Voidline takes the
first it finds (Ghostty, kitty, foot, Alacritty, WezTerm, Konsole, GNOME
Terminal, xterm). To use a different one, pick it there or type its command.

## Screen sharing shows no picker or fails

On Hyprland the portal asks through Voidline's own dialog. This is set in
`~/.config/hypr/xdph.conf` (`custom_picker_binary`). If you moved or removed
the shell folder, remove that block or run the installer again, then:

```bash
systemctl --user restart xdg-desktop-portal-hyprland
```

## Wi-Fi, Bluetooth, brightness or sound tiles are missing or greyed out

Each depends on a system service:

| Tile | Needs |
| --- | --- |
| Network | NetworkManager running (`sudo systemctl enable --now NetworkManager`) |
| Bluetooth | `bluez` and `sudo systemctl enable --now bluetooth` |
| Brightness | `brightnessctl` |
| Sound | PipeWire with WirePlumber |
| Battery | `upower` |

Settings shows a note on the page when something is missing.

## Printing

Settings → Printers needs `cups` running (`sudo systemctl enable --now
cups.socket`; the page can also switch it on). Network printers from the last
ten years need no driver. For older printers that need one, use the printer
tool (`system-config-printer`) linked on the page. Adding, pausing and removing
printers needs a user in the `wheel` group.

## Niri: the "minimized" workspace

Niri has no hidden workspaces, so minimised windows go to a normal workspace
named `minimized`. Voidline hides it from the bar, but scrolling through
workspaces still reaches it. This is a limit of Niri, not a bug.

## Updating does not work

Settings → About updates from the folder you installed from (it must still be
a git checkout). If you deleted or moved it, clone again and run
`./install.sh`; your settings stay.
