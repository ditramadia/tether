#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
    echo "usage: tether switch [name]" >&2
    exit 2
}

[[ $# -le 1 ]] || usage
load_targets

# --- Without a name: list the targets

if [[ $# -eq 0 ]]; then
    if ((${#TETHER_TARGETS[@]} == 0)); then
        echo "No targets yet, run: tether mark <path>"
        exit 0
    fi

    for name in $(printf '%s\n' "${!TETHER_TARGETS[@]}" | sort); do
        star=" "
        if [[ "$name" == "$TETHER_CURRENT" ]]; then
            star="*"
        fi
        echo "$star $name -> ${TETHER_TARGETS[$name]}"
    done
    exit 0
fi

# --- With a name: make it the current target

name="$1"
if ! valid_name "$name" || [[ -z "${TETHER_TARGETS[$name]:-}" ]]; then
    die "unknown target '$name', to list them run: tether switch"
fi
path="${TETHER_TARGETS[$name]}"

echo "$name" >"$TETHER_CURRENT_FILE" || die "cannot write $TETHER_CURRENT_FILE"
echo "Switched to: $name -> $path"

if [[ ! -d "$path" ]]; then
    echo "Note: $path is not there right now. Plug in the drive before you sync."
fi
