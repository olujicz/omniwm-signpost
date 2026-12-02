#!/bin/sh
# Run every test file with Luau (mise picks luau 0.748 when available).
set -eu
cd "$(dirname "$0")/.."
run() { if command -v mise >/dev/null 2>&1; then mise exec luau@0.748 -- luau "$@"; else luau "$@"; fi; }
status=0
for t in tests/*.test.luau; do
    run "$t" || status=1
done
exit $status
