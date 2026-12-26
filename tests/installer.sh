#!/usr/bin/env bash
# No privilege commands, service changes, outside session or boot writes.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
unset WAYLAND_DISPLAY DISPLAY HYPRLAND_INSTANCE_SIGNATURE NIRI_SOCKET
export HOME="$tmp/test home" XDG_CONFIG_HOME="$tmp/custom config" XDG_DATA_HOME="$tmp/data" XDG_STATE_HOME="$tmp/state"
export XDG_CACHE_HOME="$tmp/cache" XDG_RUNTIME_DIR="$tmp/run"
# The installer sets the pointer and icons through gsettings: never in the real session.
export GSETTINGS_BACKEND=memory
mkdir -p "$HOME" "$XDG_CONFIG_HOME/quickshell" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
printf 'unrelated root config\n' > "$XDG_CONFIG_HOME/quickshell/shell.qml"
for mode in niri hyprland both; do
    bash install.sh --dry-run "$mode" > "$tmp/plan"
    grep -q "Plan: $mode" "$tmp/plan"
    if [[ $mode != niri ]]; then grep -q xdg-desktop-portal-hyprland "$tmp/plan"; fi
    if [[ $mode != hyprland ]]; then grep -q xdg-desktop-portal-gnome "$tmp/plan"; fi
    [[ ! -e $XDG_STATE_HOME/voidline/installer/session ]]
    state=$XDG_STATE_HOME/voidline/installer
    mkdir -p "$state"
    echo "$mode" > "$state/session"
    bash install.sh --refresh > "$tmp/log"
    [[ -s $XDG_CONFIG_HOME/quickshell/voidline/shell.qml ]]
    bash install.sh --refresh >> "$tmp/log"
    [[ $(find "$state/runs" -mindepth 1 -maxdepth 1 -type d | wc -l) == 1 ]]
    if [[ $mode != hyprland ]]; then
        [[ $(grep -c 'include "voidline.kdl"' "$XDG_CONFIG_HOME/niri/config.kdl") == 1 ]]
    fi
    bash install.sh --uninstall >> "$tmp/log"
    [[ ! -e $XDG_CONFIG_HOME/quickshell/voidline ]]
    grep -q unrelated "$XDG_CONFIG_HOME/quickshell/shell.qml"
    echo "$mode: pass"
done
echo niri > "$state/session"
echo '// personal' > "$XDG_CONFIG_HOME/niri/config.kdl"
bash install.sh --refresh > "$tmp/log"
echo '// later edit' >> "$XDG_CONFIG_HOME/niri/config.kdl"
if bash install.sh --rollback >> "$tmp/log"; then exit 1; fi
grep -q 'later edit' "$XDG_CONFIG_HOME/niri/config.kdl"
sed -i '$d' "$XDG_CONFIG_HOME/niri/config.kdl"
bash install.sh --rollback >> "$tmp/log"
[[ $(cat "$XDG_CONFIG_HOME/niri/config.kdl") == '// personal' ]]
echo 'merge and edited rollback: pass'
