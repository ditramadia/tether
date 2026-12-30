#!/usr/bin/env bash
set -uo pipefail
cd "$(dirname "$0")"

# Error codes
# 0: Synced or no differences
# 1: diff found differences
# 2: Refused, or an error

# add_mark <folder>: mark a folder by hand, without using tether mark
add_mark() {
    mkdir -p "$1/.tether"
    echo test >"$1/.tether/name"
}

T="$(mktemp -d)" || exit 1
trap 'rm -rf "$T"' EXIT
export HOME="$T/home" TETHER_TARGET="$T/ssd" TETHER_MAP_CONFIG="$T/map.conf" TETHER_TARGETS_CONFIG="$T/targets.conf"
mkdir -p "$HOME/Documents" "$T/ssd"
add_mark "$T/ssd"
printf 'Documents|documents\n' >"$TETHER_MAP_CONFIG"
echo one >"$HOME/Documents/a.txt"
echo two >"$HOME/Documents/b.txt"

failures=0
run() {
    local want=$1
    shift

    echo "\$ tether $*"
    ../tether.sh "$@" 2>&1 | sed "s|$T||g; /^\.d/d" | tee "$T/out"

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

# said <text>: the last run printed this text.
said() {
    grep -qF -- "$1" "$T/out" || fail "expected output: $1"
}

# not_said <text>: the last run didn't print this text
not_said() {
    ! grep -qF -- "$1" "$T/out" || fail "unexpected output: $1"
}

SSD="$TETHER_TARGET"

run 1 diff               # src has a.txt and b.txt while target doesn't
no_path "$SSD/documents" # diff never writes
run 0 sync               # a.txt and b.txt gets copied to target
has_file "$SSD/documents/a.txt" one
has_file "$SSD/documents/b.txt" two
mv "$HOME/Documents/b.txt" "$T/" # delete b.txt from src
run 1 diff                       # src has only a.txt while target has both
has_file "$SSD/documents/b.txt" two
run 0 sync # b.txt gets deleted from target
has_file "$SSD/documents/a.txt" one
no_path "$SSD/documents/b.txt"
trashed=("$SSD"/.tether/trash/*/documents/b.txt)
has_file "${trashed[0]}" two     # and is kept in the trash
run 0 diff                       # src and target has only a.txt
mv "$HOME/Documents/a.txt" "$T/" # delete a.txt from src
run 2 sync                       # src is empty
has_file "$SSD/documents/a.txt" one

# --- Validate everything before copying ---

# One good folder and three bad ones: copy nothing, report every problem
echo new >"$HOME/Documents/new.txt"
mkdir "$HOME/Empty"
echo x >"$HOME/File"
printf '%s\n' 'Documents|documents' 'Missing|missing' 'File|file' 'Empty|empty' >"$TETHER_MAP_CONFIG"
run 2 sync
said "source not found: /home/Missing"
said "source is not a folder: /home/File"
said "source is empty: /home/Empty"
no_path "$SSD/documents/new.txt"

# Two good folders: each one gets its own trash folder
mkdir "$HOME/Pictures"
echo pic >"$HOME/Pictures/p.txt"
echo old >"$HOME/Pictures/old.txt"
printf '%s\n' 'Documents|documents' 'Pictures|media' >"$TETHER_MAP_CONFIG"
run 0 sync
has_file "$SSD/documents/new.txt" new
has_file "$SSD/media/p.txt" pic
rm "$HOME/Pictures/old.txt"
run 0 sync
trashed=("$SSD"/.tether/trash/*/media/old.txt)
has_file "${trashed[0]}" old

# A target inside a source folder is refused, also through a symlink
inside="$HOME/Documents/ssd"
mkdir "$inside"
add_mark "$inside"
TETHER_TARGET="$inside" run 2 sync
said "is inside source"
no_path "$inside/documents"
ln -s "$inside" "$T/link"
TETHER_TARGET="$T/link" run 2 sync
said "is inside source"
no_path "$inside/documents"
rm -r "$inside"

# A target that only starts with the same name is fine
mkdir "$HOME/Documents-ssd"
add_mark "$HOME/Documents-ssd"
TETHER_TARGET="$HOME/Documents-ssd" run 0 sync
has_file "$HOME/Documents-ssd/documents/new.txt" new

# A source inside the target is refused: this sync would replace the real ~/B
mkdir "$HOME/A" "$HOME/B"
echo a >"$HOME/A/a.txt"
echo b >"$HOME/B/b.txt"
add_mark "$HOME"
printf 'A|B\n' >"$TETHER_MAP_CONFIG"
TETHER_TARGET="$HOME" run 2 sync
said "is inside target"
has_file "$HOME/B/b.txt" b

# A fake rsync, first in PATH, lets us choose the exit code
mkdir "$T/bin"
printf '#!/bin/sh\nexit 24\n' >"$T/bin/rsync"
chmod +x "$T/bin/rsync"
PATH="$T/bin:$PATH" run 0 sync
said "Warning: some files vanished"
printf '#!/bin/sh\nexit 23\n' >"$T/bin/rsync"
PATH="$T/bin:$PATH" run 2 sync
said "Error: rsync failed with code 23"

# --- tether mark ---

# An unmarked folder is refused; after tether mark, sync works
printf 'Documents|documents\n' >"$TETHER_MAP_CONFIG"
drive="$T/drive"
mkdir "$drive"
TETHER_TARGET="$drive" run 2 sync
said "is not marked"
no_path "$drive/documents"
mkdir "$drive/.tether"
touch "$drive/.tether/name"
TETHER_TARGET="$drive" run 2 sync # an empty mark doesn't count
said "is not marked"
no_path "$drive/documents"
run 0 mark "$drive"
has_file "$drive/.tether/name" drive
has_file "$TETHER_TARGETS_CONFIG" "drive|$drive"
TETHER_TARGET="$drive" run 0 sync
has_file "$drive/documents/new.txt" new

# Marking the same folder again changes nothing
run 0 mark "$drive"
said "Already registered: drive"
has_file "$TETHER_TARGETS_CONFIG" "drive|$drive"

# Conflicts are refused, and nothing is written
mkdir "$T/second"
run 2 mark "$drive" other
said "is already marked as 'drive'"
run 2 mark "$T/second" drive
said "name 'drive' is already registered"
no_path "$T/second/.tether"
rm "$drive/.tether/name"
run 2 mark "$drive" other
said "is already registered as 'drive'"
no_path "$drive/.tether/name"

# A missing mark is repaired
run 0 mark "$drive"
has_file "$drive/.tether/name" drive

# A drive marked on another computer keeps its name
rm "$TETHER_TARGETS_CONFIG"
mv "$drive" "$T/moved"
run 0 mark "$T/moved"
has_file "$TETHER_TARGETS_CONFIG" "drive|$T/moved"

# Bad input is refused
mkdir "$T/a|b"
run 2 mark
run 2 mark "$T/nope"
said "no such path"
run 2 mark "$HOME/File"
said "not a folder"
run 2 mark "$T/a|b" ok
said "path contains |"
run 2 mark "$T/second" "my drive"
said "invalid name"
run 2 mark "$T/second" "a|b"
said "invalid name"
no_path "$T/second/.tether"

# A hand-edited targets.conf: no final newline is fine, a broken line is not
printf 'drive|%s' "$T/moved" >"$TETHER_TARGETS_CONFIG"
run 0 mark "$T/second"
has_file "$TETHER_TARGETS_CONFIG" "drive|$T/moved"$'\n'"second|$T/second"
echo broken >"$TETHER_TARGETS_CONFIG"
run 2 mark "$T/second"
said "line 1: expected name|/absolute/path"

# --- tether switch ---

# From here on, the target comes from tether switch instead of TETHER_TARGET
unset TETHER_TARGET
rm "$TETHER_TARGETS_CONFIG"
run 0 switch
said "No targets yet"

# Marking a drive doesn't choose it
one="$T/one"
two="$T/two"
mkdir "$one" "$two"
run 0 mark "$one"
run 0 mark "$two"
run 2 sync
said "no target chosen"

# Two drives, each synced on its own
run 0 switch one
has_file "$T/current" one
run 0 sync
has_file "$one/documents/new.txt" new
no_path "$two/documents"
echo newer >"$HOME/Documents/new.txt"
run 0 switch two
run 0 sync
has_file "$two/documents/new.txt" newer
has_file "$one/documents/new.txt" new

# Without a name, the targets are listed
run 0 switch
said "  one -> /one"
said "* two -> /two"

# A wrong call is refused, and the current target stays
run 2 switch nope
said "unknown target 'nope'"
run 2 switch ""
said "unknown target ''"
run 2 switch one two
has_file "$T/current" two

# TETHER_TARGET wins over the current target
TETHER_TARGET="$one" run 0 sync
has_file "$one/documents/new.txt" newer

# An unplugged drive can be chosen, but not synced to
mv "$one" "$T/unplugged"
run 0 switch one
said "Note: /one is not there"
run 2 sync
said "is the drive plugged in?"
no_path "$one"

# An empty folder left behind by an unplugged drive is refused
mkdir "$one"
run 2 sync
said "is not marked"
no_path "$one/documents"
rmdir "$one"

# A different drive at the same path is refused
echo newest >"$HOME/Documents/new.txt"
mv "$two" "$one"
run 2 sync
said "expected drive 'one' at '/one', but found 'two'"
has_file "$one/documents/new.txt" newer

# A current target that is no longer registered is refused
echo gone >"$T/current"
run 2 sync
said "current target 'gone' is not in"

# --- last_sync ---

# A target that was never synced says so, and diff leaves no trace on it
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
printf '#!/bin/sh\ncase "$*" in *Documents*) exit 23 ;; esac\n' >"$T/bin/rsync"
PATH="$T/bin:$PATH" run 2 sync
has_file "$stamp" before

# Vanished files are only a warning, so this sync counts
printf '#!/bin/sh\nexit 24\n' >"$T/bin/rsync"
PATH="$T/bin:$PATH" run 0 sync
[[ "$(<"$stamp")" != before ]] || fail "last_sync was not updated"

echo "FAIL=$failures"
exit $((failures > 0 ? 1 : 0))
