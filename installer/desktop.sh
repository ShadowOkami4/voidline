#!/usr/bin/env bash
# Sourced only by install.sh as a regular user.
# In a terminal the setup runs in its own screens (installer/tui.sh); without
# one, or with VOIDLINE_PLAIN=1, it asks line by line.
export LC_ALL=C
action=$1
shift
data=${XDG_DATA_HOME:-$HOME/.local/share}
voidline_version=$(cat "$here/VERSION" 2>/dev/null || :)
# shellcheck source=installer/user.sh
source "$here/installer/user.sh"
case $action in
    --help)
        cat <<'HELP'
./install.sh --setup                 inspect, choose and confirm
./install.sh --dry-run [hyprland|niri|both] [--minimal] [--gaming]
./install.sh --refresh               update user files only
./install.sh --rollback              revert latest user file transaction
./install.sh --uninstall             revert managed user files, keep system packages
VOIDLINE_PLAIN=1 ./install.sh --setup  ask line by line instead of the screens
Legacy options: --install-deps, --sddm, --plymouth (linux-zen GRUB activation)
HELP
        return ;;
    --rollback|--uninstall) rollback; return ;;
esac
select_sessions() {
    case $choice in
        both) sessions=(hyprland niri) ;;
        hyprland|niri) sessions=("$choice") ;;
        *) die "Expected hyprland, niri or both" ;;
    esac
}
if [[ $action == --refresh ]]; then
    read -r choice < "$state/session"
    select_sessions
    apply_user
    if [[ -n ${WAYLAND_DISPLAY:-} ]] && qs -p "$shell_dir" ipc show >/dev/null 2>&1; then
        setsid sh "$shell_dir/start.sh" </dev/null >/dev/null 2>&1 &
    fi
    return
fi
dry=no; preset=full; gaming=no
if [[ $action == --dry-run ]]; then dry=yes; fi
choice=
for opt in "$@"; do
    case $opt in
        hyprland|niri|both) choice=$opt ;;
        --minimal) preset=minimal ;;
        --gaming) gaming=yes ;;
        *) die "Unknown setup option $opt" ;;
    esac
done
# Detection uses the current pacman databases only. Never sync during preview.
if [[ ! -r /etc/arch-release ]] || ! command -v pacman >/dev/null; then die "An Arch installation with pacman is required."; fi
priv=none
priv_status=unavailable
if command -v sudo >/dev/null; then priv=sudo
elif command -v doas >/dev/null; then priv=doas; fi
if [[ $priv != none ]]; then priv_status="authorization checked at apply"; fi
ui=plain
if [[ $dry == no && -t 0 && -t 1 && ${TERM:-dumb} != dumb && -z ${VOIDLINE_PLAIN:-} && $priv == sudo ]]; then ui=tui; fi
manager=$(basename "$(readlink /etc/systemd/system/display-manager.service || echo unknown)")
for service in gdm lightdm sddm greetd ly; do
    if systemctl is-active --quiet "$service.service" 2>/dev/null; then manager=$service.service; break; fi
done
firmware=unknown; boot=unknown; windows=unknown; secure=unknown; crypto=unknown
[[ -d /sys/firmware/efi ]] && firmware=UEFI
[[ -s /boot/grub/grub.cfg ]] && boot="GRUB files present (active loader unverified)"
[[ -d /boot/loader/entries ]] && boot="loader entries present (active loader unverified)"
if [[ -d /boot/efi/EFI/Microsoft || -d /efi/EFI/Microsoft || -d /boot/EFI/Microsoft ]] || grep -qi 'Windows Boot Manager' /boot/grub/grub.cfg 2>/dev/null; then windows=detected; fi
if lsblk -nr -o TYPE | grep -qw crypt; then crypto=detected; fi
for var in /sys/firmware/efi/efivars/SecureBoot-*; do
    if [[ -r $var ]]; then secure=$(od -An -tu1 -j4 -N1 "$var" | tr -d ' '); fi
done
source_type=archive
[[ -e $here/.git ]] && source_type=git
[[ -f $here/build.txt ]] && source_type=package
scenario=fresh
[[ -e $hypr_main || -e $niri_main ]] && scenario=merge
[[ -e $shell_dir ]] && scenario=repair
[[ -e $state/session ]] && scenario=update
online=no
if timeout 5 getent hosts archlinux.org >/dev/null; then online=yes; fi
gpu=$(cat /sys/class/drm/card[0-9]*/device/vendor 2>/dev/null | sort -u || :)
other_net=no
if ! systemctl is-active --quiet NetworkManager 2>/dev/null && { systemctl is-active --quiet systemd-networkd 2>/dev/null || systemctl is-active --quiet iwd 2>/dev/null; }; then other_net=yes; fi
multilib_on=no
grep -q '^\[multilib\]' /etc/pacman.conf 2>/dev/null && multilib_on=yes
virt=$(systemd-detect-virt --vm 2>/dev/null || :)
if [[ $ui == plain ]]; then
    say "Arch • $scenario • $source_type • privilege tool $priv ($priv_status) • display manager $manager"
    say "$firmware • $boot • Windows $windows • encrypted storage $crypto • Secure Boot $secure"
    if [[ -r /proc/cmdline ]]; then
        if grep -Eq '(^|[[:space:]])splash([[:space:]]|$)' /proc/cmdline; then
            say "Current kernel has the splash option."
        else
            say "Current kernel has no splash option."
        fi
    fi
    if systemctl cat plymouth-quit-wait.service >/dev/null 2>&1; then
        say "Plymouth quit-wait unit is installed. Its configuration is retained."
    fi
    for bin in Hyprland niri qs mkinitcpio dracut; do printf '%s %s\n' "$bin" "$(command -v "$bin" || echo absent)"; done
    for unit in NetworkManager systemd-networkd iwd bluetooth cups; do
        printf '%s %s\n' "$unit" "$(systemctl is-active "$unit" 2>/dev/null || :)"
    done
    for unit in pipewire wireplumber pulseaudio; do
        printf '%s %s\n' "$unit" "$(systemctl --user is-active "$unit" 2>/dev/null || :)"
    done
    if [[ $online == yes ]]; then say "DNS available. Mirror access checked by pacman."
    else warn "DNS or connection unknown. Connect before applying."; fi
    say "GPU vendor IDs: ${gpu:-unknown}"
    for path in "$hypr_main" "$niri_main" "$config/quickshell/shell.qml" "$shell_dir"; do
        if [[ -e $path ]]; then say "Present: $path"; else say "Absent: $path"; fi
    done
fi
ask() {
    local answer
    if [[ $dry == yes ]]; then [[ $2 == y ]]; return; fi
    read -r -p "$1 [y/n, default $2] " answer || die "Cancelled"
    [[ ${answer:-$2} == [yY] ]]
}

# --- the parts to choose ---------------------------------------------------------
# One entry each: id, group, on by default, packages, services ("name" is
# enabled and started now, "@name" only enabled for the next boot), label and
# the line shown under the list.
cat_id=(); cat_group=(); cat_on=(); cat_def=(); cat_pkgs=(); cat_units=(); cat_label=(); cat_desc=(); cat_show=()
skipped=()
item() {
    cat_id+=("$1"); cat_group+=("$2"); cat_on+=("$3"); cat_def+=("$3"); cat_pkgs+=("$4"); cat_units+=("$5")
    cat_label+=("$6"); cat_desc+=("$7"); cat_show+=(1)
}
idx() { local i; for i in "${!cat_id[@]}"; do [[ ${cat_id[i]} == "$1" ]] && { echo "$i"; return 0; }; done; return 1; }
on() { local i; i=$(idx "$1") && (( cat_show[i] && cat_on[i] )); }
hide() { local i; i=$(idx "$1") || return 0; cat_show[i]=0; cat_on[i]=0; [[ -z ${2:-} ]] || skipped+=("$2"); }
set_on() { local i; i=$(idx "$1") || return 0; if (( cat_show[i] )); then cat_on[i]=$2; fi; }
# Parts that need each other.
catalog_rules() {
    local i=$1
    case ${cat_id[i]} in
        zshlogin) (( cat_on[i] )) && set_on terminal 1 ;;
        terminal) (( cat_on[i] )) || set_on zshlogin 0 ;;
        steam|controllers|vulkan32) (( cat_on[i] )) && set_on multilib 1 ;;
        multilib) (( cat_on[i] )) || { set_on steam 0; set_on controllers 0; set_on vulkan32 0; } ;;
        sddm) : ;;
    esac
    return 0
}

grp_basic="Desktop basics"
if [[ $other_net == yes ]]; then
    item network "$grp_basic" "$([[ $ui == tui ]] && echo 1 || echo 0)" networkmanager "@NetworkManager" "Switch to NetworkManager" \
        "systemd-networkd or iwd runs now. Voidline's network settings need NetworkManager; it takes over at the very end. Wi-Fi then asks for its password once (Settings or nmtui)."
else
    item network "$grp_basic" 1 networkmanager NetworkManager "NetworkManager" \
        "Wi-Fi, cable and VPN in quick settings and Settings. Started right away."
fi
item bluetooth "$grp_basic" 1 "bluez bluez-utils" bluetooth "Bluetooth" "BlueZ, for headphones, controllers and the Bluetooth page. Started right away."
item sound "$grp_basic" 1 "pipewire pipewire-audio pipewire-alsa pipewire-pulse pipewire-jack wireplumber pavucontrol cava" "" \
    "Sound (PipeWire)" "PipeWire and WirePlumber: volume per app, devices and profiles, the music visualiser."
item fonts "$grp_basic" 1 "inter-font noto-fonts noto-fonts-emoji papirus-icon-theme" "" "Fonts and icons" "Inter, Noto with emoji, and the Papirus icons for apps."
item drives "$grp_basic" 1 "udisks2 gvfs" "" "Drives and trash" "Finds and mounts USB drives and other disks; the desktop trash."
item apps "$grp_basic" 1 "thunar tumbler ffmpegthumbnailer firefox" "" "Files and web browser" "Thunar in Voidline's colours with its right-click entries, as the default file manager, and Firefox."
item capture "$grp_basic" 1 "wl-clipboard cliphist grim slurp wf-recorder swappy wtype python-gobject python-cairo gtk4-layer-shell" "" \
    "Clipboard, screenshots and recording" "Clipboard history, screenshots and editing, the colour picker, screen recording, and wtype to type emoji and snippets."
item power "$grp_basic" 1 "gnome-keyring upower brightnessctl" "" "Keyring, battery and brightness" "Saved passwords for apps, the battery in the bar, and screen brightness."
grp_system="System"
item profiles "$grp_system" 1 "tuned tuned-ppd" "tuned tuned-ppd" "Power profiles (tuned-ppd)" \
    "Saver, balanced and performance in quick settings. Started right away.$(pacman -Qq power-profiles-daemon &>/dev/null && echo ' Replaces power-profiles-daemon.')"
item firmware "$grp_system" 1 fwupd fwupd-refresh.timer "Firmware updates (fwupd)" "Firmware for the computer, docks and devices; looks for updates once a day."
item snapshots "$grp_system" 1 "timeshift cronie" cronie "System snapshots (Timeshift)" "Restore points of the system, to go back after a bad update. Scheduled snapshots run with cronie."
item printing "$grp_system" 1 cups cups "Printing" "CUPS, for printers on the network and on USB. Started right away."
item tablet "$grp_system" 1 libinput "" "Drawing tablets" "Tablets and pens through libinput, with the input test in Settings. OpenTabletDriver stays your choice (AUR)."
grp_term="Terminal"
item terminal "$grp_term" 1 "zsh zsh-autosuggestions zsh-syntax-highlighting zsh-completions fastfetch" "" "zsh, its plugins and fastfetch" \
    "zsh with suggestions, highlighting and more completions; fastfetch in Voidline's look. Ghostty is always installed."
item zshlogin "$grp_term" 0 "" "" "Make zsh my login shell" "Changes your login shell to zsh (chsh). Ghostty then opens zsh."
grp_extra="Voidline extras (built with Rust)"
rust="rust base-devel git pkgconf"
item daemon "$grp_extra" 1 "$rust" "" "Background service (voidlined)" "One small service for network, drives, devices and system load, instead of a program for each. Takes about a minute to build."
item helper "$grp_extra" 1 "$rust" "" "voidlinectl" "Control the shell from the command line and scripts."
item rlwe "$grp_extra" 1 "$rust gstreamer gst-plugins-base gst-plugins-good gst-plugins-bad gst-libav libpulse dbus webkitgtk-6.0 gtk4-layer-shell" "" \
    "Wallpaper Engine scenes" "rl-wallpaper-engine draws Wallpaper Engine scenes and web wallpapers. A few minutes to build; without it they show their preview."
grp_login="Login and boot"
item sddm "$grp_login" 1 "sddm xorg-server" "@sddm" "Voidline login screen (SDDM)" "SDDM with Voidline's theme, from the next start. Your first session is preselected."
item plymouth "$grp_login" 0 plymouth "" "Boot splash files (Plymouth)" "Copies the splash; no boot settings change. See docs/desktop.md to turn it on."
item grub "$grp_login" 0 "" "" "GRUB artwork" "Copies the GRUB theme; no boot settings change."
item bootsplash "$grp_login" 0 "" "" "Turn on the splash in this virtual machine" "Changes the boot settings of this GRUB guest (mkinitcpio and kernel line). Only offered in a virtual machine."
item bootgrub "$grp_login" 0 "" "" "Turn on the GRUB theme in this virtual machine" "Changes GRUB's settings in this guest. Only offered in a virtual machine."
grp_game="Gaming"
item multilib "$grp_game" 1 "" "" "Turn on the multilib repository" "Steam and 32-bit drivers come from multilib. A backup of /etc/pacman.conf is kept."
item steam "$grp_game" 1 steam "" "Steam" "The Steam client; its games show in the launcher's Games tab and the game screen."
item controllers "$grp_game" 1 steam-devices "" "Controller permissions" "Lets Steam and other games use controllers and VR headsets."
item gamemode "$grp_game" 1 gamemode "" "GameMode" "Asks the system for full speed while a game runs."
item mangohud "$grp_game" 1 mangohud "" "MangoHud" "Frame rate, temperatures and load over the game."
item gamescope "$grp_game" 1 gamescope "" "Gamescope" "Runs a game in its own small compositor: upscaling, frame limits, HDR."
item wine "$grp_game" 0 wine "" "Wine" "Windows programs and games outside Steam."
item lutris "$grp_game" 0 lutris "" "Lutris" "Games from other stores and emulators in one library."
vk=
case $gpu in
    0x1002) vk="vulkan-radeon lib32-vulkan-radeon" ;;
    0x8086) vk="vulkan-intel lib32-vulkan-intel" ;;
    0x10de) pacman -Qq nvidia-utils &>/dev/null && vk=lib32-nvidia-utils ;;
esac
item vulkan32 "$grp_game" 1 "$vk" "" "32-bit Vulkan driver" "The Vulkan driver for the graphics card found, in 32 bit too, for older games."

# What this computer allows.
pacman -Qq pulseaudio &>/dev/null && hide sound "PipeWire replacement (PulseAudio present)"
[[ -f $here/build.txt ]] && { hide daemon; hide helper; hide rlwe; }
if [[ $manager == sddm.service || ( $manager == unknown && ! -e /etc/systemd/system/display-manager.service && ! -L /etc/systemd/system/display-manager.service ) ]]; then
    [[ $priv == sudo ]] || hide sddm "SDDM integration requires sudo"
else hide sddm "SDDM conflicts with $manager"; fi
[[ -s /boot/grub/grub.cfg ]] || hide grub
if [[ ! ( $dry == no && $virt =~ ^(kvm|qemu)$ && -s /boot/grub/grub.cfg ) ]]; then hide bootsplash; hide bootgrub; fi
[[ $multilib_on == yes ]] && hide multilib
if [[ $multilib_on == no ]] && ! grep -q '^#\[multilib\]' /etc/pacman.conf 2>/dev/null; then
    hide multilib; hide steam "Steam unavailable. Review multilib manually."; hide controllers; hide vulkan32
fi
if [[ -z $vk ]]; then
    if [[ $gpu == 0x10de ]]; then hide vulkan32 "Verify NVIDIA driver first"
    else hide vulkan32 "Unknown or mixed GPU. Choose Vulkan provider manually"; fi
fi
[[ ${SHELL:-} == */zsh ]] && hide zshlogin
skipped+=("OTD optional, never installed from the AUR automatically")
# Gaming is chosen on purpose (large downloads).
for i in "${!cat_id[@]}"; do [[ ${cat_group[i]} == "$grp_game" && $gaming != yes ]] && cat_on[i]=0; done

# --- the plan ----------------------------------------------------------------------
make_plan() {
    local i u p
    packages=(quickshell python ttf-material-symbols-variable polkit fontconfig qt6-declarative qt6-svg xdg-user-dirs xdg-utils xdg-desktop-portal xdg-desktop-portal-gtk libnotify ghostty)
    for wm in "${sessions[@]}"; do
        if [[ $wm == hyprland ]]; then packages+=(hyprland xdg-desktop-portal-hyprland hyprsunset xorg-xwayland)
        else packages+=(niri xdg-desktop-portal-gnome xwayland-satellite gammastep); fi
    done
    units_now=(); units_boot=()
    for i in "${!cat_id[@]}"; do
        (( cat_show[i] && cat_on[i] )) || continue
        # shellcheck disable=SC2206
        packages+=(${cat_pkgs[i]})
        for u in ${cat_units[i]}; do
            [[ $u == *.* ]] || u=$u.service
            if [[ $u == @* ]]; then units_boot+=("${u#@}"); else units_now+=("$u"); fi
        done
    done
    login=no; splash=no; grub=no; boot_activation=
    on sddm && login=yes
    on plymouth && splash=yes
    on grub && grub=yes
    if on bootsplash && [[ $splash == yes ]]; then boot_activation=plymouth; fi
    if on bootgrub && [[ $grub == yes ]]; then
        if [[ $boot_activation == plymouth ]]; then boot_activation=both; else boot_activation=grub; fi
    fi
    multilib=no; on multilib && multilib=yes
    net_switch=no; on network && [[ $other_net == yes ]] && net_switch=yes
    zsh_login=no; on zshlogin && zsh_login=yes
    replace_ppd=no; on profiles && pacman -Qq power-profiles-daemon &>/dev/null && replace_ppd=yes
    builds=()
    for p in daemon helper rlwe; do on "$p" && builds+=("$p"); done
    existing=(); new=(); unavailable=(); later=()
    # What is installed and what the repositories have, asked once each: a
    # pacman call per package reads the databases again every time.
    local -A seen=() have=() repo=()
    local n
    while IFS= read -r n; do have[$n]=1; done < <(pacman -Qq 2>/dev/null)
    while IFS= read -r n; do repo[$n]=1; done < <(pacman -Slq 2>/dev/null)
    for p in "${packages[@]}"; do
        [[ ! -v seen[$p] ]] || continue
        seen[$p]=1
        # rustup brings its own cargo; the rust package would conflict with it.
        [[ $p == rust ]] && command -v cargo >/dev/null && continue
        if [[ -v have[$p] ]]; then existing+=("$p")
        elif [[ -v repo[$p] ]]; then new+=("$p")
        elif [[ $multilib == yes && ( $p == steam* || $p == lib32-* ) ]]; then new+=("$p"); later+=("$p")
        else unavailable+=("$p"); fi
    done
    estimate=
    local sure=() p2
    for p2 in "${new[@]}"; do [[ " ${later[*]} " == *" $p2 "* ]] || sure+=("$p2"); done
    if (( ${#sure[@]} )); then
        estimate=$(pacman -Sp --print-format '%s' -- "${sure[@]}" 2>/dev/null | awk '{n+=$1} END{printf "%.0f MiB", n/1048576}') || estimate=
    fi
}

# --- choosing ----------------------------------------------------------------------
if [[ $ui == tui ]]; then
    # shellcheck source=installer/tui.sh
    source "$here/installer/tui.sh"
    gpu_name=unknown
    case $gpu in *0x10de*) gpu_name=NVIDIA ;; *0x1002*) gpu_name=AMD ;; *0x8086*) gpu_name=Intel ;; esac
    facts=("Arch Linux, $firmware, $gpu_name graphics")
    if [[ $online == yes ]]; then facts+=("Online"); else facts+=("Offline: connect first (nmtui)"); fi
    compgen -G '/sys/class/power_supply/BAT*' >/dev/null && facts+=("Laptop: battery found")
    case $scenario in
        fresh) facts+=("Fresh setup") ;;
        merge) facts+=("Your compositor config is kept") ;;
        *) facts+=("Voidline found: $scenario") ;;
    esac
    tui_start
    tui_welcome "${facts[@]}"
    choice=${choice:-hyprland}
    preferred=
    page=1
    while :; do
        case $page in
            0) tui_welcome "${facts[@]}"; page=1 ;;
            1)
                if tui_choose choice "Which desktop?" "Voidline brings the same bar, launcher and settings to both." "step 1 of 3" \
                    "hyprland|Hyprland|Animated tiling. Voidline is tested most here." \
                    "niri|Niri|Windows in scrolling columns. Works, tested less." \
                    "both|Both|Install both and pick one at each login."; then
                    select_sessions; preferred=${sessions[0]}; page=2
                else page=0; fi ;;
            2)
                if [[ $choice == both ]]; then
                    preferred=${preferred:-hyprland}
                    if tui_choose preferred "Which one at the first login?" "The login screen remembers your last choice after that." "step 1 of 3" \
                        "hyprland|Hyprland|" "niri|Niri|"; then page=3; else page=1; fi
                else page=3; fi ;;
            3)
                if tui_checklist "What to install" "Chosen for a full desktop. Space turns a part on or off, a turns its whole group." "step 2 of 3"; then page=4
                else page=1; fi ;;
            4)
                tui_wait "Working out the plan" "Checking which packages are new and how much there is to download."
                make_plan
                review=("h|Desktop" "t|${sessions[*]}, first login: $preferred. Terminal Ghostty; sign-in dialogs and notifications by Voidline.")
                if (( ${#unavailable[@]} )); then
                    review+=("h|Not found in your repositories" "w|${unavailable[*]}" "w|Turn off the parts that need them, or update the mirror list.")
                fi
                if (( ${#new[@]} )); then
                    review+=("h|Packages: ${#new[@]} new${estimate:+, about $estimate to download}" "d|${new[*]}")
                else review+=("h|Packages" "t|Everything needed is already installed."); fi
                (( ${#units_now[@]} )) && review+=("h|Started right away" "t|${units_now[*]}")
                (( ${#units_boot[@]} )) && review+=("h|From the next start" "t|${units_boot[*]}")
                sys=()
                [[ $multilib == yes ]] && sys+=("t|The multilib repository is turned on (backup of /etc/pacman.conf).")
                [[ $replace_ppd == yes ]] && sys+=("t|power-profiles-daemon is replaced by tuned-ppd.")
                [[ $net_switch == yes ]] && sys+=("w|At the end: systemd-networkd and iwd stop, NetworkManager takes over.")
                [[ $zsh_login == yes ]] && sys+=("t|Your login shell becomes zsh.")
                [[ $login == yes ]] && sys+=("t|The Voidline login theme for SDDM, with a backup.")
                [[ -n $boot_activation ]] && sys+=("w|Boot settings of this virtual machine change ($boot_activation).")
                (( ${#sys[@]} )) && review+=("h|System changes" "${sys[@]}")
                (( ${#builds[@]} )) && review+=("h|Built from source" "t|$(for b in "${builds[@]}"; do case $b in daemon) printf 'voidlined  ';; helper) printf 'voidlinectl  ';; rlwe) printf 'rl-wallpaper-engine';; esac; done)")
                review+=("h|Your files" "t|The shell goes to $shell_dir; wallpapers, the pointer and icons to $data. Your compositor config gets one include line, with a backup. ./install.sh --rollback undoes the files.")
                (( ${#skipped[@]} )) && review+=("h|Left out" "d|${skipped[*]}")
                if tui_review "step 3 of 3" "${review[@]}"; then
                    (( ${#unavailable[@]} == 0 )) && break
                fi
                page=3 ;;
        esac
    done
else
    if [[ -z $choice ]]; then
        if [[ $dry == yes ]]; then choice=both
        else read -r -p "Session (hyprland/niri/both): " choice || die "Cancelled"; fi
    fi
    select_sessions
    preferred=${sessions[0]}
    if [[ $choice == both && $dry == no ]]; then
        read -r -p "Preferred first login (hyprland/niri): " preferred
        [[ $preferred == hyprland || $preferred == niri ]] || die "Invalid session"
    fi
    if [[ $preset == full ]] && ! ask "Recommended full desktop? Choose no to customise." y; then preset=custom; fi
    for i in "${!cat_id[@]}"; do
        (( cat_show[i] )) || continue
        case ${cat_group[i]} in "$grp_login"|"$grp_game") continue ;; esac
        case $preset in
            minimal) cat_on[i]=0 ;;
            custom) if ask "${cat_label[i]}" "$( (( cat_on[i] )) && echo y || echo n)"; then cat_on[i]=1; else cat_on[i]=0; fi; catalog_rules "$i" ;;
        esac
    done
    for i in "${!cat_id[@]}"; do
        [[ ${cat_group[i]} == "$grp_login" ]] || continue
        (( cat_show[i] )) || continue
        if [[ $preset == minimal ]]; then cat_on[i]=0; continue; fi
        [[ ${cat_id[i]} == bootsplash ]] && ! on plymouth && { cat_on[i]=0; continue; }
        [[ ${cat_id[i]} == bootgrub ]] && ! on grub && { cat_on[i]=0; continue; }
        if ask "${cat_label[i]}" "$( (( cat_on[i] )) && echo y || echo n)"; then cat_on[i]=1; else cat_on[i]=0; fi
    done
    if [[ $gaming == yes ]] || ask "Gaming options (large downloads, no automatic driver changes)" n; then
        for i in "${!cat_id[@]}"; do
            [[ ${cat_group[i]} == "$grp_game" ]] && (( cat_show[i] )) || continue
            cat_on[i]=${cat_def[i]}
            if ask "${cat_label[i]}" "$( (( cat_on[i] )) && echo y || echo n)"; then cat_on[i]=1; else cat_on[i]=0; fi
            catalog_rules "$i"
        done
    fi
    make_plan
    say "Plan: $choice, preferred $preferred. Terminal ghostty, authentication and notifications by Voidline."
    if [[ $login == yes ]]; then
        say "Change: install SDDM theme and theme override with backups."
        if [[ $(systemctl get-default 2>/dev/null || :) != graphical.target ]]; then
            warn "The current default target may not start a graphical login. It will be kept."
        fi
    fi
    for wm in "${sessions[@]}"; do
        portal="$config/xdg-desktop-portal/$wm-portals.conf"
        if [[ -r $portal ]]; then
            say "$wm portal preferences: existing user override $portal"
        elif [[ $wm == hyprland ]]; then
            say "Hyprland capture backend: xdg-desktop-portal-hyprland"
        else
            say "Niri capture backend: xdg-desktop-portal-gnome"
        fi
    done
    say "Existing: ${existing[*]}"
    say "New: ${new[*]}"
    say "Skipped: ${skipped[*]}  Unavailable: ${unavailable[*]}"
    say "Start now: ${units_now[*]}  Enable for next boot: ${units_boot[*]}"
    [[ $multilib == yes ]] && say "Change: turn on the multilib repository (backup of /etc/pacman.conf)."
    [[ $replace_ppd == yes ]] && say "Change: replace power-profiles-daemon with tuned-ppd."
    [[ $net_switch == yes ]] && say "Change: switch from systemd-networkd/iwd to NetworkManager at the end."
    [[ $zsh_login == yes ]] && say "Change: login shell zsh."
    (( ${#builds[@]} )) && say "Build from source: ${builds[*]}"
    say "SDDM theme $login, Plymouth assets $splash, GRUB artwork $grub. Boot activation: ${boot_activation:-skipped}."
    say "Journal $state/runs. Install $shell_dir, settings launcher, wallpapers, icons, chosen compositor hooks."
    say "Managed shell and icons are replaced with journal backups. Plymouth and GRUB activation require verified recovery, loader and signing details."
    say "Existing main configs are merged. Review binds before login. Reboot after system upgrades or login manager changes."
    [[ -z $estimate ]] || say "Package estimate $estimate before system upgrades. Pacman confirms final transaction."
    if [[ $dry == yes ]]; then return 0; fi
    (( ${#unavailable[@]} == 0 )) || die "Resolve unavailable packages or select a smaller preset."
    [[ $priv != none ]] || die "Install sudo or doas first."
    ask "Apply this plan" n || die "Cancelled before any changes"
fi

# --- the steps ---------------------------------------------------------------------
step_multilib() {
    "$priv" cp -a /etc/pacman.conf "/etc/pacman.conf.voidline-bak-$stamp"
    "$priv" sed -i '/^#\[multilib\]$/,/^#Include/ s/^#//' /etc/pacman.conf
    grep -q '^\[multilib\]' /etc/pacman.conf || die "multilib could not be turned on; see /etc/pacman.conf"
    say "multilib on (backup /etc/pacman.conf.voidline-bak-$stamp)"
}
step_ppd() { "$priv" pacman -Rdd --noconfirm power-profiles-daemon; }
step_packages() {
    if [[ $ui == tui ]]; then "$priv" pacman -Syu --needed --noconfirm -- "${new[@]}"
    else "$priv" pacman -Syu --needed -- "${new[@]}"; fi
}
step_build() {
    # A part that does not build leaves the rest of the desktop working.
    if ! "build_$1"; then warn "$1 did not build; the shell works without it."; fi
}
step_portals() {
    build_portal
    for wm in "${sessions[@]}"; do [[ $wm == hyprland ]] && hypr_portals; done
    return 0
}
step_validate() {
    command -v qs >/dev/null || die "Quickshell executable missing"
    command -v ghostty >/dev/null || die "Ghostty executable missing"
    for wm in "${sessions[@]}"; do
        executable=$wm
        [[ $wm != hyprland ]] || executable=Hyprland
        command -v "$executable" >/dev/null || die "Missing executable: $executable"
        entry=/usr/share/wayland-sessions/$wm.desktop
        [[ -s $entry ]] && grep -q '^Exec=.' "$entry" || die "Invalid session file: $entry"
    done
    fc-match -f '%{family}\n' 'Material Symbols Rounded' | grep -i 'Material Symbols' || die "Check ttf-material-symbols-variable and refresh fontconfig."
    for p in "${packages[@]}"; do pacman -Qq "$p" >/dev/null || die "Missing $p"; done
}
step_login() {
    command -v sddm >/dev/null || die "Check SDDM"
    command -v sddm-greeter-qt6 >/dev/null || die "Check SDDM Qt 6 greeter"
    [[ -s $here/sddm/voidline/Main.qml ]] || die "Missing login theme"
    [[ $priv == sudo ]] || die "Legacy theme actions require sudo. Rerun without SDDM."
    bash "$here/install.sh" --sddm
    if [[ ! -e /var/lib/sddm/state.conf ]]; then
        printf '[Last]\nSession=%s.desktop\n' "$preferred" | "$priv" install -Dm644 -o sddm -g sddm /dev/stdin /var/lib/sddm/state.conf
    else warn "Existing SDDM login choice retained. Select $preferred at login."; fi
}
step_services() {
    local unit
    for unit in "${units_now[@]}"; do
        "$priv" systemctl enable --now "$unit"
        systemctl is-enabled "$unit" || die "Check $unit"
    done
    for unit in "${units_boot[@]}"; do
        "$priv" systemctl enable "$unit"
        systemctl is-enabled "$unit" || die "Check $unit"
    done
}
step_network() {
    local unit
    for unit in systemd-networkd.service systemd-networkd.socket iwd.service; do
        systemctl is-enabled --quiet "$unit" 2>/dev/null && "$priv" systemctl disable --now "$unit" || :
    done
    "$priv" systemctl enable --now NetworkManager.service
    say "NetworkManager runs. Connect Wi-Fi in Settings or with nmtui."
}
step_zsh() { "$priv" chsh -s /usr/bin/zsh "$USER"; }
step_artwork() {
    art=$(mktemp -d "$state/artwork.XXXXXXXX")
    if [[ $splash == yes ]]; then cp -R "$here/plymouth/voidline" "$art/plymouth"; fi
    if [[ $grub == yes ]]; then cp -R "$here/grub/voidline" "$art/grub"; fi
    say "Staged artwork in $art. No boot files changed. See docs/desktop.md."
}
step_boot() { "$priv" bash "$here/installer/boot.sh" "$boot_activation"; }

steps=()
[[ $multilib == yes ]] && steps+=("multilib|Turn on the multilib repository")
[[ $replace_ppd == yes ]] && steps+=("ppd|Make room for tuned-ppd")
(( ${#new[@]} )) && steps+=("packages|Install ${#new[@]} packages")
steps+=("user|Voidline shell, wallpapers, pointer and icons")
for b in "${builds[@]}"; do
    case $b in
        daemon) steps+=("build daemon|Build the background service (voidlined)") ;;
        helper) steps+=("build helper|Build voidlinectl") ;;
        rlwe) steps+=("build rlwe|Build Wallpaper Engine scenes") ;;
    esac
done
steps+=("portals|Screen sharing and remote control")
steps+=("validate|Check the desktop")
[[ $login == yes ]] && steps+=("login|Voidline login screen")
(( ${#units_now[@]} + ${#units_boot[@]} )) && steps+=("services|Turn on services")
[[ $zsh_login == yes ]] && steps+=("zsh|zsh as login shell")
[[ $splash == yes || $grub == yes ]] && steps+=("artwork|Splash and GRUB artwork")
[[ -n $boot_activation ]] && steps+=("boot|Boot settings ($boot_activation)")
[[ $net_switch == yes ]] && steps+=("network|Switch to NetworkManager")
run_step() {
    case $1 in
        multilib) step_multilib ;;
        ppd) step_ppd ;;
        packages) step_packages ;;
        user) apply_user ;;
        "build "*) step_build "${1#build }" ;;
        portals) step_portals ;;
        validate) step_validate ;;
        login) step_login ;;
        services) step_services ;;
        zsh) step_zsh ;;
        artwork) step_artwork ;;
        boot) step_boot ;;
        network) step_network ;;
    esac
}
if [[ $preferred == hyprland ]]; then start_cmd=Hyprland; else start_cmd=niri-session; fi

if [[ $ui == tui ]]; then
    mkdir -p "$state"
    LOG=$state/install-$stamp.log
    : > "$LOG"
    tui_password "" || tui_quit
    labels=()
    for s in "${steps[@]}"; do labels+=("${s#*|}"); done
    tui_steps "${labels[@]}"
    ok=yes
    for (( n = 0; n < ${#steps[@]}; n++ )); do
        TUI_STEP_COUNT="$(( n + 1 )) of ${#steps[@]}"
        id=${steps[n]%%|*}
        if ! tui_run "$n" run_step "$id"; then ok=no; break; fi
    done
    TUI_STEP_COUNT=
    if [[ $ok == yes ]]; then
        end=()
        if [[ $login == yes ]]; then end+=("At the next start the Voidline login screen opens; $preferred is chosen.")
        else end+=("Log in on the console and type $start_cmd to start the desktop."); fi
        end+=("Super+Space opens the launcher, Super+A quick settings. ./install.sh --rollback undoes your files.")
        if tui_finish yes "${end[@]}"; then tui_stop; systemctl reboot; fi
        tui_stop
        printf 'Voidline is installed. Start it with: %s\nLog: %s\n' "$start_cmd" "$LOG"
    else
        tui_finish no "$LOG" || :
        tui_stop
        printf 'A step failed: %s\nLog: %s\nRun ./install.sh --setup again after fixing it; ./install.sh --rollback undoes your files.\n' "${TUI_STEP_LABEL[n]}" "$LOG" >&2
        exit 1
    fi
    return 0
fi

stage=packages
trap 'warn "Stopped during $stage. Check the error and rerun --setup. Use --rollback for user files."' ERR
for s in "${steps[@]}"; do
    stage=${s%%|*}
    run_step "$stage"
done
trap - ERR
say "Desktop files validated. At login select $preferred, then check portals, audio, Bluetooth and shortcuts. No automatic reboot."
