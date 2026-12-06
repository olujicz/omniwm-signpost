#!/bin/sh
# Run: tests/run.sh (or: sh tests/version.test.sh). VERSION and both halves' version.luau must
# agree: the widget compares its version with the config half's, and warns when they differ.
set -eu
cd "$(dirname "$0")/.."
want=$(cat VERSION)
fail=0
for f in config/signpost/version.luau shell/widgets/signpost/version.luau; do
    got=$(sed -n 's/^return "\(.*\)"$/\1/p' "$f")
    [ "$got" = "$want" ] || { echo "FAIL version: $f says $got, VERSION says $want"; fail=1; }
done
[ "$fail" = 0 ] && echo "ok: version"
exit "$fail"
