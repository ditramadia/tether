#!/usr/bin/env bash
# load_map: which map.conf lines are accepted, and the error for each bad one
source "$(dirname "$0")/helpers.sh"

# This file calls load_map directly instead of running tether. lib.sh turns on
# set -e, which would stop the file at the first failed check, so turn it off.
source ../tether.d/lib.sh
set +e

# check <expected exit> <expected text> <map contents>
check() {
    local want="$1" text="$2" map="$3" out rc=0
    printf '%s' "$map" >"$TETHER_MAP_CONFIG"
    out="$(load_map 2>&1 && printf '%s\n' "${TETHER_MAP[@]}")" || rc=$?
    if ((rc != want)) || [[ "$out" != *"$text"* ]]; then
        fail "$(printf '%q' "$map"): want $want '$text', got $rc '$out'"
    fi
}

# Format
check 2 "$TETHER_MAP_CONFIG: line 1: no | delimiter" $'A\n'
check 2 "line 1: multiple | delimiters" $'a|A|\n'
check 2 "line 1: empty source" $'|a\n'
check 2 "line 1: empty target" $'A|\n'
check 2 "line 1: empty source" $' |a\n'
check 2 "line 1: empty target" $'A| \n'

# Source
check 2 "line 1: source is an absolute path" $'~A|a\n'
check 2 "line 1: source is an absolute path" $'/A|a\n'
check 2 "line 1: source has a .. component" $'..|a\n'
check 2 "line 1: source has a .. component" $'../A|a\n'
check 2 "line 1: source has a .. component" $'A/../B|a\n'
check 2 "line 1: source has a .. component" $'A/..|a\n'
check 2 "line 1: source is the whole home folder" $'.|a\n'

# Target
check 2 "line 1: target contains /" $'A|a/b\n'
check 2 "line 1: target contains /" $'A|/a\n'
check 2 "line 1: target contains /" $'A|../a\n'
check 2 "line 1: target is . or .." $'A|.\n'
check 2 "line 1: target is . or .." $'A|..\n'
check 2 "line 1: target is reserved" $'A|.tether\n'

# Whole map
check 2 "$TETHER_MAP_CONFIG: map config is empty" $''
check 2 "line 3: duplicate source" $'A|a\nB|b\nA|c\n'
check 2 "line 2: duplicate source" $'A|a\nA/|b\n'
check 2 "line 2: duplicate source" $'A/B|a\nA///B//|b\n'
check 2 "line 3: duplicate target" $'A|a\nB|b\nC|a\n'

# Accepted
check 0 "Documents|documents" $'Documents|documents\n'
check 0 "App Data|app-data" $' App Data | app-data \n'
check 0 "Work/notes|notes" $'Work/notes|notes\n'
check 0 "Work/notes|notes" $'Work//notes/|notes\n'
check 0 "A..old|a" $'A..old|a\n'
check 0 ".secrets|.secrets" $'.secrets|.secrets\n'
check 0 $'A|a\nB|b' $'A|a\nB|b'

check 0 "A|a" $'# comment\n\nA|a\n'
check 2 "line 3: no | delimiter" $'# comment\n\nA\n'
check 0 "A|a" $'A|a\r\n'
check 2 "line 1: source is an absolute path" $'//A|a\n'
