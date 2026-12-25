# Arch desktop setup and retest guide

This work was checked against cba7ea0. The evidence below distinguishes the owner's dual-boot desktop, the Discord tester's Niri session and a separate Arch laptop. The Windows checkout cannot report the desktop's Linux hardware state.

## From a TTY

1. Start with bootable Arch, working network and mirrors, adequate disk space for backups and a normal user with sudo. For Git use `sudo pacman -Syu --needed git`, then follow the README clone commands. A trusted release archive can also be extracted and run with Bash. Archives have no Git update channel.
2. Run `bash install.sh --dry-run both` (or replace both with niri or hyprland). Add --minimal or --gaming to compare plans. This uses the local sync databases and defaults. Missing or stale databases can make packages look unavailable. Review a full Arch upgrade before retrying. Never refresh the databases alone for a partial upgrade.
3. Run `bash install.sh --setup`. Select sessions and a preferred first login. Decline the full preset for individual choices. Ghostty and common shell dependencies are baseline packages. SDDM integration needs sudo. Check for existing display managers, conflicting autostarts, PulseAudio and alternative network managers. The wizard skips some conflicts. Existing providers may lack support in Voidline's own controls. Steam needs multilib. No automatic AUR builds, repository edits or GPU driver replacement. Check pacman's final transaction including system upgrades.
4. Review the plan before accepting. Back up custom configs separately. The wizard installs managed trees, including the shell and icons, and adds compositor includes. Relative includes outside the staged files may fail validation. Review those manually. Keep one Voidline autostart. Legacy --install-deps uses the old install path. Use --setup for new installs. Optional native integrations such as the Rust helper need separate build verification.
5. Check `systemctl get-default` and `systemctl is-enabled sddm` if selected. A text-mode default target still needs an explicit graphical login choice. SDDM retains an existing last session. Choose the expected session in the greeter. For manual startup use the installed session's Exec command from /usr/share/wayland-sessions. A fresh Niri config includes Mod+Ctrl+Return for Ghostty.
6. On first login check Settings, terminal, notifications, a portal file chooser and screen sharing, keyring unlock, output switching and Bluetooth. Verify the Material Symbols icons render. Test both sessions separately. The wizard enables services for a later boot and never reboots.

### Recovery and updates

- Package failure before user setup leaves no new user transaction. Resolve the specific mirror, conflict or disk error and rerun --setup. After an interrupted package upgrade check pacman's log and complete a consistent upgrade before continuing. Never assume a package transaction can be rolled back by Voidline.
- For configuration failure review the validator error and custom includes or conflicting binds. Use a TTY outside the session. `bash install.sh --rollback` undoes the newest managed user revision. `bash install.sh --uninstall` unwinds managed user revisions. Runtime settings, generated settings, staged artwork, service enablement and system packages remain. Legacy installations lack this journal.
- Under `${XDG_STATE_HOME:-$HOME/.local/state}/voidline/installer/runs` each entry records path, before (if present), after and the staging directory. If interrupted between moves inspect temp/old at the recorded location. Save later edits separately, compare with after, restore the expected content only after reviewing the diff, then retry rollback and merge your edits. History can contain private config backups. Keep it private.
- If login fails use a TTY. Inspect the SDDM journal and /etc/sddm.conf.d/voidline.conf. Restore the matching timestamped backup or move only the newly installed override aside. Restore the corresponding /usr/share/sddm/themes/voidline backup if present. Check /etc/sddm.conf for overrides. Undo only service changes you selected, without stopping an active session. Use the previous manager if applicable. Test the greeter separately with `sddm-greeter-qt6 --test-mode --theme /usr/share/sddm/themes/voidline`. See [SDDM](https://wiki.archlinux.org/title/SDDM).
- For a clean tracked Git clone use `git pull --ff-only && bash install.sh --refresh`. Check git status and git branch -vv first. Preserve local changes. Verify the remote before setting an upstream or leaving detached HEAD. For packages rebuild through the package manager. For archives or copies check published releases from About and refresh from trusted source. Offline or unknown status does not establish that the install is current.
- A root quickshell/shell.qml can mask named configs. Use `qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" ipc show` and the installed start.sh. Keep the root file. Check existing notification and Polkit providers. The generic authorization prompt was resolved by the tester after removing a competing autostart. Choose one agent in your own startup config and log in again. Keep the working agent until you can verify the alternative and cancel a harmless authentication request. No PAM policy changes. See [Quickshell](https://quickshell.org/docs/v0.3.2/guide/install-setup/).

### Boot boundary

The wizard stages optional artwork by default under installer/artwork.*. The explicit --plymouth command activates the splash on the supported linux-zen GRUB layout. It builds a separate initramfs candidate and adds the splash option only to normal linux-zen lines in the current GRUB menu. EFI files, signed kernels and other menu sections are outside that update. Detecting GRUB files does not establish the running loader, signing chain, encrypted boot flow or a usable fallback. GRUB theme activation is limited to the supported guest path below.

In a disposable QEMU/KVM guest with an existing GRUB menu, the wizard can also activate either theme after a separate choice. Plymouth activation supports the stock mkinitcpio linux image preset. The installer stores originals in /var/backups/voidline-boot.* and compares boot entries and their targets before publishing the candidate GRUB menu. Record the backup path before reboot. From rescue media, restore the saved files to their original paths if the guest cannot boot.

The December 2026 Arch ISO test provisioned a minimal BIOS guest on a dedicated virtual disk, then ran the full preset for Hyprland and Niri with SDDM and both boot themes. The reboot reached the themed GRUB menu and SDDM. The installer-selected Plymouth theme was present in the rebuilt initramfs and its boot service started. A separate capture run put the guest VGA console first for display, suppressed boot messages and ignored the serial console for Plymouth, which showed the animated splash between GRUB and SDDM. Secure Boot, encrypted startup and physical hardware remain outside this result.

For a disposable clone, preserve known-good boot media, images, boot entries, command lines, theme and generator inputs. Verify recovery first. With mkinitcpio review all drop-ins, place plymouth after udev or systemd and before the relevant unlock hook, select the installed theme and add splash to a separate test entry while retaining all existing parameters. Build a separate test image with the correct preset and signing workflow. For dracut or unified images follow the distribution's matching build path. Test visible password entry, failed unlock, Escape, fallback image and normal shutdown. The splash-wait override is omitted to avoid blocking login. See [Arch Plymouth](https://wiki.archlinux.org/title/Plymouth).

For confirmed GRUB in a VM copy the complete grub/voidline directory to a GRUB-readable location. Set GRUB_THEME to the absolute theme.txt path in the clone's defaults. Generate a candidate config separately, run grub-script-check and compare every entry and kernel option before testing. Verify the plain menu without artwork. Restore the original inputs and images on failure. Never replace the loader or change EFI boot order for a theme. See the [theme format](https://www.gnu.org/software/grub/manual/grub/html_node/Theme-file-format.html) and [QEMU preview](../grub/preview.png).

## Owner's hardware retest

Run `bash installer/diagnose.sh` inside the affected Arch session after a cold start and again after restarting from Windows. Review the aggregate output before sharing. Missing tools or denied journal access mean unknown. Avoid sending raw device addresses, titles, keys or logs.

- Bluetooth — compare kernel and BlueZ controller counts, D-Bus, service state and rfkill. Zero kernel devices points to enumeration, firmware or power. Kernel only points toward BlueZ. Hard block requires hardware action. With multiple radios compare the default adapter locally. Test power, scan, pair, connect, disconnect and reconnect separately, including late plug-in. Record the first failing step.
- Soundbar — identify the cable or radio first. Compare ALSA playback devices where applicable, card profiles and ports in pavucontrol, PipeWire sinks and Settings. HDMI/DP may require a connected display and active profile. Analog or optical may share a card. Bluetooth needs a connected audio profile. Select the route, play familiar audio at low volume and confirm the physical speaker, then reconnect and log in again. A visible default sink alone proves no playback.
- Tablet — save the profile. Compare one driver at a time with the same Krita pressure brush and tablet tester. Check pressure axis changes in local libinput events and in Krita. Absolute pointer output can lose pen pressure. Try native pen input or OTD Artist where available. If pressure reaches Krita but position is wrong, compare saved area, aspect ratio and compositor mapping. Avoid applying two output transforms. Test four corners and centre, neighbouring screens, negative offsets, rotation, mixed scales, reordering and reconnect. Verify custom buttons and selected screen survive login. See [OTD Linux](https://opentabletdriver.net/Wiki/FAQ/Linux).
- Displays — record layout before dragging. Test mode timeout and explicit revert separately from layout changes. Check primary selection where available, panels, popups and widgets after unplug and replug. The laptop had one 2560×1600 output at 1.25, no tablet, active OTD with Artist available, one BlueZ controller, three ALSA cards and one PipeWire sink. These observations cannot diagnose the owner's PC.

## Niri tester and shared regression checks

1. Compare workspace IDs per output with `niri msg -j workspaces`. Start empty, open one then several windows, rename, reorder, minimise and restore. Include the real empty workspace and exclude the internal stash. Test focus from another output. Set maximum scrolling to 33%, change an unrelated option, reload and reset. Verify the user's direct directive survives. This limits viewport movement, not pointer speed. Check [Niri input](https://niri-wm.github.io/niri/Configuration%3A-Input.html).
2. On each compositor switch through Voidline, Windows and macOS. Compare taskbar, Dock separator and Super+Tab during Steam launch, library, chat, dialogs, minimise, tray close, reopen and exit. Locally compare IDs, app identity, mapped flags and geometry with hyprctl -j clients -a or niri msg -j windows. Omit titles. Keep the switcher open while windows disappear. Test search, drag, keyboard selection, last window closing, duplicate IDs and a real minimised window. Missing mapping data stays eligible.
3. Try one wheel notch, six quick notches, Shift+wheel over wallpapers, scrollbar drag, keyboard, touchpad inertia and natural scrolling. Check that the parent stays still during horizontal input. Repeat at fractional scale. See [Qt scroll gesture filtering](https://doc.qt.io/qt-6/qml-qtquick-mousearea.html#scrollGestureEnabled-prop).
4. Test button hover and snap, muted and full sliders, Delete on a disposable capture, tray buttons, bell placement, Wi-Fi unplug and disable, and accent reset. Capture the bar externally while a normal window retains focus. Rapidly switch clock backgrounds. Compare blur on/off with identical panel bounds and pointer clicks. Record exact options and output scale.
5. Bind the optional toggle once to a free key. The next invocation targets the parked window even after focus changes. Close it and retry. Show Desktop visits an empty workspace on the focused output and returns by ID when possible. Check pinned windows and intervening workspace changes. It does not mass-minimise windows. Confirm existing bindings and prior minimised windows survive.

## Coverage and parity

| Area | Hyprland | Niri | Verification and limits |
|---|---|---|---|
| Startup and IPC | Explicit Quickshell path | Same | Root and named shells coexisted under an XDG path containing spaces. Restarting at scale 1.25 and stopping Voidline left the other IPC target alive. |
| Bar and desktop | Three styles, widgets and wallpapers | Same controls, including window buttons | Windows style has a separate workspace visibility switch. Physical bar placement still needs visual review. |
| Workspaces and tracking | Configurable minimum dot count | Per-output IPC list, native names and a real trailing empty workspace | Nested Niri 26.04 matched IDs, occupancy, order and active state. A two-output fixture checked filtering. The reserved workspace named minimized remains reachable in Niri. |
| Window actions | Special workspace for minimize, Hyprland layout dispatchers | Named stash, floating snap and maximize to edges | Nested test exercised focus, floating, return to tiling, park, restore and close. Maximize and exclusive fullscreen are distinct. A live test moved a disposable window from DP-3 to the stash on HDMI-A-1 and restored it to its original workspace on DP-3. Origins are held in memory until shell reload. Exact snap geometry and fullscreen remain unverified. |
| Focus ring | One to three stops | Solid or two endpoints per gradient | Generated KDL validated. A shared three-stop palette retains its middle stop for Hyprland. Niri has no minimum workspace count control. |
| Focus follows pointer | Native Hyprland settings | Optional 0–100% maximum viewport movement | Disable the override to defer to the direct config.kdl directive. A directive hidden in a separate include may escape detection. Unmanaged mode omits the generated focus rule. |
| Launcher, tray, notifications and clipboard | Shared QML | Shared QML | Check tray providers, notification ownership and clipboard history in a full login. |
| Lock and authentication | Session lock and Polkit | Same | The lock uses PAM. Voidline attempts Polkit registration after its startup delay and logs a warning if unregistered. No competing agent is stopped. |
| Shortcuts | Lua | KDL | Both generated configs validated. Super tap and Hyprland gesture bindings remain Hyprland-specific. |
| Screenshots, recording and portals | Hyprland portal | GNOME portal | Capture tools have separate dependencies. Niri selected a window and created a PipeWire node. The local GStreamer test could not negotiate frames. End-to-end sharing remains unverified. |
| Displays | Hyprland monitor controls | Niri outputs, HDR unavailable | Physical hotplug, mixed scale and rollback remain unverified. |

### Checking the Discord reports

Run `bash tests/quickshell.sh`, `bash tests/generated.sh`, `dbus-run-session -- bash tests/nested-niri.sh` and `bash tests/update.sh`. The workspace probe loads the actual bar component in an isolated shell. It compares its model with Niri IPC and exercises backend actions. It does not inspect rendered pixels.

If package authorization looks different, distinguish a terminal sudo prompt from a graphical Polkit request. Check the Voidline log with `qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" log` and inspect session autostarts. A registration failure can also indicate a session problem. Keep the existing working agent until you choose a single provider, then log out and back in. Leave PAM and policy files unchanged.

Settings → About checks the source recorded by the installer. A Git branch comparison and an installed package comparison each answer a different question from whether a release has been published. Use **Check published releases** for the release list. If the branch has no upstream, inspect `git branch -vv` and `git remote -v` before selecting one. The updater does not choose a remote, discard edits or replace local commits.

Run the scripts under tests with Bash on a disposable Arch account. desktop uses Qt Test, transaction mocks privilege and package operations, installer uses isolated homes, boot simulates loader indicators and capture mocks filesystem failures. quickshell, generated and nested-niri need a working Wayland environment and isolated D-Bus session. grub needs BIOS GRUB modules, xorriso, QEMU and ImageMagick. No test establishes a complete fresh TTY install.

| Issue | Evidence | Change | Affected files | Verification | Outstanding risk |
|---|---|---|---|---|---|
| Phantom tasks | Laptop report of four unmapped Steam records, live shell model unknown | Event-driven mapping lookup and ID reconciliation | compositor/Tasks.js, HyprlandBackend, Compositor, Switcher | Qt fixture | Steam lifecycle, label matching, drag and timing |
| Pen and displays | Code confirmed competing area writes | Preserve profile and output identity, report mode errors | Tablet, TabletPage, WmConfig | CLI modes and config tests | Pressure and layout unverified |
| Radio and sound | Owner report only | Controller errors and route guidance | Bt, BluetoothPage, SoundPage | Laptop diagnostics | Actual failed stage and playback unknown |
| Wheel | Both users, measured 72 to 108 logical pixels at baseline | Mouse handler, scrollbars, horizontal wallpaper input | SettingsWheel, SettingsWindow, ColoursPage | Qt at 0.75, 1, 1.5 | Physical devices and other nested lists |
| Setup | Separate theme flags and binary-based dependencies | Wizard, backups and session plan | install.sh, installer, PKGBUILD | Simulated failure, retry, rerun, undo | Actual package transaction and greeter |
| Boot | Missing themes | Artwork staging and new GRUB assets | grub, installer/desktop.sh | BIOS VM at 800×600, 1280×800, 1920×1080 plus plain fallback | Long labels truncate, simulated entries halt, UEFI and unlock untested |
| Shell discovery | Tester confirmed root conflict | Explicit paths through startup and IPC | start.sh, Keybinds, helper, portal | Side-by-side configs, offline Rust checks | Session autostarts and competing agents |
| Workspaces and focus | Niri report and output filter | Per-output IDs, native threshold | NiriBackend, Workspaces, WmPage, WmConfig | Nested bar model, two-output fixture and validators | Rendered bars on multiple displays and indirect config includes |
| Updates and auth | Agent conflict resolved externally, missing upstream reported | Respect agent, release link and Git guards | AboutPage, update-check.sh, update.sh, AuthDialog | Local remote, missing upstream, offline, archive and package fixtures | Live provider order and package upgrades |
| Controls and style | Hidden group confirmed, alignment and slider reported | Shared toggles, icon layout, tint, tones, opacity, bell and tray | InterfacePage, WindowButtons, ExpSlider, SegItem, Tray, BarWidgets | Component loading and nested snap actions | Contrast, exact positioning and blur across styles |
| Capture | Delete report, notification lacked action | Capture identity checks and magnifier when available | Capture.qml | Mocked failure paths | Real notifications, crosshair and mixed DPI |
| Clock and blur | Report only | No speculative geometry changes | Existing widget and Bar.qml | Static review | Need exact transition and compositor blur reproduction |
| Network and app theme | Enhancement | Hardware-aware Wi-Fi and GTK ownership guard | Network, QuickSettings, Appearance | Component checks | Hotplug, manual GTK edits and Qt restoration |
| Shortcuts | Enhancement | Optional toggle and reversible workspace visit | Compositor, shell.qml, Keybinds | Generated bindings | Deliberate focus changes, pinned windows and multi-output restore |

## Lock screen widgets

Settings → Lock screen. The clock (large, medium, small, hidden) and the
same widget cards as the desktop, in four zones around the password field:
top, left, right and bottom. Pick a card in the miniature to change its
variant, glass look, corners and so on, move it within its zone or to another
zone, or remove it. "Preview the lock screen" shows the real thing in an
ordinary window; nothing is locked and nothing typed goes anywhere.

Stored with the other widgets in `~/.config/voidline/.widgets.json`:
`lock` (cards with `id`, `kind`, `zone`, `options`), `lockSet` (false = the
default, a media card that hides when nothing plays), `lockClock`,
`lockStatus`. Beside the field there is room only on screens at least 1200
logical pixels wide; on narrower ones the side zones move to the bottom, and a
zone whose cards do not fit shrinks.

Only kinds that show nothing private are offered: clock, weather, media,
battery, system load, sound, calendar (month), timer, power mode and
storage. The agenda and the phone widget are left out on purpose, and so is
recording (it has a button that starts something). Cards are only drawn;
they never see the password, and PAM still does the check.

Looks to start from (Classic, Minimal, Dashboard, Side) set the clock, the
position of the clock and field (middle, left or right: `lockLayout`) and the
cards in one go. A picked card is edited with the same option list as desktop
and bar widgets (`settings/WidgetOptionList.qml`), including colours and size.
