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
    local exit_code="${1:-1}"
    cat >&2 <<'EOF'
usage: tether <command>

commands:
  diff     Show what has drifted between the source and the SSD backup
  sync     Apply the diff, bringing the SSD backup in sync with the source
  mark     Mark a folder, such as an SSD, as a backup target
  switch   Choose the target to use, or list all targets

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
