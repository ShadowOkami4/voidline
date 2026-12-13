#!/usr/bin/env bash
# No host disks, firmware variables or block devices are attached.
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
prefix=${GRUB_PREFIX:-/usr}
out=$PWD
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
mkdir -p iso/boot/grub
cp -R "$repo/grub/voidline" iso/boot/grub/
cp "$prefix/share/grub/unicode.pf2" iso/boot/grub/
for mode in 800x600 1280x800 1920x1080 fallback; do
    size=$mode
    if [[ $mode == fallback ]]; then size=800x600; mv iso/boot/grub/voidline hidden; fi
    cat > iso/boot/grub/grub.cfg <<EOF
set gfxmode=$size,auto
insmod all_video
insmod png
insmod gfxmenu
if loadfont /boot/grub/unicode.pf2; then
    terminal_output gfxterm
    if [ -f /boot/grub/voidline/theme.txt ]; then
        set theme=/boot/grub/voidline/theme.txt
        export theme
    fi
fi
set timeout=30
menuentry 'Arch Linux' { halt; }
menuentry 'Windows Boot Manager' { halt; }
menuentry 'Arch Linux - recovery (fallback initramfs)' { halt; }
menuentry 'Arch Linux - previous long-term support kernel with extra diagnostics and verbose logging enabled' { halt; }
EOF
    grub-script-check iso/boot/grub/grub.cfg
    grub-mkrescue -d "$prefix/lib/grub/i386-pc" --themes='' --fonts='' --locales='' -o cd.iso iso >build.log 2>&1 || { tail build.log; exit 1; }
    { sleep 4; echo "screendump $tmp/menu.ppm"; sleep .3; echo 'sendkey down'; sleep .4; echo "screendump $tmp/windows.ppm"; sleep .3; echo quit; } |
        timeout 16 qemu-system-x86_64 -machine accel=kvm:tcg -m 256 -display none -nic none -vga std -cdrom cd.iso -monitor stdio >/dev/null
    magick menu.ppm "$out/menu-$mode.png"
    magick windows.ppm "$out/windows-$mode.png"
    test "$(magick identify -format '%wx%h' menu.ppm)" = "$size"
    if cmp -s menu.ppm windows.ppm; then exit 1; fi
    # A black GRUB error screen can change too. Check the focus tile.
    magick menu.ppm -format %c histogram:info:- > colors
    if [[ $mode == fallback ]]; then
        if grep -qi '#BBA4FF' colors; then exit 1; fi
    else
        grep -qi '#BBA4FF' colors
        # The official logo's turquoise orbit must also be visible.
        grep -qi '#5ED3DC' colors
    fi
done
