#!/usr/bin/env bash
# Detection fixtures only. No privileges or actual system paths.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME=$tmp
mkdir -p "$tmp/boot/grub" "$tmp/sys/firmware/efi" "$tmp/etc"
cp -R installer "$tmp/"
cp install.sh "$tmp/"
sed -i "s|/boot/|$tmp/boot/|g;s|/efi/EFI/|$tmp/efi/EFI/|g;s|/sys/firmware/|$tmp/sys/firmware/|g" "$tmp/installer/desktop.sh"
bash "$tmp/install.sh" --dry-run niri > "$tmp/log"
grep -q 'UEFI .* unknown .* Windows unknown' "$tmp/log"
echo 'menuentry "Windows Boot Manager" {}' > "$tmp/boot/grub/grub.cfg"
cp "$tmp/boot/grub/grub.cfg" "$tmp/keep"
bash "$tmp/install.sh" --dry-run both > "$tmp/log"
grep -q 'GRUB files present.*Windows detected' "$tmp/log"
cmp "$tmp/keep" "$tmp/boot/grub/grub.cfg"
echo 'Non-GRUB and dual-boot detection passed'
