#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
    echo "usage: tether mark <path> [name]" >&2
    exit 2
}

[[ $# -ge 1 && $# -le 2 ]] || usage

# --- Validate the path

path="$(realpath -e -- "$1" 2>/dev/null)" || die "no such path: $1"
[[ -d "$path" ]] || die "not a folder: $path"
[[ "$path" != *"|"* ]] || die "path contains |: $path"

# --- Choose the name: from the existing mark, else the argument, else the folder

marker="$path/.tether/name"
wanted="${2:-}"

if [[ -s "$marker" ]]; then
    name="$(<"$marker")"
    if [[ -n "$wanted" && "$wanted" != "$name" ]]; then
        die "$path is already marked as '$name'"
    fi
else
    name="${wanted:-$(basename -- "$path")}"
fi

valid_name "$name" || die "invalid name '$name': start with a letter or digit, then use only letters, digits, - and _"

# --- Look for conflicts before writing anything

load_targets
registered=no

for known in "${!TETHER_TARGETS[@]}"; do
    known_path="${TETHER_TARGETS[$known]}"

    if [[ "$known" == "$name" && "$known_path" == "$path" ]]; then
        registered=yes
    elif [[ "$known" == "$name" ]]; then
        die "name '$name' is already registered to $known_path in $TETHER_TARGETS_CONFIG"
    elif [[ "$known_path" == "$path" ]]; then
        die "$path is already registered as '$known' in $TETHER_TARGETS_CONFIG"
    fi
done

# --- Mark the drive first, then register it. If registering fails, running
# --- the same command again finishes the job.

if [[ ! -s "$marker" ]]; then
    mkdir -p -- "$path/.tether" || die "cannot create $path/.tether"
    echo "$name" >"$marker" || die "cannot write $marker"
    echo "Marked: $path"
fi

if [[ "$registered" == yes ]]; then
    echo "Already registered: $name -> $path"
    exit 0
fi

mkdir -p -- "$(dirname -- "$TETHER_TARGETS_CONFIG")"

# A hand-edited file may lack its final newline, which would join two lines
if [[ -s "$TETHER_TARGETS_CONFIG" && -n "$(tail -c 1 -- "$TETHER_TARGETS_CONFIG")" ]]; then
    echo >>"$TETHER_TARGETS_CONFIG"
fi

echo "$name|$path" >>"$TETHER_TARGETS_CONFIG" || die "cannot write $TETHER_TARGETS_CONFIG"
echo "Registered: $name -> $path"
