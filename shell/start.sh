#!/bin/sh
# Starts (or restarts) the Voidline shell with the UI scale from the config.
# The scale is applied to the whole shell at once, so it has to be set before
# Quickshell starts; the shell re-runs this script when "uiScale" changes.
cfg="${XDG_CONFIG_HOME:-$HOME/.config}/voidline/config.json"

# Only one start at a time: two restarts racing each other could leave two
# bars or none at all.
lock="${XDG_RUNTIME_DIR:-/tmp}/voidline-start.lock"
if command -v flock >/dev/null; then
    exec 9>"$lock"
    flock -w 10 9 || exit 0
fi

# Started from outside the desktop session (a terminal over ssh, a text
# console), the shell would lack what apps need to reach the screen, and
# every app opened from it would inherit that: X11 apps such as Steam quit
# at once without DISPLAY. Whatever is missing comes from the session.
session_env() {
    systemctl --user show-environment 2>/dev/null
    for c in Hyprland niri; do
        p=$(pgrep -x "$c" | head -n 1) && [ -r "/proc/$p/environ" ] && tr '\0' '\n' < "/proc/$p/environ"
    done
}
for kv in $(session_env | grep -E '^(DISPLAY|WAYLAND_DISPLAY|XDG_CURRENT_DESKTOP|XDG_SESSION_TYPE|XDG_SESSION_DESKTOP|HYPRLAND_INSTANCE_SIGNATURE|NIRI_SOCKET)=[A-Za-z0-9:._/@-]+$'); do
    name=${kv%%=*}
    eval "[ -n \"\${$name:-}\" ]" || export "$kv"
done

# Spotify (through spotify-launcher) runs on Wayland directly, so it is sharp
# on scaled screens instead of blown up. Only written when there is no such
# file yet, so your own settings stay.
spotify_conf="${XDG_CONFIG_HOME:-$HOME/.config}/spotify-launcher.conf"
if command -v spotify-launcher >/dev/null && [ ! -e "$spotify_conf" ]; then
    printf '%s\n' '[spotify]' 'extra_arguments = ["--enable-features=UseOzonePlatform,WaylandWindowDecorations", "--ozone-platform=wayland"]' > "$spotify_conf"
fi

# Right after logging in nothing runs yet, so nothing is waited for.
if pgrep -x qs >/dev/null || pgrep -x quickshell >/dev/null; then
    qs kill -c voidline >/dev/null 2>&1 && sleep 0.3
    # A shell that is busy or hung does not answer that request, and helpers it
    # started can outlive it. Anything still running from an earlier start is
    # recognised by the variable set below and stopped, so there is never a
    # second bar on screen.
    # The launcher process ("qs") goes first and without a chance to react:
    # stopped any other way it takes its shell for crashed and starts it again.
    sleep 0.4
    for p in $(pgrep -x qs) $(pgrep -x quickshell) $(pgrep -x dbus-monitor) $(pgrep -x wl-paste) $(pgrep -x bluetoothctl); do
        [ "$p" = "$$" ] && continue
        grep -qz '^VOIDLINE_UI_SCALE=' "/proc/$p/environ" 2>/dev/null && kill -9 "$p" 2>/dev/null
    done
    sleep 0.2
fi

# Voidline shows the notifications itself. Another notification program that
# the system started in the meantime (it does so by itself when an app sends
# a notification and nobody is there to take it) would keep them all.
for other in dunst mako swaync; do pkill -x "$other" 2>/dev/null; done

# The shell's own app icons (launcher, dock, taskbar) come from the icon theme
# picked in Settings > Apps & startup, the same one apps use. Qt would
# otherwise only look in "hicolor", where each app's own logo sits.
icons=$(gsettings get org.gnome.desktop.interface icon-theme 2>/dev/null | tr -d "'")
[ -n "$icons" ] && [ "$icons" != "Adwaita" ] || icons=Voidline
[ -n "${QS_ICON_THEME:-}" ] || export QS_ICON_THEME="$icons"

# Read only now, after the old shell has stopped and saved its settings.
scale=$(awk -F: '/"uiScale"/ { gsub(/[^0-9.]/, "", $2); v = $2 + 0; if (v < 0.5) v = 0.5; if (v > 1.5) v = 1.5; print v; exit }' "$cfg" 2>/dev/null)
[ -n "$scale" ] || scale=0.75

# The lock is not handed on to the shell.
exec 9>&-

export VOIDLINE_UI_SCALE="$scale"
export QT_SCALE_FACTOR="$scale"
# Quickshell's allocator (jemalloc) keeps a separate pool per CPU core and holds
# on to freed memory. For a shell that is all cost: one pool, returned at once,
# roughly halves memory use on a many-core machine with no measurable CPU cost.
export MALLOC_CONF="${MALLOC_CONF:-narenas:1,dirty_decay_ms:0,muzzy_decay_ms:0}"
exec qs -c voidline
