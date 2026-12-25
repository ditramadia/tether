#!/usr/bin/env bash
set -euo pipefail

require_target() {
    TETHER_TARGET="${TETHER_TARGET:-/media/franktendang/ditra-ssd}"

    if [[ ! -d "$TETHER_TARGET" ]]; then
        echo "Error: Target mount not found at '$TETHER_TARGET'" >&2
        exit 2
    fi

    if [[ ! -f "$TETHER_TARGET/.backup-target" ]]; then
        echo "Error: No mark found at '$TETHER_TARGET'" >&2
        exit 2
    fi
}

load_map() {
    TETHER_MAP_CONFIG="${TETHER_MAP_CONFIG:-$HOME/.config/tether/map.conf}"
    TETHER_MAP=()

    if [[ ! -f "$TETHER_MAP_CONFIG" ]]; then
        echo "Error: Map file not found at '$TETHER_MAP_CONFIG'" >&2
        exit 2
    fi

    while IFS= read -r line || [[ -n "$line" ]]; do
        # Strip trailing CR if the file was edited on Windows
        line="${line%$'\r'}"

        # Trim leading whitespace for comment/blank checks
        trimmed="${line#"${line%%[![:space:]]*}"}"

        # Skip empty lines and // or # comments
        [[ -z "$trimmed" || "$trimmed" == //* || "$trimmed" == \#* ]] && continue

        # Require a bar delimiter
        if [[ "$trimmed" != *\|* ]]; then
            continue
        fi

        TETHER_MAP+=("$trimmed")

    done <"$TETHER_MAP_CONFIG"
}

transfer() {
    local mode="${1:-diff}"

    stamp="$(date +%Y%m%d-%H%M%S)"
    verb="Comparing"

    local -a opts=(-a -i --delete --backup)

    case "$mode" in
    diff)
        verb="Comparing"
        opts+=(-n)
        ;;
    sync)
        verb="Syncing"
        ;;
    esac

    status=0
    for pair in "${TETHER_MAP[@]}"; do
        src="${pair##*|}"
        name="${pair%%|*}"
        src_dir="$HOME/$src"
        target_dir="$TETHER_TARGET/$name"
        trash_dir="$TETHER_TARGET/.trash/$stamp/$name"
        opts+=(--backup-dir="$trash_dir")

        if [[ ! -d "$src_dir" || -z "$(ls -A "$src_dir")" ]]; then
            echo "Error: source is missing or empty: $src_dir" >&2
            exit 2
        fi

        echo "$verb $src_dir -> $target_dir"

        local out rc=0
        out="$(rsync "${opts[@]}" "$src_dir/" "$target_dir/")" || rc=$?

        if ((rc != 0)); then
            status=2
        elif [[ "$mode" == diff && -n "$out" && "$status" -eq 0 ]]; then
            status=1
        fi

        echo "$out"
    done

    return "$status"
}
