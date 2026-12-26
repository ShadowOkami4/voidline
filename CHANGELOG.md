# Changelog

## Unreleased

- **Installer in its own screens**: `./install.sh` opens a terminal UI with
  the Voidline logo in colour (drawn from the logo's own shapes, in a big
  and a small size, also in the Linux console's eight colours): pick the desktop, turn parts on or off in groups, check
  the plan, then watch each step with its log. Without a terminal, or with
  `VOIDLINE_PLAIN=1`, it asks line by line as before.
- **More to choose**: power profiles (tuned-ppd), firmware updates (fwupd),
  system snapshots (Timeshift with cronie), wtype, Gamescope, zsh with its
  plugins and fastfetch, zsh as login shell, and turning on multilib for
  Steam.
- **The installer does the system steps**: services start right away
  (NetworkManager, Bluetooth, printing, power profiles), the login screen is
  enabled for the next boot, and a systemd-networkd/iwd setup can switch to
  NetworkManager at the end. sudo asks once.
- **Thunar instead of Nautilus**: the installer sets up Thunar in Voidline's
  colours and makes it the file manager when none is chosen. **Super+E** now
  opens the file manager chosen in Default apps; it replaces the bind of
  Hyprland's example config, which started one fixed program.
- **Login screen size**: the SDDM theme is a little smaller on a small
  screen (a laptop) and has a size of its own, `scale=`, set from Settings >
  Styles > Shell screens > Login (asks for your password, kept on reinstall).
- **Pointer and icons from the start**: the installer chooses Voidline's
  pointer and icons while the stock ones are set, so they show at the first
  login.
- **Thunar out of focus and its questions**: a Thunar window without the
  focus keeps Voidline's colours instead of Adwaita's grey, and questions
  such as emptying the trash are rounded cards with pill buttons.
- **A tidier launcher**: About Xfce, Bulk Rename, Thunar's preferences, the
  printing, sound, tuned and Timeshift windows, the v4l2 test tools and
  Avahi's browsers are left out of the launcher (they repeat Settings).
  `~/.config/voidline/hidden-apps.txt` hides more by desktop id, `-id`
  shows one again.
- **Updates no longer stop at "local edits"**: the shell's Python helpers
  left bytecode caches in its folder, which the installer took for your own
  changes, so every update after the first start kept the old shell. They
  are ignored and no longer written. The icon theme, which the shell
  recolours for the accent a moment after it starts, is replaced and rolled
  back without that check too.
- **Faster plan**: the installer asks pacman once for all packages instead
  of once per package, so the step before the review no longer stalls.
- **The guided setup builds the extras too**: voidlined, voidlinectl,
  rl-wallpaper-engine and the screen-sharing picker, which before came only
  with a plain `./install.sh` run.

## 0.4.2 „Starlight“

The first release with a name.

- **Desktop redesign**: the bar, taskbar and dock of every style as in the
  Starlight prototype. Windows: start tile, search pill, task cells with an
  indicator bar, tray icons folded behind a chevron, a status pill and a
  stacked clock (pills variant too). macOS: logo, app name, status and
  search. Voidline: split clock, plain status icons. The dock is a Material
  3 plate with the launcher tile and the trash.
- **Bar colour** (Settings > Styles > Desktop, new): neutral, tinted, accent
  or glass, with an opacity slider, beside a full-size preview of the
  desktop in every style with the launcher and quick settings open.
- **Launcher and quick settings redone** in Material 3 Expressive: a large
  search, tab chips, footer with Manage apps and the power fold; quick
  settings with the time, connection cards with switches, round toggles
  (Game mode among them), one slider card and a split capture button.
- **Wallpaper picker (Super + W, new)**: a sheet over the bottom of the
  screen; the desktop shows the picture in focus at once without saving
  anything. Pictures, live wallpapers and Wallpaper Engine in one carousel,
  the screens as arranged to choose from, the picture's colours as the
  accent, sound and frame rate for moving ones. The Workshop tab shows your
  subscriptions (rated for everyone) and searches the Wallpaper Engine
  Workshop with a Steam Web API key (Settings > Wallpaper & colours). The
  shell subscribes with that key, Steam downloads, and "Subscribe and
  apply" sets the wallpaper as soon as the download is there; the picker
  scans again each time it opens, so new downloads show up.
- **Game screen (Super + G, new)**: the library full screen, the game in
  focus as the background with its logo, when it was played, the start
  profile and a large Play; recent, all, Steam and other games; search,
  favourites, the game folder. Works with a game controller (A play, B
  close, X start profile, Y search, LB/RB tabs). The picture button chooses
  cover, background, logo and icon from Steam, your own file or
  SteamGridDB (API key in Settings > Games) and writes them to Steam's own
  grid folder; Voidline keeps a copy of anything it replaces and "Reset to
  Steam" takes back only its own files.
- The game screen rises from the bottom edge as frosted glass (Hyprland
  blurs it; its own layer animation is off for it) and turns solid as it
  arrives, the game in focus sliding in from the left and the library
  from the right; it reopens in place on the first recent game;
  the wallpaper picker's sheet rises and unfolds and its pictures come in
  from the right. Closing runs back, faster.
- **Game screen and wallpaper sheet, lighter**: the game screen now grows
  into place with a fade instead of sliding a full-screen rounded mask up,
  so opening and closing cost no full-screen texture; the background art
  crossfades between games instead of flashing dark; the library cards
  keep their size and scale, so the focus moving never redraws a rounded
  picture, and the cards stop working out their entrance once they are in.
  The tabs of both are one connected M3 button group, and the keys and
  controller buttons show as keycaps in one row at the foot.
- **API keys in the keyring**: the Steam Web API and SteamGridDB keys are
  kept by the Secret Service (`keys.py`); the shell never reads them back.
- The start profile of Settings > Games is now saved and shown on the game
  screen. "Start profile" there edits a game's Steam launch options
  directly (`launchopts.py`): take the profile with one press or type your
  own. Steam only reads them at its start, so it is closed for a moment
  and started again (not while a game runs); the file is backed up first
  and "Back to before" restores what was there.

- **Every screen around the desktop redone** as in the prototype:
  - **Notifications**: Material 3 cards with the app's tinted shape, reply
    pill and action buttons; several from one app fold into a stack ("App ·
    N more"). The **OSD** is one pill at the bottom (volume with the output's
    name, brightness with the screen's), switches as small pills. The
    **reload notice** is a bar bottom left with "Show log".
  - **Dialogs** (password prompt, open with, pairing) share one frame: shape
    symbol, question, the essentials, two buttons. Open with picks the
    default app first and offers "Just this once" or "Always".
  - **Screen sharing picker**: screens in their real arrangement with live
    pictures, windows as live previews, or an area. "Hide notifications"
    keeps notifications, the OSD and the reload notice out of the shared
    picture (Hyprland, `no_screen_share`). Sound and pointer are the asking
    app's choice.
  - **Window switcher** (Super + Tab): full screen, one row per workspace
    with live previews; typing filters, Del closes, a number or dragging
    sends a window to a workspace.
  - **Menus**: arrange window (with "Move to <next screen>", Hyprland and
    Niri), workspace, tray and the Wi-Fi/Bluetooth menu share one row style.
  - **Calendar** in one column (the world clocks and the weather are widgets
    now); events can be added, changed and repeated as before.
    **Clipboard** with pins (kept across restarts), image previews, colour
    swatches and kinds; **emoji** with groups to jump to and recently used.
  - **Shortcut overview** (Super + H) in three cards with a search; the
    **on-screen keyboard** is a whole keyboard in the layout in use (QWERTZ
    or QWERTY) with Shift, caps lock and AltGr.
  - **Lock screen**: the wallpaper under a soft shade, the stacked clock,
    the lock as a cookie that turns while the password is checked, counts
    of notifications only, quiet status icons; the widget zones left and
    right sit in the bottom corners. The password check is unchanged.
  - **Welcome** opens with the logo intro (any key skips it) and then asks
    for layout, dark theme and size; `qs ipc call shell welcome` shows it
    again.
  - **Login screen (SDDM)**: the intro's void with its shapes, the time
    large while resting, your picture in a turning cookie when asked;
    German when the system is. Needs `noto-fonts`; install with
    `./install.sh --sddm`.
- **Playback widget, mix and match**: every layout (wide, square, pill,
  cover) now takes every line: the progress wave, live audio bars or none,
  and optional lyrics. Lyrics are synced to the song, from LRCLIB (free, no
  account; only the title, artist, album and length are sent, and only
  while a widget shows lyrics); on the cover the next line waits below the
  one being sung. Tracks without synced lyrics simply show no lyrics. The
  old "Wave" switch becomes Line > None. The card a click on the bar
  chip opens has its own "Line in the card" and "Lyrics in the card".
  Settings > Widgets shows the Line under the variants.
- **Settings > Widgets, refined**: the live desktop at the top stays as it
  was. Several widgets of one kind can stand on the desktop now ("Add
  another" copies the chosen one; the gallery's button always adds one);
  they are numbered, and chips pick which one is open. The bar part got its
  own editor: a click on a bar widget opens it with the chip drawn big, its
  place in the bar, each look drawn as a tile and all its options, and
  beside it the card a click on the chip opens, with its variants drawn and
  its own line and lyrics. Until now the bar widgets' options could not be
  changed in Settings at all.
- **System load, smooth and as fast as you like**: it no longer blinks on
  every reading (the rows and rings were rebuilt each time); numbers, rings
  and the curves glide to the new values, the history scrolls along. A new
  "Update every" (100 ms, 250 ms, 500 ms, 1 s, 2 s, 5 s, like btop) and
  "History shows" (15 s to 3 min). One small reader runs while it is shown
  instead of a new process per reading.
- **Own look per widget**: switch on "Own look" and that widget gets its
  own background, card and accent colour, corners, outline and size, while
  the others keep the shared look. "Lock in place" keeps it from being
  dragged by accident.
- **Game screen, lighter while closed**: its pictures (hero, logo, covers)
  load while it is shown and a minute after; closed, they let go of some
  40 MB that they held all the time before.
- **No more leftover background programs**: after a reload, monitors and
  the audio filters from an earlier start sometimes kept running (the
  microphone noise filter then ran twice). Each of these programs now
  notes itself and ends the one left over from before, per shell.
- **voidlined, a background service in Rust** (`daemon/`, docs/backend.md):
  one small service (about 4 MB) does what took seven programs (about
  60 MB): system load, network state (NetworkManager over D-Bus), drives
  (UDisks2), tablets and Stream Decks plugged in (kernel events), sleep and
  lock requests (logind). The shell talks to it over one socket; systemd
  starts it when the shell connects. It is optional: without it the shell
  uses those programs as before, and hands over or back on its own.
  `install.sh` builds and enables it when Rust is installed; the package
  ships it.
- **Game library and backgrounds through voidlined**: the Steam library is
  read in about 10 ms instead of 0.9 s, grid art and Wallpaper Engine
  backgrounds without starting Python, and the service watches those
  folders: a game installed or removed, new art or a downloaded background
  appears without opening anything again. Without the service the shell
  scans itself, as before.
- **Bluetooth, audio bars, monitor brightness, VPN and drives through
  voidlined**: it is the Bluetooth pairing agent itself (no `bluetoothctl`;
  a second shell no longer takes the role away), draws the media widget's
  live bars from PipeWire (no `cava`), sets the brightness of monitors over
  the cable directly (no `ddcutil` per slider step), hears VPN changes from
  NetworkManager (no `nmcli` every 4 seconds) and lists drives from
  UDisks2 (no `lsblk`). Each falls back to the program it replaces.
- **Helper programs end with the shell**: they no longer outlive a shell
  that was killed (seen: ten clipboard watchers left over, each saving
  every copy again).
- **Bar media chip**: "Live audio bars instead of the wave" swaps the
  chip's wave for small bars. The chip now also follows its other options,
  which it ignored before: Look (symbol, title, cover, player with back and
  next), Show the artist, Room for the title, Scroll titles that do not fit
  and Progress line. The bars come from voidlined (or `cava` without it)
  and only while bars are on screen and music plays.
- **Displays, as in the prototype**: the arrangement is a dotted canvas
  with the screens as cards (their wallpaper inside, a number, name and
  resolution), a ghost where the dragged screen will snap, the edge it
  lines up with, and in words where it lands ("Snaps in · right of … · tops
  line up"). Zoom and Fit layout float at the bottom; arrow keys nudge the
  selected screen to the next spot; Beginning, Middle and End line it up
  with its neighbour's edge. Changes ask in a dialog whether to keep them
  and go back after 15 seconds otherwise.
- **Widgets page lighter**: switching between all screens and one screen
  no longer slides; previews stand still while a widget is dragged, the
  wallpapers there are loaded smaller, and of the variant and gallery
  tiles only the chosen or hovered one runs live. The page opens about
  twice as fast: previews are built just after it shows, a resting one is
  kept as a picture and its widget let go, and only the bar of the style
  in use is drawn.
- **Segmented buttons** that fill a row give each segment the room its
  words need; short of room, only the chosen one keeps its mark (seen:
  "Landscape" under its check mark in Displays > Orientation).
- **Power & lock on a PC**: without a battery the top card shows what the
  graphics card draws now (and its limit), processor load and temperature
  and the graphics card's heat and load, with short histories. Read by
  voidlined (NVIDIA through NVML, AMD through hwmon), only while the page
  is open; without it through hwmon and `nvidia-smi`.
- **About: a very small game**: five clicks on the logo, then catch the
  shapes for 15 seconds; each catch makes the next one quicker. The best
  round is kept.
- **Windows & bar header**: the live picture sits in a tonal card like a
  screen, the windows have an app badge, a title and content blocks (the
  focused one in the accent colour), and pills below say what it shows
  (layout, gaps, corners, border, animation); replay is a tonal button.
- **Network**: typing a Wi-Fi password no longer loses the field (and
  what was typed) when the list refreshes; the order also stands still
  while typing. The hotspot works: its state is read correctly (the query
  used a field nmcli refuses, so it always looked off), the saved hotspot
  starts without typing the password again, and a new password goes to
  NetworkManager on its input instead of the command line. **Share with a
  QR code** for the Wi-Fi in use and for the hotspot: the password is read
  only when asked, drawn into the code by voidlined (or `qrencode`) and
  dropped. The code has Voidline's own look: round dots, rounded corner
  eyes in the accent colour and a Wi-Fi cookie in the middle (made with
  the highest error correction, so phones read around it).
- **Network details**: a tune button on every saved Wi-Fi (and a click on
  the cable) opens what the connection has right now (addresses, router,
  DNS, hardware address, band and speed) and its settings: show the saved
  password (read only when asked) or set a new one, connect
  automatically, metered, the hardware address on this network (private,
  new each time or real), the IP address by hand and your own DNS (with
  Cloudflare, Quad9 and Google to pick), and forgetting it. Under More, as
  in the prototype, DNS and **Proxy** (off, automatic with a PAC address,
  or by hand for HTTP, HTTPS and SOCKS, with addresses that skip it): the
  desktop's own proxy setting for browsers and apps, and a file of
  Voidline's own for terminal programs. New group **This device**: the
  name in the network and a private hardware address for every Wi-Fi
  (a file of Voidline's own in /etc/NetworkManager/conf.d; asks for the
  password).
- **Wallpaper Engine scenes can no longer take the desktop down**: a very
  heavy scene (3–5 GB per screen) filled the graphics card, Quickshell
  could not draw any more and restarted, and the renderers of before kept
  running beside the new ones (five for three screens, 21 GB). Renderers
  now note themselves, and the next start of the shell ends the ones left
  over; one that does not end when asked is killed after 5 seconds; with
  less than 2 GB of RAM or 400 MB on the graphics card left, the renderer
  started last stops and its screen shows the preview.
- The bar's power-mode widget named its mode for screen readers through
  a module it did not import (a warning on every start).
- **Voidline frame without seams**: at shell sizes other than 100 % the
  frame, the bar ends and the panels that grow out of the bar (quick
  settings, app menu, widgets) were placed on half screen pixels, which left
  a thin see-through line where the curved joins meet the frame. Their edges
  now land on whole pixels.
  The curved joins are now drawn as shapes instead of painted, so the one
  beside an opened panel no longer goes missing every other time.
- **Media keys** (play/pause, next, previous) now go to the shell on
  Hyprland, which controls the player its media widget shows. Before, they
  were left to `playerctl` from Hyprland's example config, which is often
  not installed, so they did nothing.
- **Settings > Styles > Shell screens (new)**: all of these screens as
  pictures at full size, in four groups, with the intro to scrub through;
  "Show it" opens the real one where that is safe (the lock screen as its
  preview). Linked from Styles, Power & lock, Games and Wallpaper & colours.

- **Starlight foundation**: Material 3 Expressive tokens and components
  from the settings prototype now live in `shell/m3` (`import qs.m3 as M3`).
  The colour scheme is built from the same seed as the shell's theme, with
  a new colour style setting (`colorStyle`: tonal, vibrant, expressive,
  neutral).
- **New settings frame**: a Material 3 navigation drawer (a rail on narrow
  windows) with 17 areas in six groups instead of 30 pages. Areas that hold
  several of the older pages show them as tabs (Devices: Bluetooth, Phone,
  Printers, Storage, Drawing tablet, Stream Deck; Apps; Power & lock;
  Account & time; Wallpaper & colours; Windows & bar). The search finds the
  older pages and opens their area. Old page ids keep working.
- Settings tiles like any other window on Hyprland (the floating rule with
  a fixed size is gone); a floating one keeps its own corners and edges.
- **Every settings page in Material 3**: list rows, groups and the large
  cards use the Starlight scheme and type scale; all pages take their
  colours from it. **Home is new**: your wallpaper with the greeting and a
  search, what needs a look, the live state with a quick action each, and
  every area with what is set there now.
- **Rebuilt pages**: Notifications (do not disturb as the hero with a live
  popup preview, popups and per-app side by side), Sound (output as the hero,
  devices as cards, microphone and apps), Accessibility (grouped into seeing,
  hearing and using, with a size sample and a colour-filter preview) and Games
  (last played, game mode, the library beside the chosen game's launch
  options, tools as tiles).
- **Account & time is one page**: you and a live clock side by side, then
  language, passwords and printers beside date, time zone, weather, alarms,
  world clock and calendars. The old "datetime" page opens it.
- **Network, Power, Styles and Default apps rebuilt**: the connection in use
  as the hero with Wi-Fi beside hotspot, VPN and cables; battery or mains
  power beside a power-mode button group, one timeline for screen off, lock
  and sleep; the styles as a carousel; default apps as tiles that open the
  apps that can do the job. Search shows a moved page only once.
- **Settings without tabs**: every area is one page; detail pages open
  with a back arrow. Devices is one overview (what is connected now with
  its battery, Bluetooth, phone, drives); the drawing tablet shows where
  the pen reaches on a map of the screens, a drawn pen with its buttons and
  the express keys; the Stream Deck page shows the deck with the keys from
  StreamController and copies Voidline's commands for them. Keyboard &
  mouse holds the layout, pointer, touchpad gestures and every shortcut.
- **Wallpaper & colours is one page**: the wallpaper next to its colour
  scheme. A wallpaper now offers up to four schemes to pick from, there are
  four colour styles (tonal, vibrant, expressive, neutral), and the library
  filters with chips. Light and dark, colouring other apps, icons, pointer
  and night light moved here from "Apps & startup".
- **Windows & bar is one page**: a live picture of the desktop (wallpaper,
  bar, three windows in the chosen layout) above the window settings and
  the bar, size and font settings that were on "Interface" and the window
  manager page.
- **Apps is one page**: search and updates on top, then Discover,
  Installed, Default, Start menu and Autostart.
- **Displays like the prototype**: chips pick a screen, the desk picture
  sits next to the chosen screen's settings (orientation and scale as
  buttons, main screen and its bar as switches), brightness as sliders.
- **Lock screen like the prototype**: a live picture with your wallpaper,
  the clock, the widgets as pills to pick and the password field; looks,
  clock, status line and the wallpaper's frame rate as M3 lists. Styles
  links to the bar colours and the lock screen.
- **Bluetooth, Phone, Printers and Drives like the prototype**: each opens
  with the page's hero; Bluetooth devices as tiles with the battery in the
  corner and a breathing search line, drives as rows with free space and a
  split bar that turns red when almost full. Rows in every M3 list now wrap
  long explanations instead of cutting them off.
- **The wallpaper in use, Updates and AUR in M3**: sound, speed, fill and
  position, and every setting a scene brings, as M3 rows with switches,
  sliders and button groups; firmware, snapshots and the AUR as M3 lists.
- **No crash when Bluetooth headphones connect**: the shell no longer re-binds
  PipeWire nodes in the middle of a PipeWire event (default output, the
  wallpaper's sound stream, the Sound page); that crashed Quickshell in
  pw_proxy_destroy when a headset swapped its nodes.
- **Sound like the prototype**: a live level meter for the microphone,
  output cards named after the device (the screen's own name for HDMI),
  and the level meter or Wallpaper Engine's sound reaction no longer count
  as "microphone in use".
- **Equaliser, noise filter, system sounds** on the Sound page: six bands
  with presets, kept per output; rnnoise on the microphone for apps that
  record (package noise-suppression-for-voice); short freedesktop sounds
  for messages, devices and the charger. Both filters are PipeWire
  filter-chains Voidline runs itself, as smart filters: nothing in
  ~/.config/pipewire changes and PipeWire is never restarted.
- **Sound laid out like the prototype**: "Where sound goes" cards with the
  kind of device ("Headphones · Bluetooth", "Monitor · HDMI"), the noise
  filter and the input under the microphone, system sounds and the
  equaliser under the apps. The input opens in place as a menu of plain
  rows; the equaliser opens as a sub-page.
- **Settings pages brought closer to the prototype** (the parts without a
  backend are left out):
  - Home: "Suggestions for you" cards (battery, sound, network, screen
    timeout, colours from the wallpaper, new screens), and each area shows
    what is set now.
  - Styles: a carousel of the styles, the variant as a switch under the
    chosen one, colour intensity and the bar colour next to it.
  - Wallpaper & colours: a banner under a Wallpaper Engine scene that
    renders a preview with your own scene settings
    (`shell/engine-preview.py`).
  - Windows & bar: the window sliders sit in one card, "Focus follows the
    pointer" is next to blur and shadows, and the clock position and layout
    are switches (click the chosen one again for the style default).
  - Network: the hero names cable or Wi-Fi with speed and IPv4/IPv6, and a
    "More" group has airplane mode (rfkill, Wi-Fi and Bluetooth) and VPN.
  - Apps: "For gaming", "Creative" and "Office" cards above the popular
    apps.
  - Games: game mode shows next to Play, its switch has icons.
  - Notifications: "Quiet in games" can now be turned off (popups during
    game mode).
  - Keyboard & mouse: the layouts are chips next to their name, "Pointer"
    opens the cursor settings.
  - About: the logo next to the version, the system as chips, and buttons
    for updates and release notes.
- **New widgets.** Every desktop widget is redrawn in the Material 3
  Expressive design of the prototype: big rounded numbers, shaped symbols
  (cookies), rings and wavy progress lines. Each one has variants:
  - Clock: stacked (digits cut out of each other, two colours), block
    (hours in a block, minutes as an outline, a seconds bar, a tear-off
    date), hands (a scalloped dial) and simple (a pill).
  - System load: rows, rings or the last minute as curves; processor,
    memory and heat switch on and off (one stays on).
  - Weather: high/low, now, pill and three days.
  - Media: wide, square, pill and cover, with a wavy progress line and a
    play button that changes shape.
  - Agenda (today, list), month (month, week), and network, sound, power
    mode, phone, timer and battery as a pill or a tile.
  - New: **Storage** (pill, ring, all drives, from df) and **Recording**
    (pill, panel, tile): the screen, an area, a window (on Hyprland the
    open windows are offered) or **OBS**; the microphone and system sound,
    both mixed into one track when both are on (a short-lived PipeWire mix
    that is removed again), and the pointer on or off. Saved in
    Videos/Recordings. gpu-screen-recorder is used when installed (it can
    leave the pointer out), otherwise wf-recorder. OBS is controlled
    through its own WebSocket server (start/stop, scene, time; OBS 28 or
    later, Tools > WebSocket Server Settings), reading its port and
    password from OBS's settings at the moment of the call.
  - Widgets saved before keep a look close to what they had: old variant
    names are read as the nearest new one; the file is not rewritten.
  - The card fits the widget: pills are round at the ends, the big clocks
    stand without a card. A widget can be on every screen, and one whose
    screen is unplugged shows on the main screen (lined up at its right
    edge) until it is back.
  - Each widget holds on to a corner or edge of its screen (top, middle or
    bottom and left, middle or right, with a distance), so it keeps its
    place when the resolution changes. Places saved before are read as
    the corner they counted from.
  - One look for all widgets: Material 3 Expressive (solid), frosted, or
    liquid glass behind an experimental switch. The per-widget look,
    colour, corner, outline, size and lock options are gone.
  - Each widget can rest at fullscreen (on by default): with a game open
    it stops its animations and reading; Games still turns it off for all.
  - Power mode says when power-profiles-daemon is missing instead of
    showing switches that do nothing.
  - The clock still shows the clocks for other places under it.
  - The alignment option (mirrored widgets) is gone; the new designs have
    one layout each.
  - **Bar widgets** are compact chips now, in every style: a shaped symbol,
    a bold number, at most one small line (media with a round cover and a
    wave, system load, weather with high and low, recording that turns
    red with its time, power mode as three buttons, phone, agenda,
    storage, timer). They follow the look of all widgets. Recording,
    storage and the agenda can be in the bar now.
- Screen recording from Quick settings or the shortcut asks which screen
  to record when there is more than one (a click on it), instead of
  wf-recorder picking one.
- **Widgets page like the prototype**: the desktop with every screen as
  arranged (all, or one zoomed in), its wallpaper, bar and the live
  widgets; drag one, onto another screen too, and it holds on to the
  nearest corner or edge (shown with guide lines); copies and borrowed
  widgets are marked, and unplugging a screen can be tried out. Next to
  it the chosen widget (variants drawn small, what it shows as chips,
  lock screen, rest at fullscreen, remove) and its screen card (which
  screen or all, what it holds on to, the widgets of every screen). Then
  its variants large, the look of all widgets, the gallery, and the bar
  with each bar widget up close (a click puts it in or takes it out,
  pointing at one shows it in the bar). "Widget settings" in a widget's
  right-click menu opens the page with that widget chosen.
- **Fixed**: on Power & lock, the rows for screen off, lock and sleep no
  longer push their text past the right edge in narrow windows.
- **Fixed**: list groups no longer warn when a settings page closes.
- **Fixed**: settings rows with content below them (like "Add by address"
  for printers) were drawn over the top of the page.
- The settings prototype starts again (`prototype/settings-m3/run.sh`).
- About shows the release name with a sparkle.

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
