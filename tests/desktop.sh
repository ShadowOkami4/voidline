#!/usr/bin/env bash
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/tests" "$tmp/shell/compositor"
cp shell/compositor/Tasks.js "$tmp/shell/compositor/"
cp tests/tst_desktop.qml "$tmp/tests/"
# Isolate the handler from Quickshell's live theme and system services.
sed -e '/^import qs.core/d' -e 's/Theme.textTitle/18/g' shell/widgets/SettingsWheel.qml > "$tmp/tests/SettingsWheel.qml"
for scale in 0.75 1 1.5; do
    QT_QPA_PLATFORM=offscreen QT_SCALE_FACTOR=$scale /usr/lib/qt6/bin/qmltestrunner -input "$tmp/tests"
done
