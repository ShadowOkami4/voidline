#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'chmod u+w "$tmp/Pictures/Screenshots" || :; rm -rf "$tmp"' EXIT
export HOME=$tmp PATH="$tmp:$PATH"
# shellcheck disable=SC2016
sed -n '/readonly property string shootScript: `/,/^`$/p' shell/services/Capture.qml | sed '1d;$d' > "$tmp/shoot"
# These variables belong to the fixture commands.
# shellcheck disable=SC2016
printf '#!/bin/sh\necho "$HOME/Pictures"\n' > "$tmp/xdg-user-dir"
# shellcheck disable=SC2016
printf '#!/bin/sh\necho image > "$1"\n' > "$tmp/grim"
# shellcheck disable=SC2016
printf '#!/bin/sh\ncat >/dev/null\n' > "$tmp/wl-copy"
cat > "$tmp/notify-send" <<'SH'
#!/bin/sh
if [ "$3" = -i ]; then
    case "$CASE" in
        missing) rm -- "$4" ;;
        replaced) mv "$4" "$4.old"; echo new > "$4" ;;
        denied) chmod 500 "$HOME/Pictures/Screenshots" ;;
    esac
    echo delete
else echo "$3" > "$HOME/out"; fi
SH
chmod +x "$tmp"/{notify-send,xdg-user-dir,grim,wl-copy}
mkdir -p "$tmp/Pictures/Screenshots"
touch "$tmp/Pictures/Screenshots/keep this.png"
for c in ok missing replaced denied; do
    CASE=$c sh "$tmp/shoot" screen plain Delete Saved Deleted Failed
    if [[ $c == ok ]]; then grep -qx Deleted "$tmp/out"; else grep -qx Failed "$tmp/out"; fi
    [[ -e "$tmp/Pictures/Screenshots/keep this.png" ]]
    echo "$c passed"
done
