#!/bin/sh
# Updates Voidline from the git folder it was installed from, then installs
# it again (install.sh restarts the shell). Started from Settings > About.
here=$(cd "$(dirname "$0")" && pwd)
src=$(cat "$here/source.txt" 2>/dev/null)
log=${XDG_CACHE_HOME:-$HOME/.cache}/voidline/update.log
mkdir -p "$(dirname "$log")"
fail() {
    notify-send -a Voidline -i voidline-settings "Voidline could not be updated" "$1  (details: $log)"
    exit 1
}
{
    echo "== $(date)"
    [ -n "$src" ] && [ -d "$src" ] || fail "The folder it was installed from is gone."
    cd "$src" || exit 1
    # A git checkout fetches the new version; a pacman package already has it.
    if [ -e .git ]; then
        git symbolic-ref -q HEAD >/dev/null || fail "Detached HEAD. Switch to a tracking branch first."
        git rev-parse --verify '@{u}' >/dev/null 2>&1 || fail "No upstream configured. Check the branch in Git."
        case "$(git rev-parse --symbolic-full-name '@{u}')" in
            refs/remotes/*) ;;
            *) fail "No remote tracking branch." ;;
        esac
        changes=$(git status --porcelain) || fail "Could not check the working tree."
        [ -z "$changes" ] || fail "Local changes present. Review them before updating."
        GIT_TERMINAL_PROMPT=0 timeout 60 git fetch --quiet || fail "Could not fetch the tracking branch."
        git merge-base --is-ancestor HEAD '@{u}' || fail "Local commits found. Review the branch first."
        git merge --ff-only '@{u}' || fail "Could not fast-forward the branch."
    elif [ ! -f build.txt ]; then
        fail "The folder it was installed from is not a git checkout."
    fi
    ./install.sh --refresh || fail "The installer stopped with an error."
} >> "$log" 2>&1 || exit 1
notify-send -a Voidline -i voidline-settings "Voidline updated" "Now at $(git -C "$src" log -1 --format=%h 2>/dev/null || cat "$src/build.txt")."
