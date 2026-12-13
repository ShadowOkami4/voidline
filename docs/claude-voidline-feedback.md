# Claude Code task — Voidline V4 daily desktop, Niri parity and full Arch installer

Work in the current Voidline repository. I want to use Voidline as my daily desktop on my main Windows/Linux dual-boot PC. During the past month I concentrated on Hyprland and mostly tested on a laptop with a touchpad. A Niri user tested an existing Linux setup and I independently ran into problems on desktop hardware. Treat both as first-class test cases. My desktop compositor, soundbar connection, tablet model and precise monitor layout are unconfirmed. Keep my reports separate from the Niri user's.

Your assignment is to investigate, implement, test and document fixes and enhancements. Start with a short evidence-based plan and continue into implementation. Work in reviewable stages. Keep a checklist covering every item below. If a hardware test is blocked, continue with the other work and leave a precise verification step. Preserve unrelated work. Do not commit, push or modify the live boot setup as part of development.

## Ground rules

- Inspect the current checkout, project instructions, README, changelog, packaging, installer and recent changes first. The code pointers below come from a static review of 0.4.0 at db680b9. Recheck them against HEAD.
- Many of these features ALREADY EXIST. A visible control can still be broken. Trace UI → persisted state → shared service → compositor or system configuration → actual runtime result → UI feedback. Check reloads and restarts. Repair the existing path. Avoid duplicate pages, drivers, services and competing configuration writers.
- For each item record whether it is reproduced, confirmed by code, reported only, already resolved, an enhancement or a platform limitation. Separate shared bugs from compositor-specific behavior. Verify current upstream documentation for version-sensitive APIs, CLI flags and Arch package choices.
- The machine hosting this checkout may be booted into Windows. Windows and WSL cannot establish what the installed Arch Wayland session sees. Use read-only diagnostics in the actual affected Linux session when available. Otherwise provide a small opt-in diagnostic script or command list with redacted output, expected observations and how each result changes the diagnosis. Never collect passwords, pairing keys or unrelated personal data.
- Keep shared Quickshell/QML components, Material 3 Expressive styling, translations, saved settings and event-driven updates. Preserve all three live-switchable styles (Voidline, Windows, macOS). Keep working defaults and existing shortcuts unless the requested behavior requires a change.

## 1. Daily-use blockers on my desktop

### Drawing tablet and multiple monitors

There is already a dedicated drawing tablet settings page. My pen input behaves incorrectly across my multi-monitor setup. Switching to Absolute mode fixes the input problem but I lose pressure sensitivity. A workaround that loses pressure does not satisfy this task.

- Read shell/settings/TabletPage.qml, shell/services/Tablet.qml, shell/services/WmConfig.qml and shell/settings/DisplayPage.qml together. Tablet.qml integrates OpenTabletDriver (OTD), discovers modes including Artist, and intends the compositor to own screen mapping. WmConfig writes Config.tabletScreen through Hyprland tablet output and Niri map-to-output. Verify what actually reaches each compositor.
- Compare native tablet input, OTD Artist and Absolute modes where available. Determine whether each presents a pen or pointer and where pressure disappears. Compare device events with a pressure-sensitive application such as Krita. Check driver ownership, duplicate devices, daemon state, mode persistence, aspect ratio, offsets and double mapping. Do not automatically blacklist drivers or force OTD.
- Target accurate pen position AND variable pressure on the selected monitor when supported. Check corners and center, adjacent screens, negative offsets, mixed scale, rotation, monitor reordering, reconnect and login. Verify selected output identity survives changes. If a mode cannot carry pressure, explain that in the existing page and offer a verified pressure-capable path. Preserve custom areas and buttons.
- Independently audit display layout, apply/revert behavior, primary display selection where supported, panels, popups and widgets per output. The general multi-monitor difficulty is a report with limited detail. Document any additional problems separately.

### Bluetooth

Bluetooth worked on the laptop and fails on my desktop. Determine whether failure occurs at discovery, power, scan, pairing, connection or reconnection.

- Start with shell/services/Bt.qml and shell/settings/BluetoothPage.qml plus the quick tile and menu. Bt.qml uses Bluetooth.defaultAdapter and already handles soft blocking on power-up.
- Compare controller enumeration, firmware/kernel messages, BlueZ service and D-Bus state, rfkill, multiple adapters and Quickshell's view. Check service startup after a fresh install and recovery after an adapter appears late.
- Distinguish missing hardware, unavailable service, hard block, disabled adapter and operation failure. Show actionable errors and clear stuck switching states. Test a cold boot and reboot from Windows before attributing anything to dual boot.

### Soundbar missing

The connected soundbar was not recognized. Do not assume Bluetooth, USB, analog, HDMI, DisplayPort or optical.

- Inspect shell/settings/SoundPage.qml and shell/services/Audio.qml. The page already lists non-stream PipeWire sinks. The shared service tracks the default sink. Check the full path from hardware through ALSA where applicable, profiles, ports, PipeWire/WirePlumber and the UI.
- Compare system device/profile/route information with the filtered node list. Some connections may appear as a port on an existing card. Check output switching, meaningful labels, hotplug and persistence. Diagnose Bluetooth audio separately if applicable.
- Verify actual playback through the chosen output. Make failures actionable when the system has no usable route. Do not reset the user's audio configuration.

### Settings scrolling — independently reported twice

A real mouse wheel is WAY too slow in Settings. The Niri tester also described excessive damping. Treat this as a high-priority shared usability bug.

- Start with both Flickables in shell/settings/SettingsWindow.qml and nested lists such as shell/settings/ColoursPage.qml. Measure content displacement per wheel notch and response to fast repeated scrolling. Check Qt wheel handling, UI scale and nested event acceptance before adding handlers.
- Make conventional wheels responsive and predictable. Preserve precise touchpad pixel input, momentum, high-resolution wheels and natural scrolling. Avoid duplicate handling, arbitrary global multipliers and extra smoothing. Compare before and after at multiple UI scales.
- Add visible, draggable scrollbars for overflowing pages. Support Shift+wheel and native horizontal scrolling in the wallpaper picker and other horizontal lists. Prevent simultaneous parent scrolling. Test keyboard navigation and nested lists.

## 2. Redesign install.sh into a complete Arch desktop installer

Goal: from a bootable minimal Arch installation with network access, package management and a normal user with an available privilege mechanism, one documented installer entry point should produce a usable graphical Voidline desktop. Include a bootstrap path for a machine without Git or a graphical terminal. OS installation, disk partitioning and bootloader replacement are outside scope.

Current code already has --install-deps, --sddm, --plymouth and --uninstall. The two theme branches are separate, expect installed tools and exit independently. The normal route left both themes absent on my PC. The portal choices currently depend on compositor binaries already being present. Reuse the theme assets and working logic. Redesign the flow instead of chaining flags.

### Required interactive flow

1. **Inspect first**, without changing the machine. Detect Arch, permissions, network, available packages, installed compositors, existing configs, active services, display manager, graphics hardware, audio, Bluetooth, network management, existing Voidline installation and install source. Detect bootloader, firmware mode, dual-boot indicators, initramfs tooling, encrypted boot and Secure Boot constraints. Represent uncertain results explicitly.
2. **Ask which compositor to use** — Hyprland, Niri or both, with a preferred login session when applicable. Base dependencies and portal selection on that choice even when neither is installed. Preserve existing compositor configs and distinguish fresh, merge, repair and update scenarios.
3. **Ask about the intended desktop** — offer a recommended full desktop preset and a customizable path. Include login manager and themes, boot splash, optional GRUB theme, networking, Bluetooth, sound, tablet support, fonts, terminal, file manager, browser, clipboard, screenshots/recording, portals, notifications, authentication, keyring, power management, printing and optional applications. Reuse existing providers when compatible. Explain dependencies in plain language.
4. **Ask about gaming** — offer selectable Steam, controller support, appropriate GPU/Vulkan and 32-bit dependencies, GameMode, MangoHud, Wine and game launchers where available. Explain optional repositories, third-party packages and size implications. Avoid blanket driver changes, automatic AUR execution or forced repository changes.
5. **Preview the plan** — list existing, new, changed, skipped and unsupported components, downloads, service changes, config edits, backups, conflicts and reboot requirements. Provide a dry run and explicit confirmation before applying. Make login, boot and repository changes individually visible and selectable.
6. **Apply in stages** — install verified packages, configure the selected sessions, set up required services and user files, install shell assets, then apply selected login and boot integration. Run user operations as the target user and elevate only specific system steps. Avoid partial upgrades. Handle failures, retries and interrupted installs without duplicate entries or false success.
7. **Validate and summarize** — verify session files, executable paths, config syntax, service enablement, portal choice, fonts, shell discovery and theme activation. Distinguish checks possible in a TTY from first-login tests. Report exact recovery steps for failed stages. Never reboot automatically.

### Login and boot experience

- **SDDM** — integrate the existing sddm/voidline theme, install its dependencies, validate the greeter and both selected sessions, and enable the chosen display manager for next boot. Detect competing managers and avoid terminating a running session.
- **Plymouth** — integrate plymouth/voidline and review splash-wait. Address package installation, hook placement, kernel options and image regeneration for supported configurations. Check encrypted disk prompts and fallback boot. Explain manual steps for unsupported setups.
- **GRUB** — design and create a new original Voidline GRUB theme matching the existing SDDM and Plymouth visuals. Include real assets, readable typography, clear selection, timeout and keyboard hints. Test long labels, Windows Boot Manager, recovery entries, multiple resolutions and a fallback. Provide a preview. Offer activation only on verified compatible GRUB installations.
- Protect my Windows/Linux dual boot. Never repartition, format, replace a bootloader, change firmware boot order, overwrite Windows EFI files, remove entries or blindly regenerate boot files. Preserve custom kernel parameters and existing boot choices. Stage and validate changes, back up affected files and provide a tested recovery path. Skip unsafe or ambiguous activation with a specific explanation. Use disposable VMs or fixtures for boot testing, never my live machine.
- Keep existing flags and package workflows compatible. Audit shell/update.sh, packaging and README callers so routine updates never reopen the full wizard or reapply boot changes. Separate interactive setup from reusable actions. Track installer-owned changes, support reruns, repair and selective rollback/uninstall. Preserve later user edits and unrelated packages. Provide a noninteractive test path.

## 3. Niri and shared compatibility findings from Discord

### Quickshell startup and coexistence

Installation appeared successful but shell/start.sh ended with qs -c voidline and Quickshell could not find the installed subdirectory. The tester confirmed an existing root-level ~/.config/quickshell/shell.qml triggered the issue in their setup.

Verify explicit path launch and matching IPC targeting for the supported Quickshell version. Respect XDG_CONFIG_HOME. Audit startup, instance detection, shutdown, reload, scale restart, updates, generated binds and desktop entries. Preserve startup locking and session environment handling. Test root-level and named configs side by side. Never stop another shell or move the user's root configuration.

### Settings parity

shell/settings/InterfacePage.qml gates the entire Bar SegGroup on Hyprland, including Window buttons. Inspect each child independently. Expose shared controls on Niri and restrict only unsupported actions. Verify the buttons actually work, including any snap-related actions. Investigate the desktop ring customization the tester saw only on Hyprland.

Compare settings and backend capabilities across both compositors, especially work from the last month. Audit desktop widgets, wallpapers, window tracking, focus, fullscreen, floating, minimize/restore, launcher, tray, notifications, clipboard, screenshots, recording, lock, shortcuts, display settings and portals. Produce a concise parity table including hidden, incomplete and unsupported features.

### Dynamic workspaces

The tester saw one indicator with one occupied workspace even though Niri reported an additional empty workspace. shell/compositor/NiriBackend.qml already maps raw workspaces after filtering by output and stash. shell/bar/Workspaces.qml consumes Compositor.workspaces. Trace IPC snapshots, event updates, shared model, output selection, style-specific rendering and stash creation before changing filters.

Compare displayed IDs and counts against Niri per output with zero, one and several occupied workspaces. Include the real trailing empty workspace, exclude only internal workspaces, and test naming, reordering, switching, minimization and restore. Avoid synthesizing an extra workspace or assuming a display index is a stable ID.

### Focus follows pointer

The tester previously used this Niri setting:

    focus-follows-mouse max-scroll-amount="33%"

Voidline felt too sensitive. shell/services/WmConfig.qml currently emits the bare directive in the managed path. Expose the native maximum scroll amount with correct semantics, validation, reset and persistence. Preserve existing values, including the example above, when unrelated options change. Test both managed and user-owned configurations.

### Authentication and updates

- The tester saw a generic authentication dialog during a package operation. Voidline's custom prompt worked after resolving an existing Polkit agent conflict. Inspect registration and startup ordering, distinguish Polkit from PAM, respect the other agent and document recovery. Never kill other agents, weaken policy or build a second password collector.
- The updater reported that the folder followed no remote branch. Inspect source discovery and shell/update.sh. Handle tracked clones, missing upstream, detached HEAD, archives, copied installs and packages. Separate release availability from ability to update automatically. Explain offline or unknown states. Preserve local changes. Provide a discoverable release-check path without relying on a Discord ping.

## 4. UI defects to reproduce and fix

- Window control icons appeared off-center and disappeared when starting a screenshot. Check glyph metrics, padding, hover states, bar sizes and fractional scale. Use an external capture method if needed.
- At zero or mute, Control Center sliders lost their identifying icons. Audio.qml already supplies volume_off. Trace shell/widgets/ExpSlider.qml and the caller for clipping or contrast. Keep icons readable at zero, intermediate and maximum values.
- Screenshot Delete reportedly failed once. Trace shell/services/Capture.qml through preview and notification actions. Test a disposable screenshot with spaces in the filename, missing files and permission errors. Only remove the intended capture and report the true result.
- Rapidly changing clock widget options produced an apparent overlapping or stale background. Check transitions, loaders, clipping, cached effects and blur. Exact triggering options remain unknown.
- The tester observed an artifact near a panel edge that disappeared with Niri blur off. Compare surface size, reserved exclusive zone, visible geometry, input and blur regions with blur on/off. A larger transparent window may be intentional. Fix demonstrated artifacts while preserving shadows, click-through and usable space. Avoid globally disabling blur.

## 5. Requested enhancements

Use existing settings and component patterns. Implement compatible improvements after blockers. For ambiguous behavior keep it optional and explain tradeoffs. If a feature cannot be completed, document the specific constraint and remaining work.

- Make an entire simple toggle row clickable exactly once. Preserve keyboard access, disabled states and independent secondary buttons.
- Offer bar background color, opacity through fully opaque, theme defaults and supported blur. Improve workspace and clock appearance, position, ordering, visibility and spacing. Add optional window-control colors alongside the existing visibility setting.
- Offer more palette choices, manual color input, preview and reset. Add independent dock opacity and supported blur controls. Maintain contrast across wallpapers.
- Offer left-click tray menu behavior with access to app activation and secondary actions. Preserve application-specific behavior and Windows-style defaults. Add an optional prominent notification bell with configurable placement, including the center.
- Hide Wi-Fi-specific controls when no adapter exists. Keep them recoverable when merely disabled. Handle hotplug and unavailable services without hiding wired settings.
- Let users opt out of external app theming, particularly Nautilus. Audit shell/settings/AppsLookPage.qml and existing GTK/Qt theme writers. Restore only changes Voidline owns.
- Add one configurable minimize/restore toggle action through IPC and shortcuts. Super+M is a suggestion. The second press should restore the intended window even if automatic focus moved to another window. Define behavior for deliberate focus changes, closed windows and multiple outputs. Preserve separate minimize and restore actions and avoid duplicate binds.
- Evaluate and implement a separate reversible Show Desktop action where feasible. Super+D is a suggestion. Restore only windows hidden by that action, preserving prior minimized state, output, workspace, layout and focus as far as supported. Document scope and limitations.
- Improve the existing color picker with a magnified pointer preview, precise crosshair, live color value, click to copy and Escape to cancel. Test mixed-scale monitors and avoid sampling the overlay itself.

## 6. Verification and handoff

- Add focused regression tests or reproducible fixtures for the repaired code. Run available shell syntax checks, ShellCheck, QML checks, generated-config validation and installer simulations. Distinguish missing tooling from failures.
- Exercise fresh Arch TTY installs for Hyprland, Niri and both, existing customized setups, separate root Quickshell config, competing agents, reruns, interrupted installs, rollback and uninstall. Include a non-GRUB system and a simulated dual-boot GRUB setup. Verify the second run does not duplicate or unexpectedly change anything.
- For runtime checks cover both compositors, all three styles, mouse and touchpad, single and mixed-scale multiple monitors, blur on/off, cold login and hotplug. Record what was actually tested. Include quick retest steps for me and the Niri tester.
- Update README, installation, recovery and troubleshooting docs, translations and changelog as appropriate. Finish with a table of issue, evidence, change, affected files, verification and outstanding risk. Call out any boot or hardware change still requiring a real Linux session. Do not describe a static check as a successful desktop test.

## 7. Desktop regression — phantom tasks in Windows, macOS and Super+Tab (high priority)

During my desktop test, opening Steam showed entries such as Steam WebHelper without a corresponding usable window. Check the Windows taskbar, macOS Dock and Super+Tab together. The affected compositor is unconfirmed.

- shell/bar/Bar.qml and shell/bar/Dock.qml reuse shell/bar/TaskList.qml, whose Repeater takes Compositor.windows directly. Dock.qml also checks the raw count for its separator. shell/panels/Switcher.qml snapshots the same model on opening. These are compositor window records, not an OS process list.
- Compare HyprlandBackend.qml and NiriBackend.qml records against the actual visible Steam windows during startup, library, chat, minimize, close-to-tray, reopen and exit. Distinguish a hidden helper surface, a temporary startup window, stale record, duplicate entry and a real window with the wrong label/icon. Check app identity lookup and handle matching. Avoid logging private window titles by default.
- Repair the source of the mismatch. Where filtering is needed, expose a shared task-window model for all three views and the Dock separator. Keep raw compositor state available to other consumers. Use verified compositor metadata. Never blacklist Steam WebHelper by process name or discard windows solely for missing titles, missing preview handles or being off-workspace. Keep genuine Steam dialogs, other apps, multiple windows and Voidline-minimized tasks usable.
- Ensure disappearing windows leave the switcher while it is open. Preserve selection by stable ID, search, ordering, drag and keyboard actions. Each ID must occur at most once, even if both focused and minimized. Verify zero-window behavior and no actions against stale records.
- Add model regression tests and retest on both compositors. Pass when all three views agree on usable windows, closing Steam to tray leaves no phantom task, and restoring genuine minimized windows still works.

### Live Hyprland evidence from the laptop

While the bug was visible, the normal client list contained only Steam (2016x1207) and Quickshell (1080x760). The full list (hyprctl -j clients -a) contained 26 records, including two Steamwebhelper and two additional Steam records, all four unmapped at 0x0 with hidden=false. TaskList.qml and Switcher.qml hashes matched the checkout. A separate fresh Quickshell probe printed no window rows, so the existing shell's internal model remains unverified. Trace mapped-to-unmapped transitions and stale records in the running backend. Check whether lastIpcObject updates on unmap before relying on mapped. A hidden-only test would miss these records. Preserve minimized windows and mapped Steam dialogs.
