#!/usr/bin/env bash
# Drive the actual bind generator in an isolated Quickshell config.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
export HOME=$tmp XDG_RUNTIME_DIR=$tmp/run XDG_CONFIG_HOME="$tmp/test config" QT_QPA_PLATFORM=offscreen
unset NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE DISPLAY WAYLAND_DISPLAY
dir=$XDG_CONFIG_HOME/quickshell/voidline
trap 'qs -p "$dir" kill >/dev/null 2>&1 || :; rm -rf "$tmp"' EXIT
mkdir -p "$dir" "$XDG_RUNTIME_DIR" "$XDG_CONFIG_HOME/hypr"
chmod 700 "$XDG_RUNTIME_DIR"
{
    cat <<'QML'
import QtQuick
import Quickshell
import Quickshell.Io
ShellRoot {
    property var config: ({keybinds: ["toggleMinimize=SUPER+M", "showDesktop=SUPER+D"], tabletMode:false, tabletScreen:"DP-1",
        hyprland:{}, niri:{focusScroll:33,columnWidth:0.5,centerColumn:"never",hideTitleBars:true}})
    property var d: ({border:2,borderAngle:45,borderOthersAngle:90,gaps:8,rounding:14,animations:true,focusFollowsMouse:true,pointerSpeed:0,kbLayout:"us"})
    property string borderMode: "custom"
    property var borderList: ["123456", "ff00ff", "abcdef"]
    property var othersList: ["223344"]
    property bool managed: true
    property string niriCursor: ""
    property var places: ({})
    property var displays: []
    property var niriUser: ({text:()=>""})
    property var lang: ({t:s=>s})
    QtObject { id: gamingMode; property bool active: false }
QML
    sed -n '/^    id: root/,$p' shell/services/Keybinds.qml | sed '$d;s/\bConfig\./config./g;s/\bLang\./lang./g'
    sed -n '/^    function clamp(/p;/^    function word(/p;/^    function niri() {/,/^    }/p' shell/services/WmConfig.qml |
        sed 's/\bConfig\./config./g;s/\bGamingMode\./gamingMode./g;s/function niri()/function settingsNiri()/'
    cat <<'QML'
    IpcHandler {
        target: "render"
        function kdl(): string { return root.settingsNiri() + root.niri() }
        function changed(): string {
            d.gaps = 12
            return root.settingsNiri()
        }
        function inherited(): string {
            config.niri.focusScroll = -1
            niriUser = {text:()=>'input { focus-follows-mouse max-scroll-amount="33%"; }'}
            return root.settingsNiri()
        }
        function unmanaged(): string { managed = false; return root.settingsNiri() }
        function lua(): string { return root.hyprland() }
    }
}
QML
} > "$dir/shell.qml"
qs -p "$dir" > "$tmp/log" 2>&1 &
for _ in {1..40}; do
    if qs -p "$dir" ipc call render kdl > "$tmp/wm.kdl" 2>/dev/null; then break; fi
    sleep .1
done
[[ -s $tmp/wm.kdl ]] || { tail "$tmp/log"; exit 1; }
grep -q 'max-scroll-amount="33%"' "$tmp/wm.kdl"
grep -q 'map-to-output "DP-1"' "$tmp/wm.kdl"
grep -q '"qs" "-p"' "$tmp/wm.kdl"
[[ $(grep -c toggleMinimize "$tmp/wm.kdl") == 1 ]]
[[ $(grep -c showDesktop "$tmp/wm.kdl") == 1 ]]
grep -q 'active-gradient from="#123456" to="#abcdef" angle=45' "$tmp/wm.kdl"
grep -q 'inactive-color "#223344"' "$tmp/wm.kdl"
niri validate -c "$tmp/wm.kdl"
qs -p "$dir" ipc call render changed > "$tmp/changed.kdl"
grep -q 'max-scroll-amount="33%"' "$tmp/changed.kdl"
grep -q 'gaps 12' "$tmp/changed.kdl"
for mode in inherited unmanaged; do
    qs -p "$dir" ipc call render "$mode" > "$tmp/$mode.kdl"
    ! grep -q focus-follows-mouse "$tmp/$mode.kdl" || exit 1
    niri validate -c "$tmp/$mode.kdl"
done
qs -p "$dir" ipc call render lua > "$XDG_CONFIG_HOME/hypr/hyprland.lua"
grep -q 'qs -p' "$XDG_CONFIG_HOME/hypr/hyprland.lua"
Hyprland --verify-config -c "$XDG_CONFIG_HOME/hypr/hyprland.lua"
