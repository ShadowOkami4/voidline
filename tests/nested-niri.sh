#!/usr/bin/env bash
# Nested client, never --session. Run under dbus-run-session.
set -eu
tmp=$(mktemp -d)
host=${WAYLAND_DISPLAY:?run in Wayland}
[[ $host == /* ]] || host=$XDG_RUNTIME_DIR/$host
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_RUNTIME_DIR=$tmp/run WAYLAND_DISPLAY=$host
unset NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE DISPLAY
mkdir -m700 "$XDG_RUNTIME_DIR"
trap 'kill "$nested" 2>/dev/null || :; wait "$nested" 2>/dev/null || :; rm -rf "$tmp"' EXIT
printf 'input {\n focus-follows-mouse max-scroll-amount="33%%"\n}\n' > "$tmp/config.kdl"
niri -c "$tmp/config.kdl" > "$tmp/log" 2>&1 &
nested=$!
for _ in {1..50}; do
    for s in "$XDG_RUNTIME_DIR"/niri.*.sock; do if [[ -S $s ]]; then export NIRI_SOCKET=$s; break 2; fi; done
    sleep .1
done
[[ -S ${NIRI_SOCKET:-} ]] || { tail "$tmp/log"; exit 1; }
check() {
    for _ in {1..30}; do
        if niri msg -j workspaces | jq -e --argjson count "$1" 'length == $count and (max_by(.idx).active_window_id == null)' >/dev/null; then echo "workspaces=$1"; return; fi
        sleep .1
    done
    return 1
}
check 1
niri msg action spawn -- zenity --info --text=Voidline
check 2
niri msg action set-workspace-name --workspace 2 minimized
check 3
id=$(niri msg -j windows | jq -r '.[0].id')
niri msg action move-window-to-workspace --window-id "$id" --focus false minimized
sleep .4
niri msg -j workspaces |jq -e 'map(select(.name!="minimized"))|max_by(.idx).active_window_id == null'
niri msg action move-window-to-workspace --window-id "$id" --focus false 1
niri msg action close-window --id "$id"
