#!/usr/bin/env bash
set -euo pipefail

SOURCE="${BASH_SOURCE[0]}"
while [ -h "$SOURCE" ]; do
    DIR="$(cd -P "$(dirname "$SOURCE")" && pwd)"
    SOURCE="$(readlink "$SOURCE")"
    [[ $SOURCE != /* ]] && SOURCE="$DIR/$SOURCE"
done
SCRIPT_DIR="$(cd -P "$(dirname "$SOURCE")" && pwd)"

usage() {
    local exit_code="${1:-2}"
    cat >&2 <<'EOF'
usage: tether <command>

commands:
  mark <path> [name]   Mark a folder, such as an SSD, as a backup target
  switch [name]        Choose the target to use, or list all targets
  diff                 Show what sync would change, without changing anything
  sync                 Bring the target up to date with your folders

EOF
    exit "$exit_code"
}

[[ $# -ge 1 ]] || usage

cmd="$1"
shift

case "$cmd" in
diff) exec "$SCRIPT_DIR/tether.d/diff.sh" "$@" ;;
sync) exec "$SCRIPT_DIR/tether.d/sync.sh" "$@" ;;
mark) exec "$SCRIPT_DIR/tether.d/mark.sh" "$@" ;;
switch) exec "$SCRIPT_DIR/tether.d/switch.sh" "$@" ;;
-h | --help | help) usage 0 ;;
*)
    echo "Unknown command: $cmd" >&2
    usage 2
    ;;
esac
