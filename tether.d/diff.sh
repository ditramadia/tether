#!/usr/bin/env bash
set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

usage() {
    echo "usage: tether diff" >&2
    exit 2
}

[[ $# -eq 0 ]] || usage
require_target
load_map
transfer diff
