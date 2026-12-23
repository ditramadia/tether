#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")"

T="$(mktemp -d)"
export HOME="$T/home" TARGET="$T/ssd" TETHER_TARGET="$T/ssd" TETHER_MAP="$T/map.conf"
mkdir -p "$HOME/Documents" "$T/ssd"
touch "$T/ssd/.backup-target"
printf 'documents\t~/Documents\n' >"$TETHER_MAP"
echo one >"$HOME/Documents/a.txt"
echo two >"$HOME/Documents/b.txt"

run() {
    echo "\$ tether $*"
    ../tether.sh "$@" 2>&1 | sed "s|$T||g; /^\.d/d"
    echo "exit=${PIPESTATUS[0]}"
}

run diff
run sync
mv "$HOME/Documents/b.txt" "$T/"
run diff
run sync
run diff
mv "$HOME/Documents/a.txt" "$T/"
run sync # empty source: must fail
