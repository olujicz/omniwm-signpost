#!/bin/sh
# Run: tests/run.sh (or: sh tests/update-cli.test.sh). bin/signpost-update against throwaway
# git repositories: a copy of this checkout as "origin", a clone installed into a throwaway
# config, then a new version pushed to origin. omniwmctl is a stub that records the notices.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
command -v git >/dev/null 2>&1 || { echo "ok: update-cli (skipped: no git)"; exit 0; }
tmp=$(mktemp -d "${TMPDIR:-/tmp}/signpost update.XXXXXX")
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then :; else echo "FAIL $1"; fail=1; fi; }
g() { git -c user.name=test -c user.email=test@example.com -c init.defaultBranch=main "$@" >/dev/null 2>&1; }

# origin: this working tree as one commit.
mkdir "$tmp/origin"
(cd "$here" && tar cf - --exclude .git --exclude docs/images .) | (cd "$tmp/origin" && tar xf -)
g -C "$tmp/origin" init
g -C "$tmp/origin" add -A
g -C "$tmp/origin" commit -m start
g clone "$tmp/origin" "$tmp/src"

mkdir -p "$tmp/cfg" "$tmp/stub"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/notices"\n' "$tmp" > "$tmp/stub/omniwmctl"
chmod +x "$tmp/stub/omniwmctl"
export PATH="$tmp/stub:$PATH" OMNIWM_CONFIG_DIR="$tmp/cfg" SIGNPOST_BIN_DIR="$tmp/bin"
"$tmp/src/install.sh" "$tmp/cfg" >/dev/null
up() { "$tmp/bin/signpost-update" "$@" >"$tmp/out" 2>&1; }

old=$(cat "$tmp/src/VERSION")
up --check
check "check: up to date" 'grep -q "up to date" "$tmp/out"'
up
check "update: nothing to do" 'grep -q "up to date" "$tmp/out"'
check "update: no notice when up to date" '[ ! -f "$tmp/notices" ]'

# In the background: returns at once, the update's output in the log.
up --background
i=0; until grep -q "up to date" "$tmp/cfg/.signpost-update.log" 2>/dev/null || [ $i -ge 50 ]; do sleep 0.2; i=$((i+1)); done
check "background: ran, output in the log" 'grep -q "up to date" "$tmp/cfg/.signpost-update.log"'
check "background: nothing on its own output" '[ ! -s "$tmp/out" ]'

# A new version on origin.
for f in VERSION config/signpost/version.luau shell/widgets/signpost/version.luau; do
    sed -i.bak "s/$old/9.9.9/" "$tmp/origin/$f" && rm "$tmp/origin/$f.bak"
done
g -C "$tmp/origin" commit -am "9.9.9"
up --check
check "check: newer" 'grep -q "9.9.9 is out" "$tmp/out"'
check "check: changes nothing" 'grep -q "$old" "$tmp/cfg/signpost/version.luau"'
up
check "update: says so" 'grep -q "$old → 9.9.9" "$tmp/out"'
check "update: config half" 'grep -q "9.9.9" "$tmp/cfg/signpost/version.luau"'
check "update: widget half" 'grep -q "9.9.9" "$tmp/cfg/shell/widgets/signpost/version.luau"'
check "update: still a copy" '[ ! -L "$tmp/cfg/signpost" ]'
check "update: notice" 'grep -q "Signpost updated to 9.9.9" "$tmp/notices"'

# The checkout pulled by hand, without install.sh: nothing new upstream, yet an install is due.
for f in VERSION config/signpost/version.luau shell/widgets/signpost/version.luau; do
    sed -i.bak "s/9\.9\.9/9.9.11/" "$tmp/origin/$f" && rm "$tmp/origin/$f.bak"
done
g -C "$tmp/origin" commit -am "9.9.11"
g -C "$tmp/src" pull --ff-only
up --check
check "pulled by hand: check names the installed version" 'grep -q "9.9.11 is out (you have 9.9.9)" "$tmp/out"'
up
check "pulled by hand: update installs" 'grep -q "9.9.9 → 9.9.11" "$tmp/out" && grep -q "9.9.11" "$tmp/cfg/signpost/version.luau"'
up --check
check "pulled by hand: then up to date" 'grep -q "9.9.11 is up to date" "$tmp/out"'

# An install that fails, in the background: a red notice that says where the log is.
printf '#!/bin/sh\nexit 1\n' > "$tmp/origin/install.sh"
echo "9.9.10" > "$tmp/origin/VERSION"
g -C "$tmp/origin" commit -am "broken install"
if SIGNPOST_UPDATE_LOG="$HOME/.signpost-update.log" up; then echo "FAIL broken install accepted"; fail=1; fi
check "failed: red notice with the log" 'grep -q "update failed" "$tmp/notices" && grep -q "red" "$tmp/notices" && grep -q "Log: ~/.signpost-update.log" "$tmp/notices"'
rm -f "$tmp/notices"

# Local changes in the checkout that clash: refused, with a notice, nothing installed.
echo "mine" > "$tmp/src/VERSION"
g -C "$tmp/src" commit -am mine
echo "10.0.0" > "$tmp/origin/VERSION"
g -C "$tmp/origin" commit -am "10.0.0"
if up; then echo "FAIL diverged checkout accepted"; fail=1; fi
check "diverged: message" 'grep -q "changes of its own" "$tmp/out"'
check "diverged: gray notice, not a failure" 'grep -q "update Signpost from here" "$tmp/notices" && grep -q "gray" "$tmp/notices" && ! grep -q "red" "$tmp/notices"'

# Without a record of the install: refused.
rm "$tmp/cfg/.signpost-source"
if up; then echo "FAIL no record accepted"; fail=1; fi
check "no record: message" 'grep -q "run install.sh" "$tmp/out"'

if up --bogus; then echo "FAIL unknown flag accepted"; fail=1; fi

[ "$fail" = 0 ] && echo "ok: update-cli"
exit "$fail"
