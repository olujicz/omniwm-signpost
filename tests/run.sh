#!/bin/sh
# Run every test file: Luau tests with luau (mise picks luau 0.748 when available), shell tests with sh.
set -eu
cd "$(dirname "$0")/.."
run() { if command -v mise >/dev/null 2>&1; then mise exec luau@0.748 -- luau "$@"; else luau "$@"; fi; }
status=0
for t in tests/*.test.luau; do
    run "$t" || status=1
done
for t in tests/*.test.sh; do
    sh "$t" || status=1
done
exit $status
