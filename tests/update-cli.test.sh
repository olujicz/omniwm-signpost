#!/bin/sh
# Run: tests/run.sh (or: sh tests/update-cli.test.sh). bin/signpost-update against throwaway
# git repositories: a copy of this checkout as "origin", a clone installed into a throwaway
# config, then releases tagged on origin. omniwmctl is a stub: the update shows no notices.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
command -v git >/dev/null 2>&1 || { echo "FAIL update-cli: needs git"; exit 1; }
tmp=$(mktemp -d "${TMPDIR:-/tmp}/signpost update.XXXXXX")
tmp=$(cd "$tmp" && pwd)
trap 'rm -rf "$tmp"' EXIT
# A home of its own: nothing here may write to the real one (a log, a command in ~/.local/bin).
mkdir "$tmp/home"
export HOME="$tmp/home"
fail=0
check() { if eval "$2"; then :; else echo "FAIL $1"; fail=1; fi; }
g() { git -c user.name=test -c user.email=test@example.com -c init.defaultBranch=main -c tag.gpgSign=false -c commit.gpgSign=false "$@" >/dev/null 2>&1; }
# release V: set the version everywhere on origin, commit, tag vV.
release() {
    cur=$(cat "$tmp/origin/VERSION")
    for f in VERSION config/signpost/version.luau shell/widgets/signpost/version.luau; do
        sed -i.bak "s/$cur/$1/" "$tmp/origin/$f" && rm "$tmp/origin/$f.bak"
    done
    g -C "$tmp/origin" commit -am "$1"
    g -C "$tmp/origin" tag "v$1"
}

# origin: this working tree as one commit, tagged as a release.
mkdir "$tmp/origin"
(cd "$here" && tar cf - --exclude .git --exclude docs/images .) | (cd "$tmp/origin" && tar xf -)
g -C "$tmp/origin" init
g -C "$tmp/origin" add -A
g -C "$tmp/origin" commit -m start
old=$(cat "$tmp/origin/VERSION")

mkdir -p "$tmp/cfg" "$tmp/stub"
printf '#!/bin/sh\nprintf "%%s\\n" "$*" >> "%s/notices"\n' "$tmp" > "$tmp/stub/omniwmctl"
chmod +x "$tmp/stub/omniwmctl"
export PATH="$tmp/stub:$PATH" OMNIWM_CONFIG_DIR="$tmp/cfg"
g clone "$tmp/origin" "$tmp/src"
SIGNPOST_BIN_DIR="$tmp/bin" "$tmp/src/install.sh" "$tmp/cfg" >/dev/null
# SIGNPOST_BIN_DIR is not set from here on: the update finds the folder in the install's record.
up() { "$tmp/bin/signpost-update" "$@" >"$tmp/out" 2>&1; }

if up --check; then echo "FAIL no release accepted"; fail=1; fi
check "no release: message" 'grep -q "no vX.Y.Z tag" "$tmp/out"'
g -C "$tmp/origin" tag "v$old"
up --check
check "check: up to date" 'grep -q "$old is up to date" "$tmp/out"'
up
check "update: nothing to do" 'grep -q "up to date" "$tmp/out"'

# A checkout in a worktree (.git is a file there) is a checkout too.
g -C "$tmp/src" worktree add "$tmp/wt"
sed -i.bak "1s#.*#$tmp/wt#" "$tmp/cfg/.signpost-source" && rm "$tmp/cfg/.signpost-source.bak"
up --check || :
check "worktree: accepted" 'grep -q "is up to date" "$tmp/out"'
sed -i.bak "1s#.*#$tmp/src#" "$tmp/cfg/.signpost-source" && rm "$tmp/cfg/.signpost-source.bak"

# An origin that doesn't answer: said so, nothing changed.
g -C "$tmp/src" remote set-url origin "$tmp/nowhere"
if up --check; then echo "FAIL unreachable origin accepted"; fail=1; fi
check "unreachable: message" 'grep -q "didn.t answer" "$tmp/out"'
g -C "$tmp/src" remote set-url origin "$tmp/origin"

# Pushes to main between releases are not updates, even with a new VERSION.
echo "-- unreleased" >> "$tmp/origin/config/signpost/setup.luau"
g -C "$tmp/origin" commit -am "work in progress"
up --check
check "untagged push: still up to date" 'grep -q "$old is up to date" "$tmp/out"'

# A release: installed from the tag, the checkout's branch and its own changes left alone.
release 9.9.9
srchead=$(git -C "$tmp/src" rev-parse HEAD)
echo "-- mine, uncommitted" >> "$tmp/src/config/signpost/core.luau"
up --check
check "check: newer" 'grep -q "9.9.9 is out (you have $old)" "$tmp/out"'
check "check: changes nothing" 'grep -q "$old" "$tmp/cfg/signpost/version.luau"'
up
check "update: says so" 'grep -q "$old → 9.9.9" "$tmp/out"'
check "update: config half" 'grep -q "9.9.9" "$tmp/cfg/signpost/version.luau"'
check "update: widget half" 'grep -q "9.9.9" "$tmp/cfg/shell/widgets/signpost/version.luau"'
check "update: release content" 'grep -q "unreleased" "$tmp/cfg/signpost/setup.luau"'
check "update: no uncommitted changes from the checkout" '! grep -q "mine, uncommitted" "$tmp/cfg/signpost/core.luau"'
check "update: checkout untouched" '[ "$(git -C "$tmp/src" rev-parse HEAD)" = "$srchead" ] && grep -q "mine, uncommitted" "$tmp/src/config/signpost/core.luau"'
check "update: record still names the checkout" '[ "$(sed -n 1p "$tmp/cfg/.signpost-source")" = "$tmp/src" ]'
check "update: commands into the recorded folder" '[ -x "$tmp/bin/signpost-update" ] && [ ! -e "$HOME/.local/bin" ]'
check "update: still a copy" '[ ! -L "$tmp/cfg/signpost" ]'
check "update: no notice" '[ ! -f "$tmp/notices" ]'
up --check
check "then up to date" 'grep -q "9.9.9 is up to date" "$tmp/out"'

# A version that is no release (any more), such as one from before versions restarted: due.
for f in "$tmp/cfg/signpost/version.luau" "$tmp/cfg/shell/widgets/signpost/version.luau"; do
    sed -i.bak "s/9\.9\.9/10.8.0/" "$f" && rm "$f.bak"
done
# ... unless the checkout has it as a tag: a release made there and not pushed yet.
g -C "$tmp/src" tag v10.8.0
up --check || :
check "unpushed release: no downgrade" 'grep -q "10.8.0 is up to date" "$tmp/out"'
g -C "$tmp/src" tag -d v10.8.0
up --check
check "retired version: due" 'grep -q "9.9.9 is out (you have 10.8.0)" "$tmp/out"'
up
check "retired version: installed" 'grep -q "9.9.9" "$tmp/cfg/signpost/version.luau"'

# An install that fails: said so, the old install kept.
printf '#!/bin/sh\nexit 1\n' > "$tmp/origin/install.sh"
release 9.9.14
if up; then echo "FAIL broken install accepted"; fail=1; fi
check "failed: message" 'grep -q "install.sh failed" "$tmp/out"'
check "failed: old install kept" 'grep -q "9.9.9" "$tmp/cfg/signpost/version.luau"'
check "failed: no notice" '[ ! -f "$tmp/notices" ]'

# A linked install follows its checkout: nothing fetched.
SIGNPOST_BIN_DIR="$tmp/bin" "$tmp/src/install.sh" --link "$tmp/cfg" >/dev/null
up --check
check "linked: up to date" 'grep -q "up to date (linked" "$tmp/out"'
# ... even when the checkout moves on: it is already live.
echo 9.9.99 > "$tmp/src/VERSION"
up
check "linked, moved on: nothing to do" 'grep -q "up to date (linked" "$tmp/out"'

# A record with no checkout on its first line: refused, not run against the repository the
# current folder is in (here origin, which has releases).
cp "$tmp/cfg/.signpost-source" "$tmp/source.keep"
sed -i.bak '1s#.*##' "$tmp/cfg/.signpost-source" && rm "$tmp/cfg/.signpost-source.bak"
if (cd "$tmp/origin" && "$tmp/bin/signpost-update" --check >"$tmp/out" 2>&1); then echo "FAIL empty checkout accepted"; fail=1; fi
check "empty checkout: message" 'grep -q "names no checkout" "$tmp/out"'
check "empty checkout: nothing from the current folder" '! grep -q "is out\|up to date" "$tmp/out"'
cp "$tmp/source.keep" "$tmp/cfg/.signpost-source"

# Without a record of the install: refused.
rm "$tmp/cfg/.signpost-source"
if up; then echo "FAIL no record accepted"; fail=1; fi
check "no record: message" 'grep -q "run install.sh" "$tmp/out"'

if up --bogus; then echo "FAIL unknown flag accepted"; fail=1; fi
if up --background; then echo "FAIL --background accepted"; fail=1; fi

[ "$fail" = 0 ] && echo "ok: update-cli"
exit "$fail"
