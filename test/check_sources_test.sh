#!/usr/bin/env bash
# Problems that must stop a sync before anything is copied
source "$(dirname "$0")/helpers.sh"

# One good folder and three bad ones: copy nothing, report every problem
echo new >"$HOME/Documents/new.txt"
mkdir "$HOME/Empty"
echo x >"$HOME/File"
printf '%s\n' 'Documents|documents' 'Missing|missing' 'File|file' 'Empty|empty' >"$TETHER_MAP_CONFIG"
run 2 sync
said "Error: source not found: /home/Missing"
said "Error: source is not a folder: /home/File"
said "Error: source is empty: /home/Empty"
no_path "$SSD/documents/new.txt"

# A target inside a source folder is refused, also through a symlink
echo "Documents|documents" >"$TETHER_MAP_CONFIG"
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
