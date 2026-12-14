#!/bin/sh
# Run: tests/run.sh (or: sh tests/release.test.sh). scripts/release.sh in a throwaway copy of this
# checkout with a bare "origin"; the copy's own test run is a stub, so this doesn't run itself.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
command -v git >/dev/null 2>&1 || { echo "FAIL release: needs git"; exit 1; }
tmp=$(mktemp -d "${TMPDIR:-/tmp}/signpost release.XXXXXX")
tmp=$(cd "$tmp" && pwd)
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then :; else echo "FAIL $1"; fail=1; fi; }
g() { git -c user.name=test -c user.email=test@example.com -c init.defaultBranch=main -c tag.gpgSign=false -c commit.gpgSign=false "$@" >/dev/null 2>&1; }

co="$tmp/co"; mkdir "$co"
(cd "$here" && tar cf - --exclude .git --exclude docs/images .) | (cd "$co" && tar xf -)
printf '#!/bin/sh\nexit 0\n' > "$co/tests/run.sh"
old=$(cat "$co/VERSION")
# Something under Unreleased, whatever the real changelog has there today.
awk '{print} /^## Unreleased/{print ""; print "- A change."}' "$co/CHANGELOG.md" > "$co/c" && mv "$co/c" "$co/CHANGELOG.md"
g init --bare "$tmp/origin.git"
g -C "$co" init
g -C "$co" remote add origin "$tmp/origin.git"
g -C "$co" add -A
g -C "$co" commit -m start
g -C "$co" tag -a "v$old" -m "$old"
g -C "$co" push origin main "v$old"
for kv in user.name=test user.email=test@example.com tag.gpgSign=false commit.gpgSign=false user.signingkey=; do
    g -C "$co" config "${kv%%=*}" "${kv#*=}"
done
rel() { (cd "$co" && sh scripts/release.sh "$@") >"$tmp/out" 2>&1; }

# A tag left only in this checkout (from before a version restart): named, and how to drop it.
g -C "$co" tag -a v50.0.0 -m leftover
if rel 50.0.0; then echo "FAIL leftover tag accepted"; fail=1; fi
check "leftover tag: says so" 'grep -q "v50.0.0 exists here" "$tmp/out" && grep -q "git tag -d" "$tmp/out"'
g -C "$co" tag -d v50.0.0

# Below a release on origin (one VERSION here doesn't know about): refused.
g -C "$co" tag -a v40.0.0 -m other; g -C "$co" push origin v40.0.0; g -C "$co" tag -d v40.0.0
if rel 39.0.0; then echo "FAIL below origin accepted"; fail=1; fi
check "below origin: says so" 'grep -q "not newer than 40.0.0" "$tmp/out"'

# Not newer than VERSION: refused.
if rel "$old"; then echo "FAIL same version accepted"; fail=1; fi

# Behind origin/main (someone pushed): refused before anything changes.
g clone "$tmp/origin.git" "$tmp/other"
echo "- elsewhere" >> "$tmp/other/README.md"
g -C "$tmp/other" -c user.name=test -c user.email=test@example.com commit -am elsewhere
g -C "$tmp/other" push origin main
head=$(git -C "$co" rev-parse HEAD)
if rel 41.0.0; then echo "FAIL behind origin accepted"; fail=1; fi
check "behind origin: says so" 'grep -q "behind origin/main" "$tmp/out"'
check "behind origin: nothing changed" '[ "$(git -C "$co" rev-parse HEAD)" = "$head" ] && [ "$(cat "$co/VERSION")" = "$old" ]'
g -C "$co" pull --quiet --no-rebase origin main

# A release: versions set everywhere, changelog dated, committed and tagged, nothing pushed.
rel 41.0.0
check "release: says so" 'grep -q "Released 41.0.0" "$tmp/out"'
check "release: VERSION" '[ "$(cat "$co/VERSION")" = 41.0.0 ]'
check "release: version.luau both" 'grep -qx "return \"41.0.0\"" "$co/config/signpost/version.luau" && grep -qx "return \"41.0.0\"" "$co/shell/widgets/signpost/version.luau"'
check "release: changelog" 'grep -q "^## 41.0.0 (" "$co/CHANGELOG.md" && grep -q "^## Unreleased" "$co/CHANGELOG.md"'
check "release: tagged" 'git -C "$co" rev-parse -q --verify refs/tags/v41.0.0 >/dev/null'
check "release: clean tree" '[ -z "$(git -C "$co" status --porcelain)" ]'
check "release: not pushed" '! git -C "$co" ls-remote --tags origin | grep -q v41.0.0'
check "release: atomic push" 'grep -q "git push --atomic origin main v41.0.0" "$tmp/out"'
check "release: unsigned, said so" 'grep -q "not signed" "$tmp/out"'

# A tag that can't be signed: the release commit is taken back, so it can run again.
awk '{print} /^## Unreleased/{print ""; print "- Signed."}' "$co/CHANGELOG.md" > "$co/c" && mv "$co/c" "$co/CHANGELOG.md"
g -C "$co" commit -am "entry"
head=$(git -C "$co" rev-parse HEAD)
g -C "$co" config user.signingkey nokey
g -C "$co" config gpg.program false
if rel 41.1.0; then echo "FAIL unsignable tag accepted"; fail=1; fi
check "signing fails: says so" 'grep -q "couldn.t sign v41.1.0" "$tmp/out"'
check "signing fails: nothing released" '[ "$(git -C "$co" rev-parse HEAD)" = "$head" ] && [ "$(cat "$co/VERSION")" = 41.0.0 ] && [ -z "$(git -C "$co" status --porcelain)" ] && ! git -C "$co" rev-parse -q --verify refs/tags/v41.1.0 >/dev/null'
# No key but tag.gpgSign on: unsigned, as it says (git isn't asked to sign).
g -C "$co" config user.signingkey ""
g -C "$co" config tag.gpgSign true
rel 41.1.0
check "no key, gpgSign on: released" 'git -C "$co" rev-parse -q --verify refs/tags/v41.1.0 >/dev/null'
check "no key, gpgSign on: unsigned, said so" 'grep -q "not signed" "$tmp/out" && ! git -C "$co" cat-file -p v41.1.0 | grep -q "BEGIN PGP"'
g -C "$co" config tag.gpgSign false

# A version.luau that doesn't say the old version: stopped before anything is committed.
echo "- Another." > "$tmp/entry"
awk -v f="$tmp/entry" '{print} /^## Unreleased/{print ""; while ((getline l < f) > 0) print l}' "$co/CHANGELOG.md" > "$co/c" && mv "$co/c" "$co/CHANGELOG.md"
printf 'return "0.0.1"\n' > "$co/shell/widgets/signpost/version.luau"
g -C "$co" commit -am "drift"
head=$(git -C "$co" rev-parse HEAD)
if rel 42.0.0; then echo "FAIL drifted version.luau accepted"; fail=1; fi
check "drift: says which file" 'grep -q "shell/widgets/signpost/version.luau" "$tmp/out"'
check "drift: nothing committed" '[ "$(git -C "$co" rev-parse HEAD)" = "$head" ] && ! git -C "$co" rev-parse -q --verify refs/tags/v42.0.0 >/dev/null'

[ "$fail" = 0 ] && echo "ok: release"
exit "$fail"
