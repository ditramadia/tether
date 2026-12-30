# Shared setup and checks. Every test file loads this first, and gets its own
# temporary home folder and target, so the files don't depend on each other.
set -uo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")" || exit 1

T="$(mktemp -d)" || exit 1
SSD="$T/ssd"
export HOME="$T/home" TETHER_TARGET="$SSD" TETHER_MAP_CONFIG="$T/map.conf" TETHER_TARGETS_CONFIG="$T/targets.conf"

failures=0

# Runs by itself when a test file ends, also if it stops halfway
finish() {
    local code=$?
    rm -rf "$T"
    printf '\nFAIL=%s\n' "$failures"
    if ((failures > 0 || code != 0)); then
        exit 1
    fi
}
trap finish EXIT

fail() {
    echo "FAIL: $*" >&2
    ((failures++))
}

# run <expected exit code> <tether arguments>
#
# Exit codes:
# 0: synced or no differences
# 1: diff found differences
# 2: refused or an error
run() {
    local want=$1 got
    shift

    echo "\$ tether $*"
    ../tether.sh "$@" 2>&1 | sed "s|$T||g; /^\.d/d" | tee "$T/out"
    got=${PIPESTATUS[0]}

    ((got == want)) || fail "tether $*: expect exit=$want, got exit=$got"
}

# said <text>: the last run printed this text
said() {
    grep -qF -- "$1" "$T/out" || fail "expected output: $1"
}

# not_said <text>: the last run didn't print this text
not_said() {
    ! grep -qF -- "$1" "$T/out" || fail "unexpected output: $1"
}

# has_file <path> <expected content>
has_file() {
    if [[ ! -f "$1" ]]; then
        fail "missing file: ${1#"$T"}"
    elif [[ "$(<"$1")" != "$2" ]]; then
        fail "wrong content in ${1#"$T"}: expect '$2', got '$(<"$1")'"
    fi
}

# no_path <path>: nothing exists there
no_path() {
    [[ ! -e "$1" ]] || fail "should not exist: ${1#"$T"}"
}

# add_mark <folder>: mark a folder by hand, without using tether mark
add_mark() {
    mkdir -p "$1/.tether"
    echo test >"$1/.tether/name"
}

# fake_rsync <code>: make a fake rsync that runs this code. To use it, put
# PATH="$T/bin:$PATH" in front of run.
fake_rsync() {
    mkdir -p "$T/bin"
    printf '#!/bin/sh\n%s\n' "$1" >"$T/bin/rsync"
    chmod +x "$T/bin/rsync"
}

# Every test file starts with an empty ~/Documents, mapped to a marked target
mkdir -p "$HOME/Documents" "$SSD"
add_mark "$SSD"
echo 'Documents|documents' >"$TETHER_MAP_CONFIG"
