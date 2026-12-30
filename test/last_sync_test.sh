#!/usr/bin/env bash
# The last_sync time, and the header that shows it
source "$(dirname "$0")/helpers.sh"

# A target that was never synced says so, and diff leaves no trace on it
unset TETHER_TARGET
echo new >"$HOME/Documents/new.txt"
mkdir "$HOME/Pictures"
echo pic >"$HOME/Pictures/p.txt"
fresh="$T/fresh"
stamp="$fresh/.tether/last_sync"
mkdir "$fresh"
run 0 mark "$fresh"
run 0 switch fresh
run 1 diff
said "Target: fresh -> /fresh"
said "Last sync: never"
not_said "No differences"
no_path "$stamp"

# A successful sync saves the time, and the next run shows it
run 0 sync
said "Target: fresh -> /fresh"
said "Last sync: never"
grep -qE '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}' "$stamp" || fail "last_sync is not a time"
run 0 diff
said "Last sync: $(<"$stamp")"
said "No differences"

# From here on, last_sync holds a fake value, so any change to it is noticed
echo before >"$stamp"

# diff never changes it, with or without differences
run 0 diff
has_file "$stamp" before
echo changed >"$HOME/Documents/new.txt"
run 1 diff
has_file "$stamp" before

# A sync that is refused doesn't change it
printf '%s\n' 'Documents|documents' 'Missing|missing' >"$TETHER_MAP_CONFIG"
run 2 sync
has_file "$stamp" before

# One failed folder is enough, even if the next one succeeds
printf '%s\n' 'Documents|documents' 'Pictures|media' >"$TETHER_MAP_CONFIG"
fake_rsync 'case "$*" in *Documents*) exit 23 ;; esac'
PATH="$T/bin:$PATH" run 2 sync
has_file "$stamp" before

# Vanished files are only a warning, so this sync counts
fake_rsync 'exit 24'
PATH="$T/bin:$PATH" run 0 sync
[[ "$(<"$stamp")" != before ]] || fail "last_sync was not updated"
