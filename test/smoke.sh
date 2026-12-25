#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")"

# Error codes
# 0: Synced or no differences
# 1: diff found differences
# 2: Refused, or an error

T="$(mktemp -d)" || exit 1
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" TETHER_TARGET="$T/ssd" TETHER_MAP_CONFIG="$T/map.conf"
mkdir -p "$HOME/Documents" "$T/ssd"
touch "$T/ssd/.backup-target"
printf 'documents|Documents\n' >"$TETHER_MAP_CONFIG"
echo one >"$HOME/Documents/a.txt"
echo two >"$HOME/Documents/b.txt"

failures=0
run() {
    local want=$1
    shift

    echo "\$ tether $*"
    ../tether.sh "$@" 2>&1 | sed "s|$T||g; /^\.d/d"

    got=${PIPESTATUS[0]}

    if ((got != want)); then
        echo "FAIL: expect exit=$want, got exit=$got" >&2
        ((failures++))
    fi
}

run 1 diff                       # src has a.txt and b.txt while target doesn't
run 0 sync                       # a.txt and b.txt gets copied to src
mv "$HOME/Documents/b.txt" "$T/" # delete b.txt from src
run 1 diff                       # src has only a.txt while target has both
run 0 sync                       # b.txt gets deleted from target
run 0 diff                       # src and target has only a.txt
mv "$HOME/Documents/a.txt" "$T/" # delete a.txt from src
run 2 sync                       # src is empty

echo "fail=$failures"
exit $((failures > 0 ? 1 : 0))
