#!/usr/bin/env bash
# Screenshots of Settings pages from this checkout, without touching the
# running shell or your settings: a separate Quickshell instance loads only
# the Settings window, with a private copy of config.json.
#
#   tests/page-shot.sh OUTDIR < steps
#
# One step per line:
#   page ID              open a page (ids from shell/settings/Pages.qml)
#   size W H             window size
#   set PROP JSON        sample data on the loaded page
#   call FN JSON-ARRAY   call a page function
#   config KEY JSON      change a setting in the private copy
#   wait SECONDS
#   shot NAME [full]     save OUTDIR/NAME.png (full: the whole page, scrolled or not)
set -euo pipefail
cd "$(dirname "$0")/.."
out=$(realpath -m "${1:?output folder}")
mkdir -p "$out"
tmp=$(mktemp -d)
dir=$tmp/voidline
cfg=$tmp/config
mkdir -p "$cfg/voidline"
cp -R shell "$dir"
cp tests/page-shot.qml "$dir/shell.qml"
user_config=${XDG_CONFIG_HOME:-$HOME/.config}/voidline/config.json
[[ -f $user_config ]] && cp "$user_config" "$cfg/voidline/config.json"
XDG_CONFIG_HOME=$cfg QS_NO_RELOAD_POPUP=1 VOIDLINE_HOT_RELOAD=0 qs -p "$dir" >"$tmp/qs.log" 2>&1 &
pid=$!
trap 'kill $pid 2>/dev/null || :; wait $pid 2>/dev/null || :; rm -rf "$tmp"' EXIT
ipc() { qs -p "$dir" ipc call shot "$@"; }
for _ in {1..100}; do ipc ready >/dev/null 2>&1 && break; sleep .1; done
ipc ready >/dev/null || { tail -20 "$tmp/qs.log"; exit 1; }
# qs ipc splits arguments at spaces; JSON travels base64 encoded.
b64() { printf %s "$1" | base64 -w0; }
settle() { for _ in {1..40}; do [[ $(ipc ready) == yes ]] && break; sleep .1; done; sleep "${1:-1.2}"; }
while read -r cmd a b rest; do
    case $cmd in
        ''|'#'*) ;;
        page) ipc page "$a"; settle ;;
        size) ipc size "$a" "$b"; sleep .6 ;;
        set) r=$(ipc set "$a" "$(b64 "$b${rest:+ $rest}")" 2>&1); [[ $r == ok ]] || echo "set $a: $r" >&2 ;;
        call) r=$(ipc call "$a" "$(b64 "$b${rest:+ $rest}")" 2>&1); [[ $r == ok ]] || echo "call $a: $r" >&2 ;;
        config) ipc config "$a" "$(b64 "$b${rest:+ $rest}")" ;;
        wait) sleep "$a" ;;
        shot)
            rm -f "$out/$a.png"
            ipc grab "$out/$a.png" "$([[ $b == full ]] && echo true || echo false)"
            for _ in {1..50}; do [[ -s $out/$a.png ]] && break; sleep .1; done
            # Saving a tall page takes a moment: wait until the size settles.
            last=-1
            for _ in {1..50}; do size=$(stat -c %s "$out/$a.png" 2>/dev/null || echo 0); [[ $size == "$last" && $size -gt 0 ]] && break; last=$size; sleep .2; done
            [[ -s $out/$a.png ]] && echo "$out/$a.png" || echo "FAILED $a" ;;
        *) echo "unknown step: $cmd" >&2 ;;
    esac
done
grep -E 'WARN|ERROR|TypeError|ReferenceError' "$tmp/qs.log" | grep -v -e PowerProfiles -e 'host portal' -e 'built against Qt' | sort -u | head -30 || :
