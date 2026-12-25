#!/usr/bin/env bash
# Simulated-input UI check of this checkout, invisible and isolated:
#
#   tests/ui-sim.sh OUTDIR [FILTER]
#
# Runs tests/ui-sim.qml in an offscreen Quickshell (QT_QPA_PLATFORM=offscreen):
# no window appears, no compositor is reached (Hyprland/Niri sockets are
# unset and hyprctl/niri are stubs), settings are a private copy, the
# voidlined socket points nowhere, the Bluetooth agent stays off, and tools
# that change the system (pkexec, sudo, rfkill, powerprofilesctl,
# brightnessctl, systemctl) are stubs that only log. FILTER limits the run to
# steps whose name contains it (page-about, widget-clock, chip-, wheel, game).
# Writes OUTDIR/report.txt and one PNG per step.
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(realpath -m "${1:?output folder}")
mkdir -p "$out"
rm -f "$out"/*.png "$out/report.txt"
tmp=$(mktemp -d)
dir=$tmp/voidline
cfg=$tmp/config
bin=$tmp/bin
mkdir -p "$cfg/voidline" "$bin"
cp -R shell "$dir"
cp tests/ui-sim.qml "$dir/shell.qml"
cp tests/ui-sim.js "$dir/ui-sim.js"
# Offscreen has no layer shell: in the copy, the one layer surface the
# services hold (the remote-access prompt) becomes a plain window.
python3 - "$dir/services/RemoteAccess.qml" <<'PY'
import re, sys
p = sys.argv[1]
s = open(p).read()
s = s.replace("PanelWindow {", "FloatingWindow {", 1)
s = re.sub(r"\n\s*(anchors \{ top: true[^\n]*|exclusiveZone:[^\n]*|WlrLayershell\.[^\n]*)", "", s)
open(p, "w").write(s)
PY
# No second pairing agent next to the live one.
sed -i 's/running: root.on \&\& !Backend.connected/running: false/' "$dir/services/Bt.qml"
user=${XDG_CONFIG_HOME:-$HOME/.config}/voidline
for f in config.json .widgets.json; do [[ -f $user/$f ]] && cp "$user/$f" "$cfg/voidline/$f"; done
# No second PipeWire filter chain.
[[ -f $cfg/voidline/config.json ]] && python3 - "$cfg/voidline/config.json" <<'EOF'
import json, sys
p = sys.argv[1]
c = json.load(open(p))
c["eqOn"] = False
c["noiseFilter"] = False
json.dump(c, open(p, "w"))
EOF
for t in hyprctl niri pkexec sudo rfkill powerprofilesctl brightnessctl systemctl pkill; do
    printf '#!/bin/sh\necho "%s $*" >> "%s/blocked.log"\nexit 1\n' "$t" "$tmp" > "$bin/$t"
    chmod +x "$bin/$t"
done
# gsettings may be read, not changed; the icon theme is a private copy.
printf '#!/bin/sh\ncase $1 in set|reset|reset-recursively) echo "gsettings $*" >> "%s/blocked.log"; exit 0 ;; esac\nexec /usr/bin/gsettings "$@"\n' "$tmp" > "$bin/gsettings"
chmod +x "$bin/gsettings"
data=$tmp/data
mkdir -p "$data/icons"
icons=${XDG_DATA_HOME:-$HOME/.local/share}/icons/Voidline
[[ -d $icons ]] && cp -R "$icons" "$data/icons/"
# The wallpapers are only read: link them.
mkdir -p "$data/voidline"
[[ -d ${XDG_DATA_HOME:-$HOME/.local/share}/voidline/wallpapers ]] && ln -s "${XDG_DATA_HOME:-$HOME/.local/share}/voidline/wallpapers" "$data/voidline/wallpapers"
trap 'rm -rf "$tmp"' EXIT
env -u HYPRLAND_INSTANCE_SIGNATURE -u NIRI_SOCKET -u WAYLAND_DISPLAY \
    PATH="$bin:$PATH" XDG_CONFIG_HOME="$cfg" XDG_DATA_HOME="$data" QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=rhi QSG_RHI_BACKEND=opengl \
    VOIDLINE_DAEMON_SOCKET="$tmp/none.sock" VOIDLINE_HOT_RELOAD=0 QS_NO_RELOAD_POPUP=1 \
    UI_SIM_OUT="$out" UI_SIM_ONLY="${2:-}" \
    timeout 1500 qs -p "$dir" >"$out/qs.log" 2>&1 || :
for d in ghostty yazi; do [[ -d $cfg/$d ]] && cp -r "$cfg/$d" "$out/"; done   # what the shell wrote for the terminal
[[ -d $data/icons/Voidline ]] && cp -R "$data/icons/Voidline" "$out/icons"     # and for the icons
[[ -f $tmp/blocked.log ]] && { echo "blocked system calls:"; sort -u "$tmp/blocked.log"; }
grep -E 'WARN|ERROR|TypeError|ReferenceError' "$out/qs.log" | grep -v -e PowerProfiles -e 'host portal' -e 'built against Qt' -e 'window masks' | sed 's/\x1b\[[0-9;]*m//g' | sort -u > "$out/warnings.txt" || :
[[ -f $out/report.txt ]] && grep -E '^(FAULT|FAIL|done)' "$out/report.txt" || { echo "no report"; tail -20 "$out/qs.log"; }
