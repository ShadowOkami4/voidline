#!/usr/bin/env bash
# Sourced only by install.sh as a regular user.
export LC_ALL=C
action=$1
shift
data=${XDG_DATA_HOME:-$HOME/.local/share}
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
if timeout 5 getent hosts archlinux.org >/dev/null; then say "DNS available. Mirror access checked by pacman."
else warn "DNS or connection unknown. Connect before applying."; fi
gpu=$(cat /sys/class/drm/card[0-9]*/device/vendor 2>/dev/null | sort -u || :)
say "GPU vendor IDs: ${gpu:-unknown}"
for path in "$hypr_main" "$niri_main" "$config/quickshell/shell.qml" "$shell_dir"; do
    if [[ -e $path ]]; then say "Present: $path"; else say "Absent: $path"; fi
done
ask() {
    local answer
    if [[ $dry == yes ]]; then [[ $2 == y ]]; return; fi
    read -r -p "$1 [y/n, default $2] " answer || die "Cancelled"
    [[ ${answer:-$2} == [yY] ]]
}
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
packages=(quickshell python ttf-material-symbols-variable polkit fontconfig qt6-declarative qt6-svg xdg-user-dirs xdg-utils xdg-desktop-portal xdg-desktop-portal-gtk libnotify ghostty)
services=()
skipped=()
for wm in "${sessions[@]}"; do
    if [[ $wm == hyprland ]]; then packages+=(hyprland xdg-desktop-portal-hyprland hyprsunset xorg-xwayland)
    else packages+=(niri xdg-desktop-portal-gnome xwayland-satellite gammastep); fi
done
feature() {
    if [[ $preset == full ]]; then return 0; fi
    [[ $preset == custom ]] && ask "$1" y
}
if feature "NetworkManager for network settings"; then
    if systemctl is-active --quiet NetworkManager; then packages+=(networkmanager); services+=(NetworkManager)
    elif systemctl is-active --quiet systemd-networkd || systemctl is-active --quiet iwd; then
        skipped+=("NetworkManager (another network service is active)")
    else packages+=(networkmanager); services+=(NetworkManager); fi
fi
if feature "Bluetooth via BlueZ"; then packages+=(bluez bluez-utils); services+=(bluetooth); fi
if feature "PipeWire sound, WirePlumber and profile controls"; then
    if pacman -Qq pulseaudio &>/dev/null; then skipped+=("PipeWire replacement (PulseAudio present)")
    else packages+=(pipewire pipewire-audio pipewire-alsa pipewire-pulse pipewire-jack wireplumber pavucontrol cava); fi
fi
if feature "Inter, emoji and Papirus icons"; then packages+=(inter-font noto-fonts noto-fonts-emoji papirus-icon-theme); fi
if feature "Drive discovery, mounting and desktop trash"; then packages+=(udisks2 gvfs); fi
if feature "Files and web browser"; then packages+=(nautilus firefox); fi
if feature "Clipboard, screenshots, colour sampling and recording"; then packages+=(wl-clipboard cliphist grim slurp wf-recorder swappy python-gobject python-cairo gtk4-layer-shell); fi
if feature "Keyring and power controls"; then packages+=(gnome-keyring upower brightnessctl); fi
if feature "Printing"; then packages+=(cups); services+=(cups); fi
if feature "Native drawing tablets and input diagnostics"; then packages+=(libinput); skipped+=("OTD optional, never installed from the AUR automatically"); fi
login=no; splash=no; grub=no
if [[ $preset != minimal ]]; then
    if [[ $manager == sddm.service || ( $manager == unknown && ! -e /etc/systemd/system/display-manager.service && ! -L /etc/systemd/system/display-manager.service ) ]]; then
        if [[ $priv != sudo ]]; then skipped+=("SDDM integration requires sudo")
        elif ask "Install SDDM and Voidline login theme for next boot" y; then
            login=yes; packages+=(sddm xorg-server); services+=(sddm)
        fi
    else skipped+=("SDDM conflicts with $manager"); fi
    if ask "Install Plymouth and stage splash assets (no boot changes)" n; then splash=yes; packages+=(plymouth); fi
    if [[ -s /boot/grub/grub.cfg ]] && ask "Stage the GRUB artwork only (no boot changes)" n; then grub=yes; fi
fi
boot_activation=
if [[ $dry == no && $(systemd-detect-virt --vm 2>/dev/null || :) =~ ^(kvm|qemu)$ && -s /boot/grub/grub.cfg ]]; then
    if [[ $splash == yes ]] && ask "Activate Plymouth in this GRUB/mkinitcpio guest" n; then
        boot_activation=plymouth
    fi
    if [[ $grub == yes ]] && ask "Activate the Voidline GRUB theme in this guest" n; then
        if [[ $boot_activation == plymouth ]]; then boot_activation=both
        else boot_activation=grub; fi
    fi
fi
if [[ $gaming == yes ]] || ask "Gaming options (large downloads, no automatic driver or repository changes)" n; then
    if ask "Steam (requires multilib)" y; then
        if pacman -Si steam &>/dev/null; then packages+=(steam)
        else skipped+=("Steam unavailable. Review multilib manually."); fi
    fi
    if ask "Controller permissions for Steam and other games" y; then
        if pacman -Qq steam-devices &>/dev/null || pacman -Si steam-devices &>/dev/null; then
            packages+=(steam-devices)
        else skipped+=("Controller rules package steam-devices unavailable"); fi
    fi
    if ask "GameMode" y; then packages+=(gamemode); fi
    if ask "MangoHud" y; then packages+=(mangohud); fi
    if ask "Wine" n; then packages+=(wine); fi
    if ask "Lutris" n; then packages+=(lutris); fi
    if pacman -Si lib32-vulkan-icd-loader &>/dev/null && ask "32-bit Vulkan libraries for a recognised GPU" y; then
        case $gpu in
            0x1002) packages+=(vulkan-radeon lib32-vulkan-radeon) ;;
            0x8086) packages+=(vulkan-intel lib32-vulkan-intel) ;;
            0x10de) if pacman -Qq nvidia-utils &>/dev/null; then packages+=(lib32-nvidia-utils); else skipped+=("Verify NVIDIA driver first"); fi ;;
            *) skipped+=("Unknown or mixed GPU. Choose Vulkan provider manually") ;;
        esac
    fi
fi
existing=(); new=(); unavailable=()
declare -A seen_packages=()
for p in "${packages[@]}"; do
    [[ ! -v seen_packages[$p] ]] || continue
    seen_packages[$p]=1
    if pacman -Qq "$p" &>/dev/null; then existing+=("$p")
    elif pacman -Si "$p" &>/dev/null; then new+=("$p")
    else unavailable+=("$p"); fi
done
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
say "Enable on next boot: ${services[*]} (no restarts)"
say "SDDM theme $login, Plymouth assets $splash, GRUB artwork $grub. Boot activation: ${boot_activation:-skipped}. No repository edits."
say "Journal $state/runs. Install $shell_dir, settings launcher, wallpapers, icons, chosen compositor hooks."
say "Managed shell and icons are replaced with journal backups. Plymouth and GRUB activation require verified recovery, loader and signing details."
say "Existing main configs are merged. Review binds before login. Reboot after system upgrades or login manager changes."
if (( ${#new[@]} )); then
    pacman -Sp --print-format '%s' -- "${new[@]}" 2>/dev/null | awk '{n+=$1} END{printf "Package estimate %.1f MiB before system upgrades. Pacman confirms final transaction.\n",n/1048576}' || warn "Estimate unavailable"
fi
if [[ $dry == yes ]]; then return 0; fi
(( ${#unavailable[@]} == 0 )) || die "Resolve unavailable packages or select a smaller preset."
[[ $priv != none ]] || die "Install sudo or doas first."
ask "Apply this plan" n || die "Cancelled before any changes"
stage=packages
trap 'warn "Stopped during $stage. Check the error and rerun --setup. Use --rollback for user files."' ERR
if (( ${#new[@]} )); then "$priv" pacman -Syu --needed -- "${new[@]}"; fi
stage=user
apply_user
stage=validation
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
stage=login
if [[ $login == yes ]]; then
    command -v sddm >/dev/null || die "Check SDDM"
    command -v sddm-greeter-qt6 >/dev/null || die "Check SDDM Qt 6 greeter"
    [[ -s $here/sddm/voidline/Main.qml ]] || die "Missing login theme"
    [[ $priv == sudo ]] || die "Legacy theme actions require sudo. Rerun without SDDM."
    bash "$here/install.sh" --sddm
    if [[ ! -e /var/lib/sddm/state.conf ]]; then
        printf '[Last]\nSession=%s.desktop\n' "$preferred" | "$priv" install -Dm644 -o sddm -g sddm /dev/stdin /var/lib/sddm/state.conf
    else warn "Existing SDDM login choice retained. Select $preferred at login."; fi
fi
stage=services
for unit in "${services[@]}"; do
    "$priv" systemctl enable "$unit.service"
    systemctl is-enabled "$unit.service" || die "Check $unit.service"
done
stage=artwork
if [[ $splash == yes || $grub == yes ]]; then
    art=$(mktemp -d "$state/artwork.XXXXXXXX")
    if [[ $splash == yes ]]; then cp -R "$here/plymouth/voidline" "$art/plymouth"; fi
    if [[ $grub == yes ]]; then cp -R "$here/grub/voidline" "$art/grub"; fi
    say "Staged artwork in $art. No boot files changed. See docs/desktop.md."
fi
if [[ -n $boot_activation ]]; then
    stage=boot
    "$priv" bash "$here/installer/boot.sh" "$boot_activation"
fi
trap - ERR
say "Desktop files validated. At login select $preferred, then check portals, audio, Bluetooth and shortcuts. No automatic reboot."
