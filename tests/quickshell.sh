#!/usr/bin/env bash
# Compile pages without instantiating hardware services. Also exercise two
# instances with a root config and a named config in an XDG path with spaces.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
socket=${WAYLAND_DISPLAY:?Wayland session required}
[[ $socket == /* ]] || socket=$XDG_RUNTIME_DIR/$socket
export HOME=$tmp XDG_RUNTIME_DIR="$tmp/run" XDG_CONFIG_HOME="$tmp/test config" QT_QPA_PLATFORM=wayland
unset NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE DISPLAY
export WAYLAND_DISPLAY=$socket
root=$XDG_CONFIG_HOME/quickshell
dir=$root/voidline
cleanup() {
    qs -p "$dir" kill >/dev/null 2>&1 || :
    qs -p "$root" kill >/dev/null 2>&1 || :
    rm -rf "$tmp"
}
trap cleanup EXIT
mkdir -p "$root" "$XDG_RUNTIME_DIR"
chmod 700 "$XDG_RUNTIME_DIR"
cp -R shell "$dir"
mv "$dir/shell.qml" "$dir/Entry.qml"
cat > "$root/shell.qml" <<'QML'
import Quickshell
import Quickshell.Io
ShellRoot { IpcHandler { target: "test"; function ping(): string { return "other" } } }
QML
cat > "$dir/shell.qml" <<'QML'
//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import QtQuick
ShellRoot {
    property string result: "ok"
    Component.onCompleted: {
        for (const f of ["Entry", "settings/WmPage", "settings/SettingsWindow", "settings/ColoursPage",
            "settings/InterfacePage", "settings/NetworkPage", "settings/BluetoothPage", "settings/SoundPage", "settings/TabletPage",
            "settings/AboutPage", "compositor/HyprlandBackend", "compositor/NiriBackend", "bar/Tray", "panels/Switcher"]) {
            const c = Qt.createComponent(Qt.resolvedUrl(f+".qml"))
            if (c.status !== Component.Ready) result += f + " " + c.errorString()
        }
    }
    IpcHandler { target: "test"; function ping(): string { return result } }
}
QML
for f in "$root" "$dir"; do
    qs -p "$f" >"$f/qs.log" 2>&1 &
    for _ in {1..50}; do
        if qs -p "$f" ipc call test ping > "$tmp/result" 2>/dev/null; then break; fi
        sleep .1
    done
    cat "$tmp/result"
    if [[ ! -s $tmp/result ]]; then tail -20 "$f/qs.log"; exit 1; fi
done
grep -qx ok "$tmp/result"
qs -p "$dir" kill
qs -p "$root" ipc call test ping | grep -x other
