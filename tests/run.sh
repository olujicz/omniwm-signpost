#!/bin/sh
# Run every test file: Luau tests with luau (mise picks luau 0.748 when available), shell tests with sh.
#   tests/run.sh [NAME...]     only tests/NAME.test.luau or tests/NAME.test.sh
set -eu
cd "$(dirname "$0")/.."
run() { if command -v mise >/dev/null 2>&1; then mise exec luau@0.748 -- luau "$@"; else luau "$@"; fi; }
status=0
if [ $# = 0 ]; then
    set -- tests/*.test.luau tests/*.test.sh
else
    for name in "$@"; do
        shift
        if [ -f "tests/$name.test.luau" ]; then set -- "$@" "tests/$name.test.luau"
        elif [ -f "tests/$name.test.sh" ]; then set -- "$@" "tests/$name.test.sh"
        else echo "tests: no test named $name" >&2; exit 2; fi
    done
fi
for t in "$@"; do
    case $t in
        *.luau) run "$t" || status=1 ;;
        *) sh "$t" || status=1 ;;
    esac
done
exit $status
