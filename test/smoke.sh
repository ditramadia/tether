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
printf 'Documents|documents\n' >"$TETHER_MAP_CONFIG"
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

fail() {
    echo "FAIL: $*" >&2
    ((failures++))
}

# has_file <path> <expected content>
has_file() {
    if [[ ! -f "$1" ]]; then
        fail "missing file: ${1#"$T"}"
    elif [[ "$(<"$1")" != "$2" ]]; then
        fail "wrong content in ${1#"$T"}: expect '$2', got '$(<"$1")'"
    fi
}

# no_path <path>
no_path() {
    [[ ! -e "$1" ]] || fail "should not exist: ${1#"$T"}"
}

SSD="$TETHER_TARGET"

run 1 diff                       # src has a.txt and b.txt while target doesn't
no_path "$SSD/documents"         # diff never writes
run 0 sync                       # a.txt and b.txt gets copied to target
has_file "$SSD/documents/a.txt" one
has_file "$SSD/documents/b.txt" two
mv "$HOME/Documents/b.txt" "$T/" # delete b.txt from src
run 1 diff                       # src has only a.txt while target has both
has_file "$SSD/documents/b.txt" two
run 0 sync                       # b.txt gets deleted from target
has_file "$SSD/documents/a.txt" one
no_path "$SSD/documents/b.txt"
trashed=("$SSD"/.trash/*/documents/b.txt)
has_file "${trashed[0]}" two     # and is kept in the trash
run 0 diff                       # src and target has only a.txt
mv "$HOME/Documents/a.txt" "$T/" # delete a.txt from src
run 2 sync                       # src is empty
has_file "$SSD/documents/a.txt" one

echo "fail=$failures"
exit $((failures > 0 ? 1 : 0))
