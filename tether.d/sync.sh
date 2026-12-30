#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
    echo "usage: tether sync" >&2
    exit 2
}

[[ $# -eq 0 ]] || usage
require_target
show_target
load_map

# If any folder fails, transfer returns 2, and set -e then stops the script
transfer sync
save_last_sync
