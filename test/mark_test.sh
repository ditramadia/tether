#!/usr/bin/env bash
# tether mark
source "$(dirname "$0")/helpers.sh"

# An unmarked folder is refused
echo new >"$HOME/Documents/new.txt"
echo x >"$HOME/File"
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

# After tether mark, sync works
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

# A name that appears twice is refused
printf 'drive|/a\ndrive|/b\n' >"$TETHER_TARGETS_CONFIG"
run 2 mark "$T/second"
said "line 2: duplicate name 'drive'"
