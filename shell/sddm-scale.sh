#!/bin/sh
# Set the size of the Voidline login screen (SDDM): scale= in the theme's
# theme.conf.user, which SDDM reads over theme.conf. Called only through
# pkexec from Settings > Styles > Shell screens, with a percentage.
set -eu
theme=/usr/share/sddm/themes/voidline
case "${1:-}" in
    ''|*[!0-9]*) echo "Give the size in percent." >&2; exit 2 ;;
esac
[ "$1" -ge 50 ] && [ "$1" -le 200 ] || { echo "The size must be between 50 and 200 %." >&2; exit 2; }
[ -d "$theme" ] || { echo "The Voidline login screen is not installed." >&2; exit 3; }
scale=$(awk -v p="$1" 'BEGIN { printf "%.2f", p / 100 }')
printf '[General]\nscale=%s\n' "$scale" > "$theme/theme.conf.user.new"
chmod 644 "$theme/theme.conf.user.new"
mv -f "$theme/theme.conf.user.new" "$theme/theme.conf.user"
