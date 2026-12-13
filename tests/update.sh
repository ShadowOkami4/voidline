#!/usr/bin/env bash
# No network or live install. Only a disposable local remote and mock refresh.
set -euo pipefail
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp" XDG_CACHE_HOME="$tmp/cache" GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.invalid
cp shell/update{,-check}.sh "$tmp/"
cd "$tmp"
printf '#!/bin/sh\nexit 0\n' > notify-send
chmod +x notify-send
export PATH="$tmp:$PATH"
check() { local result; result=$(sh update-check.sh); grep -qx "@@$1" <<<"$result" || { echo "expected $1, got $result"; exit 1; }; }
check copied
echo "$tmp/source dir" > source.txt
check missing
mkdir "source dir"
touch "source dir/install.sh"
check nogit
echo 1 >"source dir/build.txt"
check 'package 1'
check 'behind 1'
echo 1 >build.txt
check 'behind 0'
git init -q -b main upstream
printf '#!/bin/sh\ntouch "$HOME/refreshed"\n' > upstream/install.sh
chmod +x upstream/install.sh
git -C upstream add install.sh
git -C upstream commit -qm base
git clone -q upstream clone
echo "$tmp/clone" >source.txt
check ready
check 'behind 0'
git -C clone switch -q --detach
check detached
git -C clone switch -q main
git -C clone branch --unset-upstream
check noupstream
git -C clone branch --set-upstream-to=origin/main >/dev/null
git -C clone remote set-url origin "$tmp/missing"
check offline
git -C clone remote set-url origin "$tmp/upstream"
git -C upstream commit -q --allow-empty -m 'release'
check 'behind 1'
echo keep > clone/local
check changed
if sh update.sh; then exit 1; fi
[[ ! -e refreshed && $(cat clone/local) == keep ]]
mv clone/local saved
sh update.sh
[[ -e refreshed ]]
check 'behind 0'
git -C clone commit -q --allow-empty -m local
check local
echo 'Update source checks passed'
