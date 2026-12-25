#!/usr/bin/env bash
# Builds linux-wallpaperengine's library with Voidline's fixes for
# audio-reactive scenes, for exactly the version that is installed, and puts it
# in ~/.local/share/voidline/wallpaperengine. Nothing outside the home folder
# is changed: Voidline starts the installed renderer with this library first.
#
# installer/patches/linux-wallpaperengine-audio.patch:
# - sound analysis: float samples, Hann window, 64 bands from 40 Hz to 16 kHz
#   in decibels, 20 ms pieces (stock: 8 bit, 0-5.5 kHz, 100 ms);
# - SceneScript: scripts on effect values run (stock: only on position, scale,
#   angle, visibility), engine.registerAudioBuffers exists, modules load their
#   exports, init (value) is called, createScriptProperties () works and keeps
#   the defaults of addSlider () etc., setInterval/setTimeout find their scene,
#   and script errors are logged instead of dropped; engine.frametime is per
#   screen;
# - HDR scenes: float buffers and Wallpaper Engine's HDR bloom, so the HDR
#   settings (strength, scatter, iterations, threshold, smoothing, tint) and
#   layer brightness above 1 work (stock: 8-bit buffers, simple bloom with
#   fixed values, brightness ignored by most shaders);
# - layers whose parent is hidden are hidden too, like in Wallpaper Engine
#   (stock: drawn anyway; with working scripts they turned the whole picture);
# - "voidline: drawing" on stderr once the first frames are drawn.
# - With VOIDLINE_FRAMES set: the glass of the shell's desktop widgets,
#   drawn beneath them from <folder>/<screen>.glass, and when asked there a
#   small copy of each screen, ten times a second, for the clock's glass.
#
# Run again after the AUR package was updated; until then Voidline uses the
# stock library, since a library from another version may not fit.
set -euo pipefail

here=$(cd "$(dirname "$0")" && pwd)
patch=$here/patches/linux-wallpaperengine-audio.patch
build=${XDG_CACHE_HOME:-$HOME/.cache}/voidline/wallpaperengine-build
dest=$HOME/.local/share/voidline/wallpaperengine

version=$(pacman -Q linux-wallpaperengine-git 2>/dev/null) || { echo "linux-wallpaperengine-git is not installed." >&2; exit 1; }
commit=${version##*.}           # "linux-wallpaperengine-git r643.a0ddce58-1" -> a0ddce58-1
commit=${commit%-*}
for tool in git cmake make g++; do command -v "$tool" >/dev/null || { echo "Needs $tool." >&2; exit 1; }; done

mkdir -p "$build"
if [ ! -d "$build/src/.git" ]; then
    git clone https://github.com/Almamu/linux-wallpaperengine.git "$build/src"
fi
cd "$build/src"
git fetch --quiet origin || true
# Always from the plain source of that version, then the patch.
git checkout --quiet --force "$commit"
git submodule update --init --recursive
git apply "$patch"

cmake -B "$build/build" -S "$build/src" -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_INSTALL_PREFIX=/opt/linux-wallpaperengine -Wno-dev \
    -DCMAKE_CXX_FLAGS="-ffat-lto-objects -Wno-builtin-macro-redefined" \
    -DCMAKE_C_FLAGS="-Wno-builtin-macro-redefined"
cmake --build "$build/build" --target linux-wallpaperengine-lib -j "$(nproc)"

mkdir -p "$dest"
install -m755 "$(find "$build/build" -name 'liblinux-wallpaperengine-lib.so' -print -quit)" "$dest/liblinux-wallpaperengine-lib.so"
printf '%s\n' "$version" > "$dest/version"
echo "Built for $version in $dest. Reload Voidline to use it."
