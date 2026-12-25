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
            "settings/AppsLookPage", "settings/DateTimePage", "settings/InterfacePage", "settings/NetworkPage", "settings/BluetoothPage", "settings/SoundPage", "settings/TabletPage",
            "settings/AboutPage", "settings/GamesPage", "settings/DisplayPage", "settings/GameLaunch", "services/GamingMode", "settings/DrivesPage", "services/Bt", "panels/ReloadNotice", "panels/LockScreen", "panels/QuickMenu", "bar/WindowButtons", "compositor/HyprlandBackend", "compositor/NiriBackend", "bar/Bar", "bar/Tray", "panels/AuthDialog", "panels/WorkspaceMenu", "panels/Switcher", "settings/PowerPage", "settings/PrintersPage", "settings/StylePage", "settings/DesktopChrome", "widgets/WallpaperView", "panels/Wallpaper", "services/Wallpapers", "services/EngineRenderer", "widgets/WallpaperVideo"]) {
            const c = Qt.createComponent(Qt.resolvedUrl(f+".qml"))
            if (c.status !== Component.Ready) result += f + " " + c.errorString()
        }
    }
    IpcHandler {
        target: "test"
        function ping(): string { return result }
        function scale(): string { return Quickshell.env("VOIDLINE_UI_SCALE") || "" }
    }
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
# Start the real wrapper over a running instance, as a scale change does.
mkdir -p "$XDG_CONFIG_HOME/voidline"
printf '{\n    "uiScale": 1.25\n}\n' > "$XDG_CONFIG_HOME/voidline/config.json"
sh "$dir/start.sh" >"$tmp/start.log" 2>&1 &
for _ in {1..70}; do
    if qs -p "$dir" ipc call test scale 2>/dev/null | grep -qx 1.25; then break; fi
    sleep .1
done
qs -p "$dir" ipc call test scale | grep -qx 1.25 || { tail "$tmp/start.log"; exit 1; }
qs -p "$dir" ipc call test ping | grep -qx ok
qs -p "$dir" kill
qs -p "$root" ipc call test ping | grep -x other
