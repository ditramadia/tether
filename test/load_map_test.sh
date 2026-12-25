#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")"
source ../tether.d/lib.sh

T="$(mktemp -d)" || exit 1
trap 'rm -rf "$T"' EXIT
TETHER_MAP_CONFIG="$T/map.conf"
failures=0

# check <expected exit> <expected text> <map contents>
check() {
    local want="$1" text="$2" map="$3" out rc=0
    printf '%s' "$map" >"$TETHER_MAP_CONFIG"
    out="$(load_map 2>&1 && printf '%s\n' "${TETHER_MAP[@]}")" || rc=$?
    if ((rc != want)) || [[ "$out" != *"$text"* ]]; then
        printf 'FAIL %q: want %s "%s", got %s "%s"\n' "$map" "$want" "$text" "$rc" "$out"
        failures=$((failures + 1))
    fi
}

check 2 "line 1:" $'a\n'                               # No |
check 2 "line 1:" $'a|\n'                              # No source
check 2 "line 1:" $'|A\n'                              # No target
check 2 "line 1:" $'a|A|\n'                            # Two |s
check 2 "line 1:" $'a|.\n'                             # Is .
check 2 "line 1:" $'a|..\n'                            # Is ..
check 2 "line 1:" $'a|/A\n'                            # Contains /
check 2 "line 1:" $'a|.tether\n'                       # Is .tether
check 2 "line 1:" $'a|../A\n'                          # Relative path
check 2 "line 1:" $'a|~/A\n'                           # Absolute path
check 2 "line 3:" $'a|A\nb|B\na|C\n'                   # Duplicate name
check 2 "line 0:" $''                                  # Empty map
check 0 "documents|Documents" $'documents|Documents\n' # Correct
check 0 "app-data|App Data" $' app-data | App Data \n' # Correct, spaces are trimmed

((failures == 0))
