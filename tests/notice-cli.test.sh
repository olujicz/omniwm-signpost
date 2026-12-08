#!/bin/sh
# Run: tests/run.sh (or: sh tests/notice-cli.test.sh). The signpost-notice command against a
# fake omniwmctl that prints what it was given. jq, when there, checks the JSON is valid.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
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

# The looks and accents the command accepts and names must be the widget's (message.luau), which
# a shell script can't read: tests/notice-lists.luau prints them.
luau_run() { if command -v mise >/dev/null 2>&1; then mise exec luau@0.748 -- luau "$@"; else luau "$@"; fi; }
if command -v mise >/dev/null 2>&1 || command -v luau >/dev/null 2>&1; then
    luau_run "$here/tests/notice-lists.luau" > "$tmp/lists"
    # The names in the `case` pattern after `<option>)`, sorted, space-separated.
    accepted() {
        awk -v k="$1)" '$1 == k { f = 1; next } f && /\) ;;$/ { sub(/^ */, ""); sub(/\) ;;$/, ""); print; exit }' \
            "$here/bin/signpost-notice" | tr '|' '\n' | sort | tr '\n' ' ' | sed 's/ $//'
    }
    # The names listed in the "unknown <option>: … (a, b or c)" error, sorted, space-separated.
    named() {
        sed -n "s/.*unknown $1: \$value (\([^)]*\)).*/\1/p" "$here/bin/signpost-notice" \
            | sed 's/ or #rrggbb//; s/ or /, /' | tr ',' '\n' | tr -d ' ' | sort | tr '\n' ' ' | sed 's/ $//'
    }
    looks=$(sed -n 1p "$tmp/lists")
    accents=$(sed -n 2p "$tmp/lists")
    check "looks: accepted as in the widget" '[ "$(accepted look)" = "$looks" ]'
    check "looks: named as in the widget" '[ "$(named look)" = "$looks" ]'
    check "accents: accepted as in the widget" '[ "$(accepted accent)" = "$accents" ]'
    check "accents: named as in the widget" '[ "$(named accent)" = "$accents" ]'
fi

# Tricky text stays valid JSON and comes back as it was given (jq checks; CI has it).
if command -v jq >/dev/null 2>&1; then
    tricky=$(printf 'say "hi" \\ back\ttab\nline two Čet ✦ %s' '$HOME')
    cli "$tricky" --text "$tricky" --seconds 5. --seconds .5 --accent red
    json=$(sed 's/^shell trigger signpost show //' "$tmp/out")
    check "tricky: valid JSON, same text" '[ "$(printf "%s" "$json" | jq -r .title)" = "$tricky" ] && [ "$(printf "%s" "$json" | jq -r .text)" = "$tricky" ]'
    check "seconds: a plain number, last one wins" '[ "$(printf "%s" "$json" | jq -c .seconds)" = 0.5 ]'
    cli x --seconds 007
    check "seconds: leading zeros" 'grep -qF "\"seconds\":7}" "$tmp/out"'
else
    echo "FAIL notice-cli: needs jq to check the JSON"; fail=1
fi

[ "$fail" = 0 ] && echo "ok: notice-cli"
exit "$fail"
