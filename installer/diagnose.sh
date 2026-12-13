#!/usr/bin/env bash
# No sudo, radio changes, file writes, input recording, names, MACs or titles.
set -u
export LC_ALL=C.UTF-8
state() {
    local state
    state=$(systemctl "$@" 2>/dev/null) || :
    printf '%s %s\n' "$*" "${state:-unknown}"
}
count() {
    local label=$1 regex=$2 output
    shift 2
    if output=$(timeout 8 "$@" 2>/dev/null); then
        printf '%s %s\n' "$label" "$(grep -Ec "$regex" <<< "$output" || :)"
    else printf '%s unavailable\n' "$label"; fi
}
echo "Kernel $(uname -r)"
for unit in bluetooth NetworkManager; do state is-active "$unit"; state is-enabled "$unit"; done
for unit in pipewire wireplumber pipewire-pulse opentabletdriver; do state --user is-active "$unit"; done
count 'Kernel controllers' '/hci[0-9]+$' find /sys/class/bluetooth -maxdepth 1
btctl=bluetoothctl
if ! command -v bluetoothctl >/dev/null && [[ -x $HOME/.local/lib/voidline/bluetoothctl ]]; then
    echo 'Bluetooth pairing agent: user-local fallback (install bluez-utils for system updates)'
    btctl="$HOME/.local/lib/voidline/bluetoothctl"
fi
count 'BlueZ controllers' '^Controller ' "$btctl" list
count 'BlueZ D-Bus service' '^org.bluez ' busctl --system --no-pager list
count 'Paired devices' 'Device [[:xdigit:]]{2}:' "$btctl" devices Paired
count 'Connected devices' 'Device [[:xdigit:]]{2}:' "$btctl" devices Connected
count 'Kernel radio/firmware warnings' 'Bluetooth|[Ff]irmware|btusb' journalctl -k -b -p warning --no-pager -q
rfkill -n -o TYPE,SOFT,HARD 2>/dev/null | awk '$1=="bluetooth" || $1=="wlan" {print "rfkill",$1,$2,$3}'
count 'ALSA cards' '^ *[0-9]+ ' cat /proc/asound/cards
count 'ALSA playback devices' '^card ' aplay -l
count 'PipeWire sinks' 'Audio/Sink' pw-cli ls Node
count 'Pulse-compatible sinks' '^[0-9]+' pactl list short sinks
count 'Bluetooth audio cards' 'Name: bluez_card' pactl list cards
count 'Default audio output' 'Audio/Sink' wpctl inspect @DEFAULT_AUDIO_SINK@
pactl list cards 2>/dev/null | awk '/Active Profile:/ {print "Profile",$3}' | tr -cd '[:alnum:] _+.:/\n-'
pactl list sinks 2>/dev/null | awk '/Active Port:/ {print "Port",$3}' | tr -cd '[:alnum:] _+.:/\n-'
count 'Kernel tablet modules' '^(wacom|hid_uclogic) ' cat /proc/modules
count 'Tablet event devices' '^ID_INPUT_TABLET=1' udevadm info --export-db
count 'OTD daemon processes' '^(otd-daemon|OpenTabletDrive)' ps -e -o comm=
count 'OTD artist modes' '[Aa]rtist' otd listoutputmodes
count 'External Polkit agent candidates' 'polkit.*agent|lxqt-policykit|mate-polkit' ps -e -o comm=
count 'Voidline instances' 'config_path' qs -p "${XDG_CONFIG_HOME:-$HOME/.config}/quickshell/voidline" list -j
if [[ -n ${NIRI_SOCKET:-} ]]; then
    niri msg -j outputs | jq '[.[]|.logical|{x,y,width,height,scale,transform}]'
    niri msg -j workspaces | jq '[.[]|{idx,is_active,internal:(.name=="minimized"),empty:(.active_window_id==null)}]'
    niri msg -j windows | jq '{windows:length, steam:map(select((.app_id//"")|test("steam";"i")))|length}'
elif [[ -n ${HYPRLAND_INSTANCE_SIGNATURE:-} ]]; then
    hyprctl -j monitors | jq '[.[]|{x,y,width,height,scale,transform}]'
    hyprctl -j devices | jq '{tablets:(.tablets|length)}'
    hyprctl -j clients -a | jq 'group_by(.mapped)|map({mapped:.[0].mapped,count:length,steam:map(select((.class//"")|test("steam";"i")))|length})'
else echo 'No compositor socket in this session'; fi
