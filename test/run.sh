#!/usr/bin/env bash
# Run every test file. For the details of one, run that file on its own.
set -uo pipefail
cd "$(dirname "$0")" || exit 1

failed=0
for file in *_test.sh; do
    if out="$(bash "$file" 2>&1)"; then
        echo "ok    $file"
    else
        echo "FAIL  $file"
        grep '^FAIL' <<<"$out"
        failed=1
    fi
done
exit "$failed"
