#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export VOIDLINE_NO_BUILD=1 tmp HOME="$tmp/home" XDG_CONFIG_HOME="$tmp/config" XDG_DATA_HOME="$tmp/data" XDG_STATE_HOME="$tmp/state" XDG_CACHE_HOME="$tmp/cache" XDG_RUNTIME_DIR="$tmp/run"
unset DISPLAY WAYLAND_DISPLAY NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE
# The installer sets the pointer and icons through gsettings: never in the real session.
export GSETTINGS_BACKEND=memory
mkdir -p "$HOME" "$tmp/bin" "$tmp/src" "$tmp/run"
chmod 700 "$tmp/run"
cp -R install.sh installer shell config "$tmp/src/"
ln -s "$PWD/assets" "$tmp/src/assets"
cd "$tmp/src"
sed -i "s|/boot/grub|$tmp/grub|g;s|/etc/systemd/system/display-manager.service|$tmp/link|g" installer/desktop.sh
cat > "$tmp/bin/sudo" <<'STUB'
#!/usr/bin/env bash
case "$1 $2" in
    "pacman -Syu") [[ -e $tmp/allow ]] || exit 42; touch "$tmp/installed" ;;
    "systemctl enable") echo "${@: -1}" >> "$tmp/units" ;;
    *) exit 99 ;;
esac
STUB
cat > "$tmp/bin/pacman" <<'STUB'
#!/usr/bin/env bash
# Every word of desktop.sh stands in for the repositories (and, once
# "installed", for the local database) when the whole list is asked for.
words() { grep -oE '[a-z0-9][a-z0-9.+_-]+' "$tmp/src/installer/desktop.sh" | sort -u; }
case "$*" in
    -Slq) words ;;
    -Qq) [[ ! -e $tmp/installed ]] || words ;;
    *) [[ $1 != -Qq || -e $tmp/installed ]] ;;
esac
STUB
cat > "$tmp/bin/systemctl" <<'STUB'
#!/usr/bin/env bash
[[ $1 == is-enabled ]] && grep -Fxq "$2" "$tmp/units"
STUB
chmod +x "$tmp/bin/"*
export PATH="$tmp/bin:$PATH"
[[ $(command -v sudo) == "$tmp/bin/sudo" ]]
setup() {
    printf 'hyprland\ny\nn\nn\nn\ny\n' | bash install.sh --setup both
}
status=0
setup || status=$?
[[ $status == 42 && ! -e $XDG_CONFIG_HOME && ! -e $tmp/units ]]
touch "$tmp/allow"
setup
grep -qx bluetooth.service "$tmp/units"
grep -qx both "$XDG_STATE_HOME/voidline/installer/session"
bash install.sh --rollback
[[ ! -e $XDG_CONFIG_HOME/quickshell/voidline ]]
