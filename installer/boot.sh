#!/usr/bin/env bash
# Explicit boot transaction for supported GRUB layouts.
set -Eeuo pipefail

[[ $EUID == 0 ]] || { echo "Boot activation requires administrator authorization." >&2; exit 1; }
here=$(cd -- "$(dirname -- "$0")/.." && pwd)
mode=${1:-}
physical=no
preset=linux
if [[ $mode == plymouth-zen ]]; then
    physical=yes
    preset=linux-zen
    mode=plymouth
else
    [[ $(systemd-detect-virt --vm) =~ ^(kvm|qemu)$ ]] || {
        echo "This boot activation mode requires a QEMU/KVM guest." >&2
        exit 1
    }
fi
case $mode in grub|plymouth|both) ;; *) exit 2 ;; esac
image=/boot/initramfs-$preset.img
cfg=/boot/grub/grub.cfg
defaults=/etc/default/grub
[[ -s $cfg && -f $defaults && ! -L $cfg && ! -L $defaults ]] || {
    echo "An existing GRUB menu and defaults file are required." >&2
    exit 1
}
for command in grub-mkconfig grub-script-check; do command -v "$command" >/dev/null; done
exec 9>/run/voidline-boot.lock
flock -n 9
if [[ $physical == yes ]]; then
    loader=$(bootctl status --no-pager)
    if ! grep -Eq '^[[:space:]]*Product: GRUB([[:space:]]|$)' <<< "$loader" ||
       ! grep -Eq '(^|[[:space:]])BOOT_IMAGE=(/boot)?/vmlinuz-linux-zen([[:space:]]|$)' /proc/cmdline; then
        echo "Boot into the linux-zen GRUB entry before activating Plymouth." >&2
        exit 1
    fi
    if [[ -e $cfg.sig || -e $image.sig ]] ||
       grep -Eq 'check_(appended_)?signatures|verify_detached' "$cfg"; then
        echo "GRUB signature policy needs a separate signing workflow." >&2
        exit 1
    fi
    if [[ -r /boot/grub/grubenv ]] &&
       grub-editenv /boot/grub/grubenv list | grep -Eq '^check_(appended_)?signatures='; then
        echo "GRUB environment signature policy needs separate review." >&2
        exit 1
    fi
fi
files=("$cfg" "$defaults")
if [[ $mode != plymouth ]]; then files+=(/boot/grub/themes/voidline); fi
if [[ $mode != grub ]]; then
    for command in mkinitcpio lsinitcpio plymouth-set-default-theme; do command -v "$command" >/dev/null; done
    if [[ ! -s /etc/mkinitcpio.d/$preset.preset || ! -s $image ]]; then
        echo "Plymouth activation requires the stock linux mkinitcpio preset and its existing image." >&2
        exit 1
    fi
    if [[ -e /etc/crypttab.initramfs ]]; then
        echo "Encrypted boot is outside this activation path." >&2
        exit 1
    fi
    if lsblk -nr -o TYPE | grep -qw crypt; then
        echo "Encrypted boot is outside this activation path." >&2
        exit 1
    fi
    shopt -s nullglob
    presets=(/etc/mkinitcpio.d/*.preset)
    if (( ${#presets[@]} != 1 )); then
        echo "Multiple mkinitcpio presets require separate validation." >&2
        exit 1
    fi
    bash -c 'source "$1"; [[ ${PRESETS[*]} == default && $default_image == "$2" && $ALL_kver == "$3" && -z ${default_uki:-} && -z ${default_options:-} && -z ${ALL_config:-} && -z ${default_config:-} ]]' bash "${presets[0]}" "$image" "/boot/vmlinuz-$preset" || {
        echo "Only the stock linux image preset is supported." >&2
        exit 1
    }
    files+=(/etc/plymouth/plymouthd.conf /usr/share/plymouth/themes/voidline
        /etc/mkinitcpio.conf.d/99-voidline-plymouth.conf "$image")
fi
install -d /var/backups
backup=$(mktemp -d /var/backups/voidline-boot.XXXXXXXX)
candidate=$(mktemp /boot/grub/.voidline-candidate.XXXXXXXX)
candidate_image=
for path in "${files[@]}"; do
    [[ ! -L $path ]]
    if [[ -e $path ]]; then
        cp -a --parents -- "$path" "$backup"
        printf 'present %s\n' "$path" >> "$backup/manifest"
    else
        printf 'absent %s\n' "$path" >> "$backup/manifest"
    fi
done
rollback() {
    local status=$?
    trap - EXIT
    rm -f -- "$candidate"
    if [[ -n $candidate_image ]]; then rm -f -- "$candidate_image"; fi
    if (( status != 0 )); then
        for path in "${files[@]}"; do
            if [[ -e $backup$path ]]; then
                mkdir -p -- "$(dirname -- "$path")"
                if [[ -d $backup$path ]]; then rm -rf -- "$path"; fi
                cp -aT -- "$backup$path" "$path"
            else
                rm -rf -- "$path"
            fi
        done
        echo "Boot activation failed. Prior files restored from $backup." >&2
    fi
    exit "$status"
}
trap rollback EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
if [[ $physical == yes ]]; then
    python3 "$here/installer/grub-splash.py" "$cfg" "$candidate"
    grub-script-check "$candidate"
fi
if [[ $mode != plymouth ]]; then
    install -d /boot/grub/themes/voidline
    cp -a "$here/grub/voidline/." /boot/grub/themes/voidline/
    theme_setting=GRUB_THEME=/boot/grub/themes/voidline/theme.txt
    if [[ $(tail -n 1 "$defaults") != "$theme_setting" ]] && ! grep -Fxq "$theme_setting" "$defaults"; then
        printf '\n%s\n' "$theme_setting" >> "$defaults"
    fi
fi
if [[ $mode != grub ]]; then
    install -d /usr/share/plymouth/themes/voidline /etc/mkinitcpio.conf.d
    cp -a "$here/plymouth/voidline/." /usr/share/plymouth/themes/voidline/
    plymouth-set-default-theme voidline
    cat > /etc/mkinitcpio.conf.d/99-voidline-plymouth.conf <<'HOOKS'
# Keep the configured hook order, placing Plymouth after the device manager.
_voidline_hooks=()
_voidline_added=no
for _voidline_hook in "${HOOKS[@]}"; do
    [[ $_voidline_hook != plymouth ]] || continue
    _voidline_hooks+=("$_voidline_hook")
    if [[ $_voidline_hook == udev || $_voidline_hook == systemd ]] && [[ $_voidline_added == no ]]; then
        _voidline_hooks+=(plymouth)
        _voidline_added=yes
    fi
done
[[ $_voidline_added == yes ]] || return 1
HOOKS=("${_voidline_hooks[@]}")
unset _voidline_hooks _voidline_hook _voidline_added
HOOKS
    if [[ $physical == yes ]]; then
        candidate_image=$(mktemp /boot/.voidline-initramfs.XXXXXXXX)
        mkinitcpio --kernel "/boot/vmlinuz-$preset" --generate "$candidate_image" --nopost
        chmod --reference="$image" "$candidate_image"
    else
        mkinitcpio -p "$preset"
    fi
    lsinitcpio "${candidate_image:-$image}" > "$backup/image-contents"
    grep -q 'voidline.plymouth' "$backup/image-contents"
    if ! grep -Fq '# Voidline Plymouth kernel option' "$defaults"; then
        printf '\n# Voidline Plymouth kernel option\ncase " $GRUB_CMDLINE_LINUX_DEFAULT " in\n  *" splash "*) ;;\n  *) GRUB_CMDLINE_LINUX_DEFAULT="${GRUB_CMDLINE_LINUX_DEFAULT:+$GRUB_CMDLINE_LINUX_DEFAULT }splash" ;;\nesac\n' >> "$defaults"
    fi
fi
if [[ $physical == no ]]; then grub-mkconfig -o "$candidate"; fi
grub-script-check "$candidate"
# Compare boot entries and their targets. The only permitted kernel change
# during splash activation is the added splash token.
entries() {
    awk -v mode="$mode" '
        $1 ~ /^(menuentry|submenu|linux|linuxefi|initrd|initrdefi|chainloader)$/ {
            if (mode != "grub" && $1 ~ /^(linux|linuxefi)$/) {
                for (i=1; i<=NF; i++) if ($i != "splash") printf "%s ", $i
                print ""
            } else { sub(/^[[:space:]]+/, ""); print }
        }' "$1"
}
diff -u <(entries "$cfg") <(entries "$candidate")
if [[ $mode != plymouth ]]; then grep -q 'voidline/theme.txt' "$candidate"; fi
if [[ $mode != grub ]]; then grep -Eq '^[[:space:]]*linux.*[[:space:]]splash([[:space:]]|$)' "$candidate"; fi
chmod --reference="$cfg" "$candidate"
if [[ -n $candidate_image ]]; then mv -f -- "$candidate_image" "$image"; fi
mv -f -- "$candidate" "$cfg"
printf 'Boot changes staged for the next reboot. Original files: %s\n' "$backup"
