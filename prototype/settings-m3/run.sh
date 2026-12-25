#!/usr/bin/env bash
# Start the Voidline Settings prototype (Material 3 Expressive) next to the
# running shell. It runs as a separate Quickshell instance from a copy of
# shell/ with this prototype added as qs.m3, and a private copy of
# config.json: nothing it does reaches the running shell or your settings.
#
#   prototype/settings-m3/run.sh            open the prototype
#   prototype/settings-m3/run.sh shots DIR  screenshots and a recorded drag
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../.." && pwd)
tmp=$(mktemp -d)
dir=$tmp/voidline
cfg=$tmp/config
mkdir -p "$cfg/voidline"
cp -R "$repo/shell" "$dir"
rm -rf "$dir/__pycache__"
# shell/ has its own m3 now (the Starlight settings); the prototype brings
# its full set, so it replaces that one instead of landing in m3/m3.
rm -rf "$dir/m3"
cp -R "$here/m3" "$dir/m3"
cp "$here/shell.qml" "$dir/shell.qml"
cp "$here/engine-preview.py" "$dir/engine-preview.py"
user_config=${XDG_CONFIG_HOME:-$HOME/.config}/voidline/config.json
[[ -f $user_config ]] && cp "$user_config" "$cfg/voidline/config.json"
XDG_CONFIG_HOME=$cfg QS_NO_RELOAD_POPUP=1 qs -p "$dir" >"$tmp/qs.log" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null || :; wait $pid 2>/dev/null || :; rm -rf "$tmp"' EXIT
ipc() { qs -p "$dir" ipc call proto "$@"; }
for _ in {1..100}; do ipc ready >/dev/null 2>&1 && break; sleep .1; done
ipc ready >/dev/null || { tail -30 "$tmp/qs.log"; exit 1; }

if [[ ${1:-} != shots ]]; then
    echo "Prototype running (log: $tmp/qs.log). Close the window or press Ctrl+C to end."
    wait $pid || :
    exit 0
fi

out=$(realpath -m "${2:?output folder}")
mkdir -p "$out"
shot() {
    rm -f "$out/$1.png"
    ipc grab "$out/$1.png"
    for _ in {1..50}; do [[ -s $out/$1.png ]] && break; sleep .1; done
    sleep .3; echo "$out/$1.png"
}
step() { ipc "$@" >/dev/null; sleep "${PAUSE:-0.9}"; }

step style voidline normal
step intensity 0.5
# normal and wide window
step size 1180 800
step page home;     shot home-normal
step page styles;   shot styles-normal
step page colours;  shot colours-normal
step page displays; shot displays-normal
step page power;    shot power-normal
step page about;    shot about-normal
step size 1720 1000
step page home;     shot home-wide
step page styles;   shot styles-wide
step page colours;  shot colours-wide
step page displays; shot displays-wide
step page power;    shot power-wide
step page games;    sleep 2; shot games-wide
step page widgets; sleep 3; shot widgets-top
for p in windows network devices sound apps notifications input access account; do step page $p; sleep 2; shot $p-wide; done
step page about;    shot about-wide
# the same palette, low and high intensity
step page styles
step intensity 0.08; shot intensity-low
step intensity 0.95; shot intensity-high
step intensity 0.5
# search
step size 1180 800
step page about; step dark false; shot about-light; step dark true
ipc search "pill" >/dev/null; sleep 1; shot search
# another wallpaper, its second colour scheme, expressive style
step size 1720 1000
step page colours; sleep 1; step wall Bloom 1 expressive; sleep 1; shot colours-bloom
step page home;    shot home-bloom
# recorded drag
step size 1600 940
step page displays
frames=$tmp/frames; mkdir -p "$frames"
ipc demo "$frames"
for _ in {1..200}; do [[ $(ipc demoDone) == true ]] && break; sleep .2; done
sleep 1
ffmpeg -loglevel error -y -framerate 25 -i "$frames/f%04d.png" -vf "scale=1200:-2:flags=lanczos" -c:v libx264 -pix_fmt yuv420p "$out/drag-monitor.mp4"
ffmpeg -loglevel error -y -framerate 25 -i "$frames/f%04d.png" -vf "fps=20,scale=900:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128[p];[b][p]paletteuse=dither=bayer" "$out/drag-monitor.gif"
echo "$out/drag-monitor.mp4"; echo "$out/drag-monitor.gif"
grep -E 'WARN|ERROR|TypeError|ReferenceError' "$tmp/qs.log" | grep -v -e PowerProfiles -e 'host portal' -e 'built against Qt' | sort -u | head -40 || :
