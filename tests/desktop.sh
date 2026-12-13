#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tests" "$tmp/shell/compositor"
cp shell/compositor/Tasks.js "$tmp/shell/compositor/"
cp tests/tst_desktop.qml "$tmp/tests/"
cp shell/widgets/SettingsWheel.qml "$tmp/tests/"
sed -e '/^import qs.core/d' -e 's/Theme.primary/"blue"/g;s/Theme.inkMuted/"gray"/g;s/Theme.surfaceContainerLow/"white"/g' shell/widgets/SettingsScrollBar.qml > "$tmp/tests/SettingsScrollBar.qml"
for scale in 0.75 1 1.5; do
    QT_QPA_PLATFORM=offscreen QT_SCALE_FACTOR=$scale /usr/lib/qt6/bin/qmltestrunner -input "$tmp/tests"
done
