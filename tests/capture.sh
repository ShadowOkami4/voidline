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
    printf '%s\n' "$4" > "$HOME/target"
    case "$CASE" in
        dismissed) exit 0 ;;
        symlink) rm -- "$4"; ln -s "keep this.png" "$4" ;;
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
# An action may be invoked from the notification centre long after the popup.
if grep -Eq 'timeout .*notify-send' "$tmp/shoot"; then exit 1; fi
for c in ok missing replaced symlink dismissed denied; do
    rm -f "$tmp/out" "$tmp/target"
    CASE=$c sh "$tmp/shoot" screen plain Delete Saved Deleted Failed
    target=$(cat "$tmp/target")
    [[ $target == "$tmp/Pictures/Screenshots/Screenshot "*".png" ]]
    case $c in
        ok) grep -qx Deleted "$tmp/out"; [[ ! -e $target ]] ;;
        dismissed) [[ ! -e $tmp/out && -f $target ]] ;;
        *) grep -qx Failed "$tmp/out" ;;
    esac
    case $c in
        replaced) grep -qx new "$target" ;;
        symlink) [[ -L $target ]] ;;
        denied) [[ -f $target ]] ;;
    esac
    [[ -e "$tmp/Pictures/Screenshots/keep this.png" ]]
    echo "$c passed"
done
