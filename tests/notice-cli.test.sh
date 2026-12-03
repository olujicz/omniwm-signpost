#!/bin/sh
# Run: tests/run.sh (or: sh tests/notice-cli.test.sh). The signpost-notice command against a
# fake omniwmctl that prints what it was given. Needs jq, like the command itself.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
command -v jq >/dev/null 2>&1 || { echo "skip: notice-cli (no jq)"; exit 0; }
tmp=$(mktemp -d "${TMPDIR:-/tmp}/signpost cli.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then :; else echo "FAIL $1"; fail=1; fi; }

printf '#!/bin/sh\nprintf "%%s\\n" "$*"\n' > "$tmp/omniwmctl"
chmod +x "$tmp/omniwmctl"
PATH="$tmp:$PATH"
cli() { sh "$here/bin/signpost-notice" "$@" >"$tmp/out" 2>&1; }

cli "Build done" --text app --accent green --seconds 2
check "options become JSON" 'grep -qF "shell trigger signpost show {\"title\":\"Build done\",\"text\":\"app\",\"accent\":\"green\",\"seconds\":2}" "$tmp/out"'
cli -- "-3 failed"
check "-- lets a title start with a dash" 'grep -qF "\"title\":\"-3 failed\"" "$tmp/out"'
if cli Hi text yo; then echo "FAIL option without dashes accepted"; fail=1; fi
check "option without dashes: says so" 'grep -q "expected an option" "$tmp/out"'
if cli Hi --accent pink; then echo "FAIL bad accent accepted"; fail=1; fi
if cli Hi --seconds soon; then echo "FAIL bad seconds accepted"; fail=1; fi
if cli Hi --text; then echo "FAIL option without value accepted"; fail=1; fi

[ "$fail" = 0 ] && echo "ok: notice-cli"
exit "$fail"
