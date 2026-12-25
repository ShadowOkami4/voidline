# Voidline

![Voidline 0.4.0 on a laptop](assets/preview/voidline-0.4.0.png)

Voidline is a desktop shell: a layer around a Wayland window manager that turns
it into a full desktop. It is built with [Quickshell](https://quickshell.org/)
and designed in Material 3 Expressive.

**0.4.0 is a full rewrite** and replaces 0.3.0dev. The old shell stays
available under the tag [`v0.3.0dev`](https://github.com/ShadowOkami4/voidline/tree/v0.3.0dev).

- Works on **Hyprland** (Lua config, 0.55+) and **Niri**, from the same code.
- Three **styles**, switchable live: **Voidline** (connected bar, screen frame
  and attached panels), **Windows** (bottom taskbar, start menu) and **macOS**
  (menu bar and dock).
- **Minimise** on a tiling window manager: minimised windows are parked on a
  hidden workspace and stay in the taskbar/dock, one click to bring them back.
- Light: no daemon, no polling loops. State comes from Quickshell's built-in
  services and compositor events.

| Voidline | Windows | macOS |
| --- | --- | --- |
| ![Voidline style](assets/screenshots/style-voidline.webp) | ![Windows style](assets/screenshots/style-windows.webp) | ![macOS style](assets/screenshots/style-macos.webp) |

## Install (Arch Linux)

From a networked Arch TTY, sign in as your normal user. If Git is missing,
run `sudo pacman -Syu --needed git` first. Use a current Arch package database.

```bash
git clone https://github.com/ShadowOkami4/voidline.git
cd voidline
./install.sh --dry-run both
./install.sh --setup
```

Choose Hyprland, Niri or both, then review the package and service plan.
The wizard can enable SDDM for the next boot. On a physical machine Plymouth and GRUB artwork
are staged only. Supported QEMU/KVM guests can opt into boot activation. Existing compositor configs receive an include. See
[setup, recovery and hardware checks](docs/desktop.md) before applying.

Then log out and back in, or start it right away with `sh ~/.config/quickshell/voidline/start.sh`.

To update, use Settings → About → Update, or `git pull --ff-only && ./install.sh --refresh` in the
folder you cloned. Your settings stay.

### As a pacman package

```bash
git clone https://github.com/ShadowOkami4/voidline.git
cd voidline/packaging/voidline-git
makepkg -si
voidline-setup              # as your normal user; --install-deps for the optional programs
```

The package (`voidline-git`) installs Voidline to `/usr/share/voidline` and
`voidlinectl` to `/usr/bin`; `voidline-setup` does the rest of what
`./install.sh` does. Updates then come with pacman: rebuild with `makepkg -si`
(or your AUR helper, once it is on the AUR), and Settings → About offers to
switch the running shell to the new version. Before removing the package, run
`voidline-setup --uninstall` as each user.

Something not working? See [docs/troubleshooting.md](docs/troubleshooting.md).

## Keys

| Key | Action |
| --- | --- |
| Super + Space | Launcher |
| Super + A | Quick settings |
| Super + W | Wallpaper picker |
| Super + G | Game screen |
| Super + N | Minimise the focused window |
| Super + Shift + N | Restore the last minimised window |
| Super + Alt + S | Next style |
| Super + I | Settings |
| Super + L | Lock the screen |
| Super + Tab | Switch between windows |
| Super + Shift + V | Clipboard history |
| Print | Screenshot (Shift: select an area, Ctrl: start or stop a recording) |
| Super + Ctrl + N | Show minimised windows |

Change them in Settings under Keyboard shortcuts.
In the taskbar and dock: click focuses a window, clicking the focused window
minimises it, clicking a minimised window restores it, middle click closes it.

## Settings

Open **Voidline Settings** from the launcher or the gear in quick settings.

![Voidline Settings](assets/screenshots/settings.webp)

| Section | Pages |
| --- | --- |
| Connections | Network (Wi-Fi and wired, needs NetworkManager), Bluetooth |
| Device | Display (resolution, refresh rate, scale, brightness, arrangement of extra screens), Drawing tablet, Stream Deck, Sound (devices and per-app volume), Power & lock (battery or UPS, power mode, screen off, auto lock, sleep, lid and power button), Storage & drives, Printers (add, default, queue, test page), Games (game mode, library) |
| Personalisation | Style, Wallpaper & colours, Hyprland or Niri, Apps & startup (app theme, icons, pointer, night light, autostart), Start menu, Interface |
| System | Notifications, Keyboard shortcuts, Default apps, Install apps (pacman, AUR, Flathub), Date & time, Users & region, Accessibility, About |

Display changes are applied first and saved only after you confirm them; without
confirmation they revert after 15 seconds.

Everything is stored in `~/.config/voidline/config.json`, which you can also
edit by hand; changes apply as soon as the file is saved.

| Key | Values | Meaning |
| --- | --- | --- |
| `style` | `voidline`, `windows`, `macos` | Layout preset |
| `dark` | `true`, `false` | Dark or light theme |
| `accent` | `#RRGGBB` | Seed colour for the palette |
| `wallpaper` | `default`, `live:<id>`, file path or `""` | Wallpaper drawn by Voidline (`default`: the bundled Orbit; empty: leave it to the compositor) |
| `wallpaperColors` | `true`, `false` | Derive the palette from the wallpaper |
| `clock24h` | `true`, `false` | 24-hour clock |
| `reduceMotion` | `true`, `false` | Turn animations off |
| `doNotDisturb` | `true`, `false` | Collect notifications without popups |
| `workspaceCount` | number | Minimum workspaces shown (Hyprland) |
| `terminal` | command | Terminal for apps that need one (default `ghostty`) |
| `uiScale` | `0.5` to `1.5` | Size of the whole shell (default `0.75`); the shell restarts itself when it changes |

### Live wallpapers

Besides still images, Voidline runs live wallpapers: small QML scenes that are
drawn by the shell's own renderer, with no browser engine. Three are bundled
(Orbit, Drift, Bloom), each with its own options in Settings. They are capped
at 30 fps, pause on battery and stop completely while windows cover the
desktop. Writing your own takes one QML file; see
[docs/live-wallpapers.md](docs/live-wallpapers.md).

### Window-manager settings

The Settings page named after your window manager (Hyprland or Niri, detected
at runtime) controls gaps, borders, corner rounding, animations, keyboard
layout and pointer behaviour, plus extras of that window manager. The shared
values are stored once under `desktop`, so the look carries over when you
switch between Hyprland and Niri.

Voidline writes them to a generated file that is loaded after your own config:
`~/.config/hypr/voidline-settings.lua` or `~/.config/niri/voidline-settings.kdl`.
Turn off "Let Voidline manage ..." and that file is emptied, so your own config
decides again. On Niri a few switches (tap to click, natural scrolling,
animations) can only be turned on from here, not off, when your `config.kdl`
already enables them.

Any setting can also be changed from a script or keybind:

```bash
qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell set desktop.gaps 16
```

`voidlinectl` (optional, built by the installer when Rust is installed) edits
these with validation and can check your setup:

```bash
voidlinectl set style macos
voidlinectl doctor
```

## How it is put together

```
shell/
  shell.qml        entry point: one bar (+ frame/dock) and panel host per screen
  core/            Config (settings), Theme (colours, shapes, type), Motion, Style, Shell (UI state)
  compositor/      Compositor (neutral model) + one backend per window manager
  services/        Audio, Battery, Brightness, Network, Notifs, Apps
  widgets/         Buttons, slider, tile, icons, the concave join
  bar/             Bar layouts per style, workspaces, clock, tray, status, task list, dock, frame
  panels/          Launcher, quick settings, notifications, wallpaper
  settings/        The settings window
config/            The files hooked into Hyprland and Niri
helper/            voidlinectl (Rust)
```

Two rules keep it portable:

1. Only `compositor/` talks to a window manager. The rest of the shell sees
   `Compositor.workspaces`, `Compositor.windows` and a few actions. Adding a
   window manager means adding one backend file.
2. A style only changes geometry (`core/Style.qml`) and the bar arrangement
   (`bar/Bar.qml`). Colours, widgets and panels are shared.

## Status

Working in 0.4.2 „Starlight“: bar, screen frame, dock, task list, workspaces, tray, clock,
launcher, quick settings (network, Bluetooth, do not disturb, theme, volume,
brightness, power), notifications, wallpaper with palette extraction, minimise,
live style switching, and a settings app with network, Bluetooth, display,
sound, power, style, wallpaper and colours, window manager, interface,
notifications, keyboard shortcuts, default apps, printers, date and time and about pages,
a password dialog (polkit agent) for changes that need administrator rights,
a lock screen (session lock, unlocked through PAM) and media controls in quick
settings (any MPRIS player).

Also part of the shell: volume and brightness popups, screenshots and screen
recording, clipboard history, a calendar on the clock, a window switcher, a
command runner in the launcher (type `>`), a first-run welcome screen and a
login screen theme (`./install.sh --sddm`) and boot splash (`./install.sh --plymouth`, supported linux-zen GRUB setups).

Some features use small helper programs and stay switched off, with a note in
Settings, until they are installed (`./install.sh --install-deps` installs all
of them): `cliphist` and
`wl-clipboard` (clipboard history), `grim` and `slurp` (screenshots),
`wf-recorder` or `gpu-screen-recorder` (recording; OBS works through its
built-in WebSocket server), `hyprsunset` or `gammastep` (night light),
`pacman-contrib` (update check), `ghostty` (the default terminal), `cups`
(printing). For printers that need a driver, also install
`system-config-printer`.

The shell is in English and German; adding a language is one file, see
[docs/translating.md](docs/translating.md). The Lyra assistant and the Voidline
terminal from 0.3 are not part of 0.4.

Known limits:

- Niri has no hidden workspaces, so minimised windows sit on a normal
  workspace named `minimized`. Voidline hides it from the bar, but you can
  still scroll to it.
- Several screens work (each gets its own bar; panels open on the screen in
  focus; desktop icons sit on the main screen), but have been tested on one
  laptop with a virtual second screen only.

## Help and contributing

- [Troubleshooting](docs/troubleshooting.md): the bar does not start, going
  back to a plain desktop, resetting settings, screen sharing, printing.
- [Changelog](CHANGELOG.md): what changed in each version.
- [Live wallpapers](docs/live-wallpapers.md): writing your own.
- [Translating](docs/translating.md): adding a language.
- [Contributing](CONTRIBUTING.md): bug reports, ideas and code.

Found a bug or have an idea? [Open an issue](https://github.com/ShadowOkami4/voidline/issues/new/choose).

## How it was made

Voidline is written and designed by me, ShadowOkami4. For the hard parts I
worked with an AI assistant, Anthropic's Claude: tracking down bugs in the
Quickshell and Hyprland plumbing, the Wallpaper Engine renderer and its
shader translation, the colour maths of the Material 3 schemes, and
reviewing larger changes. Every change was read, tested on my own desktop
and decided on by me; the design, the choices and any mistakes left are
mine.

## License

MIT, see [LICENSE](LICENSE).
