#!/usr/bin/env bash
# Nested client, never --session. Run under dbus-run-session.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
host=${WAYLAND_DISPLAY:?run in Wayland}
[[ $host == /* ]] || host=$XDG_RUNTIME_DIR/$host
export HOME=$tmp XDG_CONFIG_HOME=$tmp/config XDG_RUNTIME_DIR=$tmp/run WAYLAND_DISPLAY=$host
export XDG_STATE_HOME=$tmp/state GSETTINGS_BACKEND=memory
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
cat > "$dir/shell.qml" <<'QML'
import Quickshell
import Quickshell.Io
import QtQuick
import qs.compositor
import qs.bar
import qs.panels
ShellRoot {
    Item {
        width: 1400; height: 900
        TaskList { id: bar }
        TaskList { id: dock; indicator: "dot" }
        Switcher { id: overview; open: true }
    }
    Workspaces { id: dots; outputName: Compositor.focusedOutput }
    IpcHandler {
        target: "test"
        function views(): string {
            function ids(row) {
                return row.children.filter(c => c.modelData?.id != null).map(c => c.modelData.id)
            }
            return JSON.stringify([ids(bar), ids(dock), overview.shown.map(w => w.id)])
        }
        function outputs(): string {
            const b = Compositor.backend
            const saved = b.rawWorkspaces
            b.rawWorkspaces = [
                {id:41,idx:2,output:"A",is_active:false},
                {id:71,idx:1,output:"B",name:"minimized",is_active:true},
                {id:99,idx:1,output:"A",name:"art",is_active:true},
                {id:83,idx:2,output:"B",is_active:false}
            ]
            const result = JSON.stringify(["A","B"].map(o=>b.workspacesFor(o).map(w=>w.id)))
            b.rawWorkspaces = saved
            return result
        }
        function label(): string { return dots.name }
        function state(): string { return JSON.stringify(dots.list.map(w=>[w.id,w.index,w.active,w.occupied])) }
        function desktop(): void { Compositor.showDesktop() }
        function toggle(): void { Compositor.toggleMinimize() }
        function park(id: int): void { Compositor.minimize(id) }
        function restore(id: int): void { Compositor.restore(id) }
        function snap(id: int): void { Compositor.snap(id,{x:0,y:0,w:0.5,h:1}) }
        function fill(id: int): void { Compositor.toggleMaximize(id) }
        function focus(id: int): void { Compositor.focusWorkspace(dots.list.find(w=>w.id===id)) }
        function close(id: int): void { Compositor.closeWindow(id) }
    }
}
QML
for socket in "$XDG_RUNTIME_DIR"/wayland-*; do
    if [[ -S $socket ]]; then export WAYLAND_DISPLAY=$socket; break; fi
done
qs -p "$dir" >"$tmp/qs.log" 2>&1 &
probe=$!
call() { qs -p "$dir" ipc call test "$@"; }
check() {
    local expected actual
    for _ in {1..50}; do
        expected=$(niri msg -j workspaces | jq -c --argjson count "$1" '
            if length == $count and (max_by(.idx).active_window_id == null)
            then sort_by(.idx) | map(select(.name!="minimized")|[.id,.idx,.is_active,(.active_window_id!=null)]) else null end')
        actual=$(call state 2>/dev/null || :)
        if [[ $expected != null && $expected == "$actual" ]]; then echo "bar=$actual"; return; fi
        sleep .1
    done
    echo "Expected $expected, got $actual"; tail "$tmp/qs.log"; return 1
}
# Keep Super+Tab open across changes and compare each view by ID.
check_views() {
    local expected actual
    for _ in {1..30}; do
        expected=$(niri msg -j windows | jq -c 'map(.id) | sort')
        actual=$(call views)
        if jq -e --argjson ids "$expected" 'all(.[]; sort == $ids)' <<<"$actual" >/dev/null; then return; fi
        sleep .1
    done
    echo "Expected $expected, views $actual"; return 1
}
check 1
check_views
[[ $(call outputs) == "[[99,41],[83]]" ]]
niri msg action spawn -- zenity --info --text=Voidline
check 2
id=$(niri msg -j windows | jq -r '.[0].id')
call snap "$id"
sleep .7
niri msg -j windows | jq -e '.[0].is_floating'
call fill "$id"
sleep .5
niri msg -j windows | jq -e '.[0].is_floating == false'
niri msg action set-workspace-name --workspace 1 art
for _ in {1..20}; do [[ $(call label) == art ]] && break; sleep .1; done
[[ $(call label) == art ]]
second=$(niri msg -j workspaces | jq 'max_by(.idx).id')
call focus "$second"
sleep .4
niri msg -j workspaces | jq -e --argjson id "$second" 'any(.[];.is_focused and .id==$id)'
niri msg action spawn -- zenity --info --text=Second
check 3
niri msg action move-workspace-to-index 1
check 3
other=$(niri msg -j windows | jq --argjson id "$id" '.[]|select(.id!=$id)|.id')
call park "$other"
sleep .6
niri msg -j workspaces | jq -e --argjson id "$other" 'any(.[];.name=="minimized" and .active_window_id==$id)'
check 4
check_views
call restore "$other"
sleep .6
niri msg -j windows |jq -e --argjson id "$other" 'any(.[];.id==$id and .is_focused)'
# Leave the other window parked while visiting the empty workspace.
call toggle
sleep .5
niri msg -j workspaces | jq -e --argjson id "$other" 'any(.[];.name=="minimized" and .active_window_id==$id)'
niri msg action focus-window --id "$id"
sleep .4
call desktop
sleep .4
niri msg -j workspaces | jq -e 'any(.[];.is_focused and .active_window_id==null and .name!="minimized")'
call desktop
sleep .4
niri msg -j windows | jq -e --argjson id "$id" 'any(.[];.id==$id and .is_focused)'
call toggle
sleep .5
niri msg -j windows | jq -e --argjson id "$other" 'any(.[];.id==$id and .is_focused)'
check_views
call close "$other"
sleep .4
check_views
call close "$id"
for _ in {1..30}; do
    if niri msg -j windows | jq -e 'length==0' >/dev/null; then check_views; exit 0; fi
    sleep .1
done
exit 1
