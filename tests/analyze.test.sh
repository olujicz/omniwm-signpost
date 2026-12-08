#!/bin/sh
# Run: tests/run.sh (or: sh tests/analyze.test.sh). Type-checks the sources (not the tests) with
# luau-analyze. .luaurc declares OmniWM's globals; the one require it can't follow is
# core.luau's require("../settings"), the user's own file outside this repo, so that error is dropped.
set -eu
cd "$(dirname "$0")/.."
analyze() { if command -v mise >/dev/null 2>&1; then mise exec luau@0.748 -- luau-analyze "$@"; else luau-analyze "$@"; fi; }
out=$(analyze config/signpost/*.luau shell/widgets/signpost/*.luau shell/widgets/signpost/sheet/*.luau shell/widgets/signpost-update/*.luau shell/widgets/signpost-pomodoro/*.luau 2>&1 || true)
left=$(printf '%s\n' "$out" | grep -v 'config/signpost/core\.luau([0-9]*,[0-9]*): TypeError: Unknown require: unsupported path' | grep -v '^$' || true)
if [ -n "$left" ]; then
    printf '%s\n' "$left"
    echo "FAIL analyze"
    exit 1
fi
echo "ok: analyze"
