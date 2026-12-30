#!/usr/bin/env bash
# tether switch
source "$(dirname "$0")/helpers.sh"

# From here on, the target comes from tether switch instead of TETHER_TARGET
echo new >"$HOME/Documents/new.txt"
unset TETHER_TARGET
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
