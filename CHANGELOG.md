# Changelog

## Unreleased

- Added guided Arch setup, session-specific portal selection, user file rollback
  and a GRUB theme. Boot artwork requires manual activation.
- Target Voidline by its Quickshell path. Reconcile switcher tasks by ID and
  use per-output Niri workspaces. Added Niri pointer focus scroll limits.
- Improved Settings wheel scrolling, tablet mapping, Bluetooth feedback,
  screenshot deletion and slider icons. Added bar and Dock appearance controls,
  tray click preferences and an optional notification bell.

- **Widgets: more to customise**. Each desktop widget has a card colour,
  an accent colour (eight to pick, the theme's or one of its own with a
  colour picker), round, soft or square corners and an outline switch.
- **Frosted glass** replaces "see-through": the wallpaper behind a widget,
  live wallpapers too, is blurred. The media widget can show its cover,
  blurred, as the background, and its styles no longer draw their own
  solid card over a see-through one.
- Bar widgets and tray icons open their panel right where they are (under
  them, or over them in the Windows style), kept on the screen.
- **Widget variants**: every widget has two or three looks now. Clock
  (classic, stacked, analog), battery (ring, bar, large number), network
  (row, tile, minimal), sound (sliders, dial, compact), timer (buttons,
  ring, compact), system load (rings, bars, compact), weather (card,
  large, list), agenda (list, calendar sheet, next event), phone (row,
  card), power mode (track, tiles, compact); media keeps its four.
- **Widgets page redesigned**: your widgets on top in a large live picture
  of the desktop (the real widgets, drag to move, click to edit) with the
  bar's widgets as large buttons under it; a click opens
  an editor with a large live preview, the variants drawn live to pick
  from, the options and what to do with it; below, a live gallery of all
  widgets to add to the desktop or the bar.
- **About** shows the Voidline logo.
- **Voidline style bar size**: small, normal or large (Settings > Style);
  everything on the bar grows or shrinks with it.
- **Hyprland window animations in styles**: Smooth, Pop, Slide, Fade,
  Bouncy, Unfold and Fast, each slow, normal or fast; "From hyprland.lua"
  keeps your own.
- **Hyprland gaps apart**: the gap to the screen edge and the gap between
  windows are set on their own.
- **Hyprland border colours**: the theme's, your own (a colour picker; two
  or three colours make a gradient at an angle you pick, for focused and
  for unfocused windows alike), or the ones from hyprland.lua.
- **Hyprland page redesigned**: a preview of the desktop on your wallpaper
  (border gradients, shadows, dimming, and the window animation, which
  loops while the Motion tab is open), then short tabs: Look, Motion,
  Input and Gestures (Niri on Niri). Gaps and corners share one row.
- **Windows style taskbar options** (Settings > Style): hide the taskbar
  automatically (it comes up when the pointer reaches the bottom edge and
  stays up while a panel from it is open), buttons in the middle or on
  the left, the taskbar small, normal or large, and the workspaces on it
  or not.
- **macOS style dock auto-hide**: windows reach down to the bottom edge and
  the dock comes up when the pointer gets there.
- **Voidline logo on the start button** in the Windows and macOS styles
  (in macOS on the menu in the top left and the apps button in the dock),
  in colour or in one colour, instead of the style's own symbol.
- Bar widgets open their full view on a click; the "Widget settings"
  button under it only comes with a right click.
- **Media in the bar, your way.** Four looks (symbol, title, cover with
  title, or a small player with back, play and next), the artist after the
  title, how much room the title gets, titles that scroll when they do not
  fit, a thin progress line, a click that plays or pauses instead of
  opening the card (right click still opens it), scrolling to skip tracks,
  and hiding it while nothing plays.
- **Media card styles**, for the bar's popup and the desktop alike: the
  card as before, a long one with a big cover, a vinyl record that turns
  while the music plays, and a terminal with a prompt and a progress bar
  made of blocks. In the new ones the progress bar seeks on a click.
- **Notifications redone.** A small header names the app (its real name
  and logo, "Discord" rather than "discord") and how long ago it came in;
  below it the sender's picture in a circle, a bold title and up to four
  lines of text. Clicking the card does what the app does on a click (opens
  the chat), so there is no lone "Open" button any more.
- **Action center without the music player**; it is a widget now, for
  those who want it.
- The boot splash is now a single shape that keeps changing (cookie,
  flower, clover, soft square) and stays at least two seconds; the login
  screen draws its own background. Other notification daemons (dunst) are
  blocked so they cannot take over the notifications at startup.
- **New login screen.** At rest it shows the date and a large clock over
  the wallpaper; any key or click blurs the wallpaper and brings up your
  picture in a slowly turning cookie shape with the password field, which
  has a show-password button and an arrow to sign in. A wrong password
  shakes the field, Caps Lock is pointed out, other people on the computer
  appear as small faces, and session and keyboard layout fold out as lists.
  A minute without input goes back to rest. Install with
  `./install.sh --sddm`.
- **Boot splash** (Plymouth): a lilac cookie turning around a dark void
  with a breathing cyan glow, small shapes on their orbits and a thin
  progress bar; the disk password is asked in a matching field, one small
  cookie per character. Install with `./install.sh --plymouth`.
- **File icons for everything common.** Documents, spreadsheets,
  presentations, e-books, code in many languages, archives, disk images,
  packages, fonts, 3D models, keys and more each get a sheet with their
  symbol and a coloured label (PDF, DOC, ZIP, PY ...). New folder icons for
  cloud, locked, screenshots, books, backups, apps, camera and the system,
  and devices from phone and printer to headphones, keyboard and network.
- **Widgets** (Settings > Personalisation > Widgets): system load (processor,
  memory and heat as rings), power mode (power saver, balanced,
  performance) and your phone (battery, Ring it, Send clipboard) as cards on
  the desktop and as small widgets in the bar, in all three styles. Drag a
  card on the desktop or on the little screen map in Settings to move it;
  right click it to remove it. A bar widget opens the full one on click; the
  power mode also switches with the mouse wheel. Kept in the hidden file
  `~/.config/voidline/.widgets.json`, which can be edited by hand. The system
  gauges read `/proc` only while one of them is on screen.
- **More widgets:** clock (with seconds, date and the clocks for other
  places), weather (now and the next days), media, agenda (your next
  events), battery, network, sound (volume and microphone) and a timer with
  one-click presets. Weather, media, agenda and timer also fit in the bar.
- **Widget options:** each desktop card has a background (card,
  see-through, none) and a size (small, normal, large), plus options of its
  own: which gauges the system load shows, seconds on the clock, the weather
  forecast, how far the agenda looks ahead, media hiding when nothing plays.
  Bar widgets have their own options too. Open them with the tune button in
  Settings > Widgets.
- **Widgets page redesigned:** a switch between the desktop and the bar on
  top; the desktop view has a larger screen map (click a card for its
  options) and a gallery of all widgets to add; the bar view shows a live
  preview of the bar.
- **More customizing for bar widgets:** put each one on the left (by the
  clock), in the middle (by the workspaces) or on the right (by the tray),
  in all three styles; choose the look of all of them (like the style, pill,
  coloured or flat) and the spacing; per widget, show or hide its text
  (numbers, temperature, title, next event, mode name) and colour its
  symbol. The arrows move a widget within its place.
- Large and small desktop widgets (and the bar preview in Settings) stay
  sharp: text, symbols and shapes inside them switch to their scalable way
  of drawing instead of being stretched. In the Voidline bar, widgets on
  the left sit right after the clock when no window buttons show.
- **Printers** page in Settings (Device → Printers): see your printers and
  what they are printing, set the default, print a test page, pause, remove,
  cancel jobs. Add printers by searching the network and USB or by address;
  network printers need no driver; one added by address gets its real name.
  Shows what the printer reports (out of paper, jam, ink, cover open).
  Switches CUPS and Avahi on when they are off. The installer now installs
  `cups` and `avahi`.
- `install.sh` is executable again; `./install.sh` failed with "Permission
  denied" in 0.4.0.
- The default terminal is now **Ghostty** (was kitty), and the installer
  installs it. If the terminal in Settings is not installed, Voidline uses
  the first one it finds instead of opening nothing.
- `./install.sh --uninstall` also undoes what the installer changed for screen
  sharing (`xdph.conf`) and remote control (portal files), and removes the
  Files right-click entries. Before, screen sharing failed after uninstalling.
- **Style changes are animated:** the bar, frame and dock of the old style
  slide out over the screen edge, the new ones slide in.
- **Redesigned settings pages:** Sound (output in use with its volume, devices
  by kind, microphone, every app with its own volume), Bluetooth (status card,
  your devices as cards with battery and connect/forget), Network (the
  connection in use with address, router and speed or signal) and Battery &
  power (battery gauge, health, power draw, energy; session buttons as tiles).
- Lock & sleep shows at a glance when the screen locks, turns off and
  sleeps, with a Lock now button; Notifications puts Do not disturb and
  "quiet for a while" on top; the Hyprland/Niri page has a live preview of
  gaps, borders and rounding.
- Accessibility: the six main aids (contrast, motion, magnifier, on-screen
  keyboard, screen reader, calm windows) as one-tap tiles on top; Apps &
  startup shows how apps look (dark or light, icon set, pointer, colours)
  with real app icons, and startup entries carry their app's icon.
- **Phone** (Settings > Connections > Phone, through KDE Connect): install
  with one click, opens the ufw ports if the firewall is on, pair phones
  found nearby or accept their request, then battery, Ring it, Send
  clipboard, Ping and the KDE Connect app; the phone's notifications show
  as Voidline notifications. KDE Connect is started with the session.
- **Quick settings redesigned.** A header with your picture, name, how
  long the computer has been on and the battery; settings, lock and a
  power button that folds out Sleep, Log out, Restart and Shut down.
  Eight round toggles turn from a circle into a cookie shape when on, new
  among them Keep awake (no automatic lock, screen off or sleep),
  Microphone, Colour picker, Screen reader and On-screen keyboard.
  Screenshot and screen recording share one split button; while
  recording, its right half turns red and counts the time. The system
  gauges left the panel; they return later as widgets.
- **Calendar redesigned** in two columns: today large with the week
  number, places and weather on the left, plus "Coming up" with the next
  two weeks; the month on the right, today as a cookie shape. In the Voidline style it now opens right under the
  clock, and without a town set it asks for one for the weather.
- **Window switcher (Super + Tab) redesigned.** Workspace chips show the
  icons of their windows; the highlighted window grows and gets a ring;
  each window shows its app and workspace. New: type to search, Delete or
  the × closes a window.
- **Settings sorted anew:** Connections, Personalisation, Devices, Windows
  and keys, Apps, System. Default apps shows your browser, files, terminal
  and mail app as large tiles; Keyboard shortcuts are grouped and the most
  important ones are shown as large keys.
- **The screen reader reads Voidline too.** Buttons, switches, sliders,
  tabs and texts of the bar, panels and Settings tell Orca what they are,
  what they are called and whether they are on. Icon-only buttons have
  words ("Shut down", not "power settings new"). Everything clickable is
  reached with Tab, pressed with Space or Enter and shows a ring; sliders
  move with the arrow keys; pages scroll along. In Settings, a page chosen
  from the keyboard takes the focus and F6 jumps between the list and the
  page. Super + Alt + O switches Orca on and off from anywhere.
- **Remote control asks in Voidline's own dialog.** When KDE Connect,
  RustDesk or another app wants to move the pointer and type, Voidline
  asks (Allow once, Don't allow, Always allow). The new voidline-portal
  sits in front of xdg-desktop-portal-luminous and passes everything on
  to it once you agree; luminous's own dialog is switched off only while
  this one asks. Apps you always allow are listed on the Phone page and
  can be taken off; apps you already allowed in luminous keep that.
- **Install apps** looks like a small store: a status card with the update
  button, progress and tiles for updates, firmware and the last snapshot;
  popular apps as tiles; results as cards with the app's logo.
- **Snapshots before updates**: with Timeshift installed (one click in
  Install apps), "Update everything" first saves a snapshot of the system,
  in the same password prompt, and stops if it cannot; the newest three are
  kept. "Snapshot now" and Timeshift's own app for restoring are next to it.
  Works on ext4 (rsync) and Btrfs; your home folder is left out.
- **Firmware updates** through fwupd in Install apps: which devices get
  firmware this way, a check with the makers (LVFS), and one Update button;
  says when a restart is needed. The installer now recommends fwupd.
- **Keyring**: Settings > Users & region > Passwords shows whether apps can
  keep passwords safely, installs gnome-keyring with one click (the login
  screen unlocks it), tells Chromium, Chrome, Brave, VS Code and Electron
  apps to use it instead of plain files, and opens Seahorse to see saved
  passwords. The installer now recommends gnome-keyring.
- Fixed: the Printers page took seconds to open, because CUPS first looked
  for printers on the network; it now asks for this computer's printers
  by name and opens at once.
- Fixed: Apps & startup listed no icon sets or pointers and did not find
  the night light tool (broken since the pointer change on 5 December).
- **pacman package** `voidline-git` (`packaging/voidline-git`): `makepkg -si`,
  then `voidline-setup`. Settings → About knows package installs and offers
  to switch to a version pacman brought.
- Desktop icons only on the main screen when there are several.
- Fixed: the rounded bottom corners of the Voidline frame sat beside the frame
  on Hyprland 0.57.
- The installer keeps only the two newest backups of the shell folder.
- Docs: [troubleshooting](docs/troubleshooting.md) and
  [translating](docs/translating.md).

## 0.4.0

A full rewrite. 0.3.0dev stays available under the tag `v0.3.0dev`.

- One shell for **Hyprland** (Lua config, 0.55+) and **Niri**.
- Three **styles**, switchable live: Voidline (connected bar, screen frame,
  attached panels), Windows (taskbar, start menu) and macOS (menu bar, dock).
- **Minimise** on a tiling window manager, with the task list and dock.
- Launcher with apps, calculator, command runner (`>`) and web search; quick
  settings; notifications; calendar; window switcher; clipboard history;
  emoji picker; screenshots and screen recording; media controls.
- **Settings app**: network, Bluetooth, display, drawing tablet, Stream Deck,
  sound, lock and sleep, battery and power, storage, games, style, wallpaper
  and colours, window manager, apps and startup, start menu, interface,
  notifications, keyboard shortcuts, default apps, installing apps, date and
  time, users and region, accessibility, about.
- Wallpapers with palette extraction and **live wallpapers** (QML scenes).
- Lock screen (PAM), polkit password dialog, screen-sharing picker, login
  screen theme (SDDM), Voidline pointer and icon theme.
- English and German.
- `voidlinectl` for scripts and a `doctor` check.

Not part of 0.4: the Lyra assistant and the Voidline terminal from 0.3.
