#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
    echo "usage: tether sync" >&2
    exit 1
}

[[ $# -eq 0 ]] || usage
require_target
load_map
transfer sync
