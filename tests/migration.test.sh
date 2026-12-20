#!/bin/sh
# Run: tests/run.sh (or: sh tests/migration.test.sh). Code that helps people upgrade from an
# older version is marked MIGRATION(drop in X.Y.Z). Once VERSION reaches X.Y.Z this fails, so
# the code and its tests come out instead of staying forever.
set -eu
cd "$(dirname "$0")/.."
want=$(cat VERSION)
# 1 when version $1 is at least $2.
atLeast() { awk -v a="$1" -v b="$2" 'BEGIN { split(a, x, "."); split(b, y, ".");
    for (i = 1; i <= 3; i++) { if (x[i] + 0 != y[i] + 0) { print (x[i] + 0 > y[i] + 0) ? 1 : 0; exit } } print 1 }'; }
fail=0
found=$(git grep -n 'MIGRATION(drop in [0-9.]*)' -- . ':!tests/migration.test.sh' || true)
[ -n "$found" ] || exit 0
echo "$found" | while IFS= read -r line; do
    due=$(echo "$line" | sed 's/.*MIGRATION(drop in \([0-9.]*\)).*/\1/')
    [ "$(atLeast "$want" "$due")" = 0 ] || echo "FAIL migration: due in $due, VERSION is $want: ${line%%:*}:$(echo "$line" | cut -d: -f2)"
done | { out=$(cat); [ -z "$out" ] || { echo "$out"; exit 1; }; }
echo "ok: migration"
