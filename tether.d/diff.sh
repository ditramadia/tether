#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
    echo "usage: tether diff" >&2
    exit 2
}

[[ $# -eq 0 ]] || usage
require_target
show_target
load_map

# transfer returns 1 if it found differences, and set -e then stops the script
transfer diff
echo "No differences"
