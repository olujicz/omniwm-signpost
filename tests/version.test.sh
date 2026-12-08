#!/bin/sh
# Run: tests/run.sh (or: sh tests/version.test.sh). VERSION, both halves' version.luau and the
# changelog must agree: the widget compares its version with the config half's, and warns when they differ.
set -eu
cd "$(dirname "$0")/.."
want=$(cat VERSION)
fail=0
for f in config/signpost/version.luau shell/widgets/signpost/version.luau; do
    got=$(sed -n 's/^return "\(.*\)"$/\1/p' "$f")
    [ "$got" = "$want" ] || { echo "FAIL version: $f says $got, VERSION says $want"; fail=1; }
done
# The released version has its changelog section; new work goes under "## Unreleased" above it.
grep -q "^## $want (" CHANGELOG.md || { echo "FAIL version: CHANGELOG.md has no \"## $want (date)\" section"; fail=1; }
[ "$(grep -m1 '^## ' CHANGELOG.md)" = "## Unreleased" ] || { echo "FAIL version: CHANGELOG.md should start with ## Unreleased"; fail=1; }
[ "$fail" = 0 ] && echo "ok: version"
exit "$fail"
