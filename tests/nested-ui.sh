#!/usr/bin/env bash
# Requires Niri, Quickshell, zenity, jq and Pillow. Use a private session bus.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ${1:-} != --nested ]]; then
    exec dbus-run-session -- bash tests/nested-ui.sh --nested
fi
tmp=$(mktemp -d)
host=${WAYLAND_DISPLAY:?run in Wayland}
[[ $host == /* ]] || host=$XDG_RUNTIME_DIR/$host
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_RUNTIME_DIR=$tmp/run WAYLAND_DISPLAY=$host
unset NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE DISPLAY
mkdir -m700 "$XDG_RUNTIME_DIR"
trap 'if [[ -n ${probe:-} ]]; then kill "$probe" 2>/dev/null || :; fi; kill "$nested" 2>/dev/null || :; wait "$nested" 2>/dev/null || :; rm -rf "$tmp"' EXIT
printf 'input {\n focus-follows-mouse max-scroll-amount="33%%"\n}\n' > "$tmp/config.kdl"
niri -c "$tmp/config.kdl" > "$tmp/log" 2>&1 &
nested=$!
for _ in {1..50}; do
    for s in "$XDG_RUNTIME_DIR"/niri.*.sock; do if [[ -S $s ]]; then export NIRI_SOCKET=$s; break 2; fi; done
    sleep .1
done
[[ -S ${NIRI_SOCKET:-} ]] || { tail "$tmp/log"; exit 1; }
dir="$XDG_CONFIG_HOME/quickshell/voidline"
mkdir -p "$dir"
cp -R shell/. "$dir/"
cp tests/ui-probe.qml "$dir/shell.qml"
for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
    if [[ -S $socket ]]; then export WAYLAND_DISPLAY=$socket; break; fi
done
[[ $WAYLAND_DISPLAY == "$XDG_RUNTIME_DIR"/wayland-* ]]
export QT_SCALE_FACTOR=${QT_SCALE_FACTOR:-1.25}
qs -p "$dir" >"$tmp/qs.log" 2>&1 &
probe=$!
call() { qs -p "$dir" ipc call test "$@"; }
wait_for() {
    for _ in {1..80}; do
        if call info 2>/dev/null | jq -e "$1" >/dev/null; then return; fi
        sleep .1
    done
    tail "$tmp/qs.log"
    exit 1
}
shot() {
    sleep .4
    call controls > "$tmp/$1.json"
    niri msg action screenshot-screen --show-pointer=false --path "$tmp/$1.png"
    for _ in {1..40}; do [[ -s $tmp/$1.png ]] && return; sleep .1; done
    exit 1
}
niri msg action spawn -- zenity --info --text=Voidline
wait_for '.[5] and .[0:3]==[66,44,44]'
shot off
cat >>"$tmp/config.kdl" <<'KDL'
layer-rule {
    match namespace="^voidline-(bar|frame)$"
    background-effect {
        blur true
    }
}
KDL
niri validate -c "$tmp/config.kdl"
sleep .6
shot on
call change small
wait_for '.[4]==63 and .[0:3]==[59,37,37]'
shot small
call change big
wait_for '.[4]==63 and .[0:3]==[75,53,53]'
shot big
python - "$tmp" <<'PY'
from PIL import Image, ImageChops
from pathlib import Path
import os, sys, json
scale = float(os.environ['QT_SCALE_FACTOR'])
def box(*coords):
    return tuple(round(v * scale) for v in coords)
def load(name):
    return Image.open(Path(sys.argv[1]) / (name + '.png')).convert('RGB')
off, on = load('off'), load('on')
diff = ImageChops.difference(off, on)
assert not diff.crop(box(100, 45, 260, 65)).getbbox(), 'blur below the bar'
assert not diff.crop((100, on.height-round(26*scale), 260, on.height-round(8*scale))).getbbox(), 'blur above the frame'
for x,y in [(30,120), (58,180), (72,240), (24,300), (24,360)]:
    lo,hi = on.crop(box(x,y,x+20,y+20)).convert('L').getextrema()
    assert hi-lo > 100, ('slider glyph contrast', x,y,lo,hi)
# Inspect the ink inside each dot, excluding its antialiased outer edge.
for name in ['on','small','big']:
    image = load(name).convert('L')
    controls = json.loads((Path(sys.argv[1]) / (name + '.json')).read_text())
    assert len(controls) == 3, controls
    for x,y,w,h in controls:
        cx,cy = (x+w/2)*scale, (y+h/2)*scale
        radius = w*scale*0.41
        pixels = [(i+.5,j+.5) for i in range(int(cx-radius),int(cx+radius)+1)
                  for j in range(int(cy-radius),int(cy+radius)+1)
                  if (i+.5-cx)**2+(j+.5-cy)**2 < radius**2 and image.getpixel((i,j)) < 100]
        assert pixels, (name, 'missing symbol', x)
        for axis,center in zip(zip(*pixels),(cx,cy)):
            assert abs((min(axis)+max(axis))/2-center) <= 1.5, (name, 'off centre', x)
# The last step has no card. A previous blur layer must leave no trace.
for name in ['small','big']:
    image = load(name)
    assert image.crop(box(272,104,286,240)).getcolors(8), 'stale clock backdrop'
print('Bar geometry, buttons, blur, sliders and clock passed at scale', scale)
PY
