#!/usr/bin/env bash
# The tether command itself: no command, an unknown command, and the help
source "$(dirname "$0")/helpers.sh"

run 2
said "usage: tether <command>"
run 2 nope
said "Unknown command: nope"

# The help lists every command, and doesn't assume the target is an SSD
run 0 help
not_said "SSD backup"
for script in ../tether.d/*.sh; do
    name="$(basename "$script" .sh)"
    [[ "$name" == lib ]] || said "  $name "
done
