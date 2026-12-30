#!/usr/bin/env bash
set -euo pipefail

# die <message>: print an error and exit with code 2
die() {
    printf 'Error: %s\n' "$*" >&2
    exit 2
}

# --- Map

map_error() {
    die "$TETHER_MAP_CONFIG: line $1: $2"
}

load_map() {
    TETHER_MAP_CONFIG="${TETHER_MAP_CONFIG:-$HOME/.config/tether/map.conf}"
    TETHER_MAP=()

    if [[ ! -f "$TETHER_MAP_CONFIG" ]]; then
        die "Map file not found at '${TETHER_MAP_CONFIG}'"
    fi

    local -A seen_source=() seen_target=()
    local n=0 line trimmed source target
    while IFS= read -r line || [[ -n "$line" ]]; do
        n=$((n + 1))

        # Strip trailing CR if the file was edited on Windows
        line="${line%$'\r'}"

        # Trim leading whitespace for comment/blank checks
        trimmed="${line#"${line%%[![:space:]]*}"}"

        # Skip empty lines and # comments
        [[ -z "$trimmed" || "$trimmed" == \#* ]] && continue

        [[ "$trimmed" != *\|* ]] && map_error "$n" "no | delimiter"
        [[ "$trimmed" == *"|"*"|"* ]] && map_error "$n" "multiple | delimiters"

        source="${trimmed%%|*}"
        target="${trimmed##*|}"

        read -r source <<<"$source"
        read -r target <<<"$target"

        [[ -z "$source" ]] && map_error "$n" "empty source"
        [[ -z "$target" ]] && map_error "$n" "empty target"

        [[ "$source" == "~"* || "$source" == "/"* ]] && map_error "$n" "source is an absolute path"

        # Normalize slashes so that A, A/ and A//B, A/B count as duplicates
        while [[ "$source" == *//* ]]; do source="${source//\/\///}"; done
        source="${source%/}"

        [[ "/$source/" == */../* ]] && map_error "$n" "source has a .. component"
        [[ "$source" == "." ]] && map_error "$n" "source is the whole home folder"
        [[ "/$source/" == */./* ]] && map_error "$n" "source has a . component"

        [[ "$target" == */* ]] && map_error "$n" "target contains /"
        [[ "$target" == "." || "$target" == ".." ]] && map_error "$n" "target is . or .."
        [[ "$target" == ".tether" || "$target" == ".trash" || "$target" == ".backup-target" ]] && map_error "$n" "target is reserved"

        [[ -n "${seen_source[$source]:-}" ]] && map_error "$n" "duplicate source"
        [[ -n "${seen_target[$target]:-}" ]] && map_error "$n" "duplicate target"

        seen_source["$source"]=1
        seen_target["$target"]=1
        TETHER_MAP+=("$source|$target")

    done <"$TETHER_MAP_CONFIG"

    if ((${#TETHER_MAP[@]} == 0)); then
        die "$TETHER_MAP_CONFIG: map config is empty"
    fi

    return 0
}

# --- Target

# valid_name <name>: succeed if the name is safe to store in targets.conf
valid_name() {
    [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9_-]*$ ]]
}

# Read targets.conf into TETHER_TARGETS, a lookup table from name to path, and
# the name of the current target into TETHER_CURRENT (blank if none is chosen)
load_targets() {
    TETHER_TARGETS_CONFIG="${TETHER_TARGETS_CONFIG:-$HOME/.config/tether/targets.conf}"
    declare -gA TETHER_TARGETS=()

    TETHER_CURRENT_FILE="$(dirname -- "$TETHER_TARGETS_CONFIG")/current"
    TETHER_CURRENT=""
    if [[ -f "$TETHER_CURRENT_FILE" ]]; then
        TETHER_CURRENT="$(<"$TETHER_CURRENT_FILE")"
    fi

    # No file yet means no targets yet
    [[ -f "$TETHER_TARGETS_CONFIG" ]] || return 0

    local n=0 line name path
    while IFS= read -r line || [[ -n "$line" ]]; do
        n=$((n + 1))
        [[ -z "$line" || "$line" == \#* ]] && continue

        name="${line%%|*}"
        path="${line#*|}"
        if ! valid_name "$name" || [[ "$path" != /* || "$path" == *"|"* ]]; then
            die "$TETHER_TARGETS_CONFIG: line $n: expected name|/absolute/path"
        fi

        [[ -z "${TETHER_TARGETS[$name]:-}" ]] || die "$TETHER_TARGETS_CONFIG: line $n: duplicate name '$name'"

        TETHER_TARGETS["$name"]="$path"
    done <"$TETHER_TARGETS_CONFIG"
}

# Choose the target folder and make sure it is safe to use. TETHER_TARGET wins;
# without it, use the target chosen with tether switch.
require_target() {
    local wanted="" found

    if [[ -z "${TETHER_TARGET:-}" ]]; then
        load_targets
        wanted="$TETHER_CURRENT"
        [[ -n "$wanted" ]] || die "no target chosen, run: tether switch <name>"

        TETHER_TARGET="${TETHER_TARGETS[$wanted]:-}"
        [[ -n "$TETHER_TARGET" ]] || die "current target '$wanted' is not in $TETHER_TARGETS_CONFIG, run: tether switch <name>"
    fi

    [[ -d "$TETHER_TARGET" ]] || die "no folder at '$TETHER_TARGET', is the drive plugged in?"

    if [[ ! -s "$TETHER_TARGET/.tether/name" ]]; then
        die "'$TETHER_TARGET' is not marked. If the drive is plugged in, run: tether mark '$TETHER_TARGET'"
    fi

    # Another drive may be mounted at the same path
    if [[ -n "$wanted" ]]; then
        found="$(<"$TETHER_TARGET/.tether/name")"
        [[ "$found" == "$wanted" ]] || die "expected drive '$wanted' at '$TETHER_TARGET', but found '$found'"
    fi
}

# Print which target is in use and when it was last synced
show_target() {
    local name last="never"
    name="$(<"$TETHER_TARGET/.tether/name")"

    if [[ -s "$TETHER_TARGET/.tether/last_sync" ]]; then
        last="$(<"$TETHER_TARGET/.tether/last_sync")"
    fi

    echo "Target: $name -> $TETHER_TARGET"
    echo "Last sync: $last"
}

# --- Transfer

# Check every source before the first copy, so that a problem in the last
# folder can't leave the backup half done.
check_sources() {
    local -a problems=()
    local pair src_dir src_real target_real
    target_real="$(realpath -- "$TETHER_TARGET")"

    for pair in "${TETHER_MAP[@]}"; do
        src_dir="$HOME/${pair%%|*}"

        if [[ ! -e "$src_dir" ]]; then
            problems+=("source not found: $src_dir")
        elif [[ ! -d "$src_dir" ]]; then
            problems+=("source is not a folder: $src_dir")
        elif [[ ! -r "$src_dir" || ! -x "$src_dir" ]]; then
            problems+=("source is not readable: $src_dir")
        elif [[ -z "$(ls -A -- "$src_dir")" ]]; then
            problems+=("source is empty: $src_dir")
        else
            src_real="$(realpath -- "$src_dir")"
            if [[ "$target_real/" == "$src_real/"* ]]; then
                problems+=("target '$TETHER_TARGET' is inside source: $src_dir")

            elif [[ "$src_real/" == "$target_real/"* ]]; then
                problems+=("source $src_dir is inside target: '$TETHER_TARGET'")
            fi
        fi
    done

    if ((${#problems[@]} > 0)); then
        printf 'Error: %s\n' "${problems[@]}" >&2
        exit 2
    fi
}

transfer() {
    local mode="${1:-diff}"
    local stamp verb="Comparing" status=0
    local pair src_dir target_dir trash_dir out rc
    local -a opts=(-a -i --delete --backup) cmd

    stamp="$(date +%Y%m%d-%H%M%S)"

    case "$mode" in
    diff)
        opts+=(-n)
        ;;
    sync)
        verb="Syncing"
        ;;
    esac

    check_sources

    for pair in "${TETHER_MAP[@]}"; do
        src_dir="$HOME/${pair%%|*}"
        target_dir="$TETHER_TARGET/${pair##*|}"
        trash_dir="$TETHER_TARGET/.tether/trash/$stamp/${pair##*|}"

        echo "$verb $src_dir -> $target_dir"

        cmd=(rsync "${opts[@]}" --backup-dir="$trash_dir" "$src_dir/" "$target_dir/")
        rc=0
        if [[ "$mode" == sync ]]; then
            # Show each file while it is copied
            "${cmd[@]}" || rc=$?
        else
            # Keep the output, to know whether there are differences
            out="$("${cmd[@]}")" || rc=$?
            [[ -z "$out" ]] || echo "$out"
        fi

        if ((rc == 20)); then
            # Ctrl-C: stop here instead of going on to the next folder
            die "interrupted at $src_dir"
        elif ((rc == 24)); then
            echo "Warning: some files vanished while copying $src_dir" >&2
        elif ((rc != 0)); then
            echo "Error: rsync failed with code $rc for $src_dir" >&2
            status=2
        fi

        if [[ "$mode" == diff && -n "$out" && "$status" -eq 0 ]]; then
            status=1
        fi
    done

    return "$status"
}

# Save the current time as the target's last successful sync
save_last_sync() {
    local file="$TETHER_TARGET/.tether/last_sync"
    date -Iseconds >"$file" || die "cannot write $file"
}
