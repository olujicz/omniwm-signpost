#!/bin/sh
# Make a release: scripts/release.sh X.Y.Z
# Sets the version in VERSION and both version.luau files, turns the changelog's "Unreleased"
# section into "X.Y.Z (date)", runs the tests, commits and tags vX.Y.Z. It pushes nothing: the
# push (printed at the end) is what users see as an update, so look over the result first.
set -eu
cd "$(dirname "$0")/.."
new=${1:-}
echo "$new" | grep -Eq '^[0-9]+\.[0-9]+\.[0-9]+$' || { echo "usage: scripts/release.sh X.Y.Z" >&2; exit 2; }
old=$(cat VERSION)
[ "$(git symbolic-ref --quiet --short HEAD)" = main ] || { echo "release: not on main" >&2; exit 1; }
[ -z "$(git status --porcelain)" ] || { echo "release: uncommitted changes" >&2; exit 1; }
# This main must contain origin's: a main that is behind or went its own way can't be pushed, and
# a tag pushed without it would hand users a commit that isn't on main.
git fetch --quiet origin main || { echo "release: can't fetch origin's main" >&2; exit 1; }
git merge-base --is-ancestor FETCH_HEAD HEAD \
    || { echo "release: main is behind origin/main or went its own way; pull (or rebase) first" >&2; exit 1; }
# Users update to the highest vX.Y.Z on origin, so the new one must be above every release
# there, not only above VERSION. (A tag only in this checkout, such as one left from before a
# version restart, is a leftover: delete it with `git tag -d`.)
tags=$(git ls-remote --tags --refs origin 'refs/tags/v*') || { echo "release: can't list origin's tags" >&2; exit 1; }
remote=$(printf '%s\n' "$tags" | sed -n 's#.*refs/tags/v\([0-9][0-9]*\.[0-9][0-9]*\.[0-9][0-9]*\)$#\1#p')
! git rev-parse -q --verify "refs/tags/v$new" >/dev/null || { echo "release: v$new exists here (git tag -d v$new if it's a leftover)" >&2; exit 1; }
newest=$(printf '%s\n%s\n%s\n' "$old" "$remote" "$new" | sed '/^$/d' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
above=$(printf '%s\n%s\n' "$old" "$remote" | sed '/^$/d' | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
[ "$new" != "$above" ] && [ "$newest" = "$new" ] || { echo "release: $new is not newer than $above" >&2; exit 1; }
# Something to release: the Unreleased section has an entry.
awk '/^## Unreleased/{u=1; next} /^## /{u=0} u && /^- /{found=1} END{exit !found}' CHANGELOG.md \
    || { echo "release: CHANGELOG.md has nothing under ## Unreleased" >&2; exit 1; }

printf '%s\n' "$new" > VERSION
for f in config/signpost/version.luau shell/widgets/signpost/version.luau; do
    sed -i.bak "s/^return \"$old\"$/return \"$new\"/" "$f" && rm "$f.bak"
    grep -qx "return \"$new\"" "$f" || { echo "release: $f doesn't say $old; set it by hand (git checkout . to undo)" >&2; exit 1; }
done
today=$(date +%Y-%m-%d)
awk -v v="$new" -v d="$today" '!done && /^## Unreleased/{print; print ""; print "## " v " (" d ")"; done=1; next} {print}' \
    CHANGELOG.md > CHANGELOG.md.new && mv CHANGELOG.md.new CHANGELOG.md
sh tests/run.sh >/dev/null || { echo "release: tests fail; nothing committed (git checkout . to undo)" >&2; exit 1; }
git commit --quiet -am "Release $new"
# Signed when git has a key to sign with, so `signpost.verifyTags` (CONTRIBUTING.md) accepts it;
# else unsigned, whatever tag.gpgSign says, and said so. A tag that fails (a key that can't
# sign, a passphrase not given) takes the release commit back, so the release can run again.
if [ -n "$(git config user.signingkey)" ]; then
    git tag -s "v$new" -m "Signpost $new" || {
        git reset --quiet --hard HEAD~1
        echo "release: couldn't sign v$new; nothing released (fix signing, then run this again)" >&2
        exit 1
    }
else
    git -c tag.gpgSign=false tag -a "v$new" -m "Signpost $new"
    echo "release: v$new is not signed (no user.signingkey): updaters with signpost.verifyTags refuse it" >&2
fi
echo "Released $new locally. To publish it (--atomic: both or neither):"
echo "  git push --atomic origin main v$new"
