# Personalisation

## External apps

Open **Settings → Personalisation → Apps & startup → External apps**. The master switch suspends both colour controls and remembers the choices. Disable **Include Files (Nautilus) and GTK 4 apps** to keep GTK 3 styling while removing the shared GTK 4 palette. GTK 4 has one stylesheet for all apps, so this also affects other GTK 4 apps. Restart running apps to pick up CSS changes.

The first sync saves a private snapshot in `$XDG_STATE_HOME/voidline/theme-backup` (normally `~/.local/state/voidline/theme-backup`). The page can open this folder. It holds the original GTK 3 and 4 settings and stylesheets where present, plus a manifest of files, links and desktop appearance preferences. An upgrade can only capture what exists at upgrade time. A missing or damaged file in an existing backup stops syncing.

Switching off removes managed imports and generated sheets and restores recorded scheme and GTK dark preferences only if they still match the last write. Voidline skips symlinks, unknown stylesheets and subsequently edited generated files. The snapshot stays intact. If a sheet was modified by hand, compare it with the backup and remove only the unwanted rules. Icon and pointer settings are separate explicit choices in Apps & startup. Qt apps can follow the desktop preference. Voidline does not edit qt5ct, qt6ct or Kvantum themes.

### Terminal and zsh

**Terminal uses Voidline's colours** in the same group writes the shell palette as a Ghostty theme to `~/.config/ghostty/themes/voidline`. Background, text, cursor and selection use the surface and accent roles. The six terminal hues keep their meaning but lean up to 15° towards the accent. Voidline adds one marked line, `theme = voidline`, to `config.ghostty` unless the file already names a theme of its own. Open Ghostty windows reload at once when the palette or dark/light mode changes. Switching off removes only the marked line.

`config/zsh/voidline.zsh-theme` is a one-line prompt for Oh My Zsh: one rounded chip like the groups in the bar, then `❯`. The chip shows the folder, the git branch (● with changes, ⇡/⇣ ahead/behind), the Python venv, user and host over SSH, how long a slow command took and the exit code of a failed one. The chip takes the bar's container colour from the Ghostty theme; the text uses the terminal colours, so the prompt follows the palette and dark/light mode. To set it up:

```bash
sudo pacman -S --needed zsh zsh-autosuggestions zsh-syntax-highlighting zsh-completions
git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git ~/.oh-my-zsh
bash install.sh --setup        # installs the theme, and ~/.zshrc if you have none
chsh -s /usr/bin/zsh
```

Or set `ZSH_THEME="voidline"` in an existing `~/.zshrc`. `VOIDLINE_PROMPT_SLOW=5` shows the duration only from five seconds.

### GTK 3 apps take new colours while open

GTK 3 reads `~/.config/gtk-3.0/gtk.css` only when an app starts. So Voidline gives GTK 3 its colours as a small theme instead, `~/.local/share/themes/Voidline`, which imports the theme you had (Adwaita, or your own) and adds Voidline's rules on top. A second name, `Voidline-reload`, links to it; with every new palette the GTK theme switches to the other name, and GTK loads it again: Thunar and other open GTK 3 apps change colour at once. If you choose another GTK theme yourself, Voidline leaves it alone and goes back to the stylesheet in `~/.config/gtk-3.0`. Switching **Apps use Voidline's colours** off restores the theme you had and removes the Voidline theme.

### The Voidline icons

The Voidline icon theme is drawn in Material 3's manner: flat tonal shapes with large rounded corners, symbols in the dark tone of the same colour. With **Apps use Voidline's colours** on, the shell redraws it whenever the accent changes (`shell/icons/build.py --install`), so folders, drives, the bin and devices take the accent's palette on any colour. File types keep their own colour (PDFs red, spreadsheets green, code by language) but lean up to 15° towards the accent. About 135 file types have an icon of their own with their name on a pill (PDF, DOCX, ODT, PNG, RAW, MP3, FLAC, MKV, ZIP, ZST, ISO, DEB, APK, EXE, PY, RS, TS, JSON, TOML and many more), and the newer names of shared-mime-info, such as `text/x-shellscript`, are covered. App tiles keep the colours people know the app by. Apps without a drawn tile come from Papirus. GTK apps load the new colours at once. The shell's own app icons follow after its next start.

`python3 assets/icons/build.py` rebuilds the default theme in the repository; `--hue` and `--chroma` draw it for another accent.

### Files: Thunar and yazi

Thunar takes Voidline's colours from the GTK 3 stylesheet (**Apps use Voidline's colours**), with its own rules: the side pane as a raised, rounded navigation panel with the open place as a tonal pill, the path as pill buttons with the current folder in the tonal colour, the location and search as one pill, round toolbar buttons, rounded file tiles and selection, a soft rubber band, thin round scroll bars, round progress bars, pill tabs and a quiet status bar. `install.sh --setup` gives it a **Voidline** submenu in the right-click menu (Open terminal here, Open in yazi, Open with…, Set as wallpaper, Copy path), using the same scripts as Files, from `~/.local/share/voidline/file-actions`. It does so only where there are no custom actions of your own (Thunar's untouched stock file counts as none), and sets a few defaults once, each only if you never changed it: no menu bar, no frames around thumbnails, folders first, thumbnails for every file, larger side pane icons, the location as path buttons, and Delete next to Move to bin. Choose the default folder app under Settings → Default apps.

**Terminal uses Voidline's colours** also writes a yazi flavor to `~/.config/yazi/flavors/voidline.yazi`: tabs, mode and status in rounded pills like the zsh prompt, the hovered file in the selection colour, folders and their icons in the accent. A `~/.config/yazi/theme.toml` that picks it is written only where there is none.

### Apps left out of the launcher

Some packages bring entries that only repeat Voidline Settings or say nothing
on their own: About Xfce (from Thunar's library), Bulk Rename and Thunar's
preferences, Manage Printing and Print Settings, Volume Control, the tuned and
Timeshift windows, the two webcam test tools from v4l-utils and Avahi's
network browsers. The launcher, its search and "Open with" leave them out;
they stay installed and still start from a terminal. The list is
`hidden-apps.txt` in the shell's folder. Your own is
`~/.config/voidline/hidden-apps.txt`: one desktop id a line (the file name
in `/usr/share/applications`, with or without `.desktop`) hides an app, a
line like `-timeshift-gtk` shows one from Voidline's list again. Changes
show at once.

### System overview (fastfetch)

`config/fastfetch` gives fastfetch a short Voidline look after catnap: the labels sit in a rounded box with Nerd Font icons, the values beside it, in three groups: uptime, OS, terminal, shell and window manager; CPU, GPU and motherboard; the palette. The labels use the terminal colours, so they follow the Ghostty theme. `install.sh --setup` copies it to `~/.config/fastfetch` unless a config of your own is there. The Voidline `~/.zshrc` runs it when a terminal opens; `VOIDLINE_NO_FETCH=1` leaves it out.

## Bar, dock and colours

Use **Interface** for the clock and workspace zones, layout, spacing and order. The order and pair spacing apply when both share a zone. Style default uses the original position, including the Windows workspace visibility preference. On narrow screens, move long clocks and named workspaces into separate zones. The width of third-party tray icons and custom widgets is variable.

A custom bar tint or low opacity adds a contrasting background behind controls. The macOS-style dock has independent opacity and blur. Blur is a Wayland background-effect request. Its appearance depends on compositor support and any forced layer rules. A fully opaque surface hides the blur. Reset the tint and opacity with the reset button beside the bar colour. **Wallpaper & colours** offers accent presets, a hex preview and reset. Turn off wallpaper colours to use the manual accent.

The bell can sit on the left, right or in the centre. Tray menu-first mode exchanges left and right for items with a menu. Middle click remains the secondary action. Menu-only applications still open their menu.

## Wallpapers

**Wallpaper & colours** starts with the screen choice (**All screens** or one screen) and the wallpaper in use there, with its settings right below. Clicking a wallpaper in the **Library** applies it at once; one that cannot run here is not applied and says why. A screen with its own wallpaper can **follow all screens** again.

Settings of the wallpaper in use:

- **Fill** (fill, fit, stretch, centre, tile) and **Position**, for all screens or one screen on its own. Scenes offer fill, fit and stretch.
- **Sound** and **Volume** for videos and scenes. Wallpapers start silent. A video shown on several screens plays its sound from one of them.
- **Speed** for videos.
- **Settings of this wallpaper** for Wallpaper Engine scenes: the switches, sliders, choices, colours and texts its author made adjustable. Settings that only apply in a certain mode appear when that mode is on. **Restore this wallpaper's settings** goes back to the author's values.

Sound, volume, speed and scene settings are kept per wallpaper in `wallpaperSettings`, so switching back restores them. **Moving wallpapers** holds what applies to all of them: pause behind windows or on battery, frames per second, quiet while other apps play sound, and particles in scenes.

The **Wallpaper Engine** tab reads every Steam library listed in `libraryfolders.vdf`, other drives included, and lists workshop items plus the default and own projects, with search and filters by kind.

| Kind | How it runs |
|---|---|
| Video | Voidline plays it with Qt Multimedia (`qt6-multimedia`). |
| Scene | `rl-wallpaper-engine` (Voidline's own renderer, github.com/ShadowOkami4/rl-wallpaper-engine) draws it on the background layer, with the assets folder of the Wallpaper Engine app. Voidline's desktop (icons, widgets) stays on top. |
| Web | Not drawn: the screen keeps the preview picture, marked `RL-01`. |
| Application, preset, broken download | Cannot be used. Application wallpapers are Windows programs. |

**One renderer per scene.** All screens that show the same wallpaper are drawn by one process, which loads textures, shaders, videos, scripts and sound once and keeps only each screen's own buffers; the full-screen effects work on every screen. Only one sound plays per scene. The package installs it to `/usr/bin`, `install.sh` builds it into `~/.local/bin`; Voidline runs `rl-wallpaper-engine` from `PATH` (or `~/.local/bin`), unless `engineProgram` in `config.json` names another one.

**Changes reach the running scene.** The shell steers the renderer through its standard input, one command a line: `pause on|off` (gaming mode, battery, a covered screen: nothing is drawn and the scene's sounds go quiet, about a tenth of the work), `fps N`, `scaling SCREEN=fill|fit|stretch`, `volume 0-100`, and left clicks on the empty desktop (`button left down|up`). The scene's own settings go to a file the renderer watches (`$VOIDLINE_PROPS`, "name<TAB>value" lines); it builds the scene again in the same process, the old picture staying until the new one is ready. Only another scene, other screens, particles or sound on/off start a new renderer, beside the old one, which takes over once it draws, so the screen never goes blank. Wallpaper Engine's `config.json` is handed over too (`--we-config`), so settings chosen in Wallpaper Engine on Windows carry over; Voidline's win over them. Mouse effects work: the renderer asks Hyprland for the pointer itself.

While a new scene loads, the screen shows soft light in the theme's colours with the scene's preview as a card (whole, not blown up), a loading indicator and its name; the renderer says when every screen has drawn (`voidline: drawing`), and the scene shows then. It ends with the shell (`setpriv --pdeathsig`), also when the shell is killed or reloaded.

**What cannot be shown keeps its preview, with a code.** A small chip in the screen's lower left corner says why, the reason in words is on the Wallpaper page:

| Code | Meaning |
|---|---|
| RL-01 | Not a scene (web, video, application) |
| RL-02 | The scene's files are missing |
| RL-03 | scene.pkg is broken |
| RL-04 | Wallpaper Engine's assets folder is missing |
| RL-05 | No OpenGL 3.3 |
| RL-06 | No Wayland or no layer shell |
| RL-07 | The screen was not found |
| RL-09 | Something else; tried again |
| RL-20 | Stopped: less than 2 GB of RAM or 400 MB on the graphics card left (the renderer started last goes) |
| RL-21 | Crashed or ended by a signal; tried again |
| RL-22 | Failed three times |

Codes 1 to 7 are not tried again; another choice of wallpaper tries anew. The renderer's memory is looked at once a minute; if it ever takes 700 MB more than once settled, a fresh one takes over without a blank screen.

Glass widgets (frosted or liquid) cannot see the scene: another program draws it, beneath the shell's window. So the renderer draws their glass itself, beneath the cards, straight from the scene, every frame. The cards write where their glass is (place, corners, light, tint) to `$XDG_RUNTIME_DIR/voidline/engine/<screen>.glass`, which the renderer looks at each frame. The clock's glass digits need a small copy of the screen instead, which the renderer writes to `<screen>.ppm` in the same folder (640 pixels wide, ten times a second) while such a clock is on that screen. While the scene is paused, glass shows its preview picture.

A renderer starts only once everything that goes into its command is known (corrected assets, prepared scene, which library), so starting the shell runs one renderer instead of a first one that a second replaced a moment later.

Nothing in the Steam folders is changed. The cache copy is the only thing written. The scan runs when the page opens, when a scene is in use at start, or when **Look again** is pressed (`shell/wallpaper-engine.py`).

## Window actions

Assign shortcuts in **Shortcuts**. Both actions start unbound. Super+M and Super+D are possible choices if free in your compositor. The generator deduplicates managed bindings. Check any separately maintained compositor bindings yourself.

- `qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc call shell toggleMinimize` remembers one window globally. Both automatic and deliberate focus changes leave it armed, including across outputs. The next invocation restores that ID. A close or separate restore clears it. Niri prefers the original workspace, then its output. Hyprland restores to the current workspace. Separate minimize and restore actions remain available.
- Use `showDesktop` instead of `toggleMinimize` in the same command to visit an empty workspace on the focused output. Press again to return to the original focused window if still present, otherwise the original workspace if it still has an original window. No windows move. Pinned windows may remain visible. Leaving that workspace or changing output cancels the return. A shell reload clears both actions’ in-memory state.

## Screenshots of part of the screen

Shift + Print (or Super + Shift + A, or Quick Settings) freezes every screen first, with whatever is open: a panel, a menu, a notification stays in the picture. Then:

- **Hover** marks what lies under the pointer and names it, with its size in pixels: a panel of the shell (Quick settings, Launcher, Calendar, Tray menu, ...), the bar, the dock, a notification, or a window (its app and title). A **click** takes exactly that, which makes showing a problem with one panel quick.
- **Drag** takes an area; a click on nothing, **Enter** or **Whole screen** the screen. **Esc**, a right click or ✕ cancels.
- **Edit** opens the picture in swappy first (if installed). **Details** adds a strip below the picture: Voidline's version, what it shows, the screen, the time and the size; handy for feedback and bug reports. Both are remembered.

The picture goes to `~/Pictures/Screenshots`, named after what it shows (`Screenshot 2026-12-25 02-28-11 – Quick settings.png`), and to the clipboard. The shell's surfaces and windows are found through Hyprland (`shell/shot-regions.py`); on Niri only the shell's own panels and areas can be picked.

## Colour picker

Use the Quick Settings picker or the colour shortcut. Each output is captured once in memory before any overlay opens. The lens shows a 13 × 13 pixel area with a crosshair and hexadecimal value. Left click copies the pixel. Escape or right click cancels. The frozen view expires after two minutes or a monitor change. The magnifier needs grim, wl-clipboard, Python, PyGObject, pycairo and gtk4-layer-shell. A minimal installation can use slurp without the magnifier.

## Colour intensity

Wallpaper & colours has a slider from Subtle to Vivid (`colorIntensity` in
`config.json`, 0 to 1; 0.5 is the standard strength). It scales the saturation
of every role `Theme.tone()` makes: surfaces, containers, accents and the
colourful icon backgrounds, for wallpaper colours and for a chosen accent
alike. A grey palette stays grey at any intensity. Ink, error and
high-contrast colours do not depend on it, so text stays readable. The row
shows a card, an active tile, a selected row and a button live, and has a
button back to the standard. "Reset colours" resets it too.
