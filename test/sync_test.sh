#!/usr/bin/env bash
# diff and sync: what is copied, deleted, kept in the trash and reported
source "$(dirname "$0")/helpers.sh"

echo one >"$HOME/Documents/a.txt"
echo two >"$HOME/Documents/b.txt"

# Diff never writes
run 1 diff
said "a.txt"
no_path "$SSD/documents"

# Sync copies all files from the source to target
run 0 sync
has_file "$SSD/documents/a.txt" one
has_file "$SSD/documents/b.txt" two

# Diff shows deleted files
mv "$HOME/Documents/b.txt" "$T/"
run 1 diff
has_file "$SSD/documents/b.txt" two

# Sync deletes a file and moved it to the trash folder
run 0 sync
has_file "$SSD/documents/a.txt" one
no_path "$SSD/documents/b.txt"
trashed=("$SSD"/.tether/trash/*/documents/b.txt)
has_file "${trashed[0]}" two
run 0 diff

# Sync rejects from an empty source
mv "$HOME/Documents/a.txt" "$T/"
run 2 sync
has_file "$SSD/documents/a.txt" one

# Two good folders: each one gets its own trash folder
echo new >"$HOME/Documents/new.txt"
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

# Vanished files (code 24) are only a warning, any other code is a failure
fake_rsync 'exit 24'
PATH="$T/bin:$PATH" run 0 sync
said "Warning: some files vanished"
fake_rsync 'exit 23'
PATH="$T/bin:$PATH" run 2 sync
said "Error: rsync failed with code 23"

# Ctrl-C makes rsync end with code 20: stop, and leave the next folder alone
fake_rsync 'exit 20'
PATH="$T/bin:$PATH" run 2 sync
said "Error: interrupted at /home/Documents"
not_said "Syncing /home/Pictures"

# sync shows each file while it copies: before it ends, this fake rsync checks
# that its own line has already been shown
echo 'Documents|documents' >"$TETHER_MAP_CONFIG"
fake_rsync "echo copying; grep -q copying '$T/live' && touch '$T/shown-in-time'"
PATH="$T/bin:$PATH" ../tether.sh sync >"$T/live"
[[ -e "$T/shown-in-time" ]] || fail "sync showed nothing until the end"
