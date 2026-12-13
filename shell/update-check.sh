#!/bin/sh
# Machine-readable status for About. A failed check is never "up to date".
here=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P) || exit 1
state() { printf '@@%s\n' "$1"; exit 0; }
src=$(cat "$here/source.txt" 2>/dev/null) || state copied
[ -n "$src" ] || state copied
[ -d "$src" ] && cd "$src" || state missing
[ -f install.sh ] || state missing
if [ ! -e .git ]; then
    [ -s build.txt ] || state nogit
    printf '@@package %s\n' "$(head -n1 build.txt)"
    if cmp -s build.txt "$here/build.txt"; then echo '@@behind 0'; else echo '@@behind 1'; fi
    exit 0
fi
command -v git >/dev/null || state unknown
commit=$(git rev-parse --short HEAD) || state unknown
echo "@@commit $commit"
git symbolic-ref -q HEAD >/dev/null || state detached
branch=$(git rev-parse --symbolic-full-name '@{u}' 2>/dev/null) || state noupstream
case "$branch" in refs/remotes/*) ;; *) state noupstream ;; esac
export GIT_TERMINAL_PROMPT=0
timeout 20 git fetch --quiet 2>/dev/null || state offline
changes=$(git status --porcelain) || state unknown
[ -z "$changes" ] || echo '@@changed'
counts=$(git rev-list --left-right --count 'HEAD...@{u}') || state unknown
set -- $counts
[ "$#" = 2 ] || state unknown
[ "$1" = 0 ] || state local
echo "@@behind $2"
git log -6 --format='@@news %s' 'HEAD..@{u}' || state unknown
state ready
