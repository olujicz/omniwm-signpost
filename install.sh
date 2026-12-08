#!/bin/sh
# Install Signpost into an OmniWM config folder. Safe to run again: a copy you changed since the
# last install is moved to .backups/ first; an untouched one is just replaced. Never edits init.luau or shell.luau;
# it prints what to add.
#   ./install.sh [--link] [CONFIG_DIR]      default: ~/.config/omniwm
#   --link: symlink to this checkout instead of copying, so edits here go live when OmniWM reloads.
set -eu

usage() { echo "usage: install.sh [--link] [CONFIG_DIR]" >&2; exit 2; }

here=$(cd "$(dirname "$0")" && pwd)
link=0
dir=
for arg in "$@"; do
    case $arg in
        --link) link=1 ;;
        -h|--help) usage ;;
        -*) echo "signpost: unknown option $arg" >&2; usage ;;
        *) [ -z "$dir" ] || usage; dir=$arg ;;
    esac
done
dir=${dir:-${OMNIWM_CONFIG_DIR:-$HOME/.config/omniwm}}
bin=${SIGNPOST_BIN_DIR:-$HOME/.local/bin}
stamp=$(date +%Y%m%d-%H%M%S)-$$
backup="$dir/.backups/signpost-$stamp"

[ -d "$dir" ] || { echo "signpost: no OmniWM config at $dir" >&2; exit 1; }
# Installing into this checkout would replace (and so delete) the files it installs from.
case "$(cd "$dir" && pwd -P)/" in
    "$(cd "$here" && pwd -P)/"*) echo "signpost: $dir is inside this checkout; give your OmniWM config folder" >&2; exit 1 ;;
esac
# Nor may the checkout sit where Signpost installs (a clone at <config>/signpost): it would be
# moved to .backups/ as a changed copy, and then there'd be nothing to install from.
for rel in signpost shell/widgets/signpost shell/widgets/signpost-update; do
    [ -d "$dir/$rel" ] && [ ! -L "$dir/$rel" ] || continue
    case "$(cd "$here" && pwd -P)/" in
        "$(cd "$dir/$rel" && pwd -P)/"*)
            echo "signpost: this checkout is at $dir/$rel, where Signpost installs; clone it somewhere else, such as ~/Projects/omniwm-signpost" >&2
            exit 1 ;;
    esac
done

# A checksum of a folder's files, names included; each install records it in .installed, so a
# later run can tell an untouched copy (replace it) from one the user changed (back it up first).
# Finder's .DS_Store doesn't count as a change.
sum() {
    (cd "$1" && find . -type f ! -name .installed ! -name .DS_Store | LC_ALL=C sort |
        while IFS= read -r f; do printf '%s\n' "$f"; cat "$f"; done) | cksum
}
# The checksum before 0.1.0 (contents only), so an untouched older install isn't taken for changed.
oldsum() { find "$1" -type f ! -name .installed | LC_ALL=C sort | while IFS= read -r f; do cat "$f"; done | cksum; }
untouched() { # untouched SRC DEST: DEST is SRC, or the copy an install left there
    diff -rq -x .installed -x .DS_Store "$1" "$2" >/dev/null 2>&1 && return 0
    [ -f "$2/.installed" ] || return 1
    rec=$(cat "$2/.installed")
    [ "$(sum "$2")" = "$rec" ] || [ "$(oldsum "$2")" = "$rec" ]
}

# Everything is built in a staging folder first (on the same disk, so the moves below are
# renames): a copy that fails halfway leaves the installed one as it was. Then each piece is
# swapped in with two renames, so OmniWM, which reloads on any file change, never finds a
# folder missing for longer than that.
staging="$dir/.signpost-staging.$$"
trap 'rm -rf "$staging"' EXIT
trap 'exit 1' HUP INT TERM
rm -rf "$staging"; mkdir -p "$staging/new" "$staging/old"

stage() { # stage SRC REL: put what goes at $dir/REL in $staging/new/REL
    new="$staging/new/$2"
    mkdir -p "$(dirname "$new")"
    if [ "$link" = 1 ]; then
        ln -s "$1" "$new"
    else
        cp -R "$1" "$new"
        sum "$new" > "$new/.installed"
    fi
}
swap() { # swap SRC REL: replace $dir/REL with the staged copy; a changed one goes to $backup
    dest="$dir/$2"
    if [ -L "$dest" ]; then
        rm "$dest"
    elif [ -e "$dest" ]; then
        if untouched "$1" "$dest"; then
            mkdir -p "$(dirname "$staging/old/$2")"
            mv "$dest" "$staging/old/$2"
        else
            mkdir -p "$(dirname "$backup/$2")"
            mv "$dest" "$backup/$2"
        fi
    fi
    mkdir -p "$(dirname "$dest")"
    mv "$staging/new/$2" "$dest"
}

# The widget halves first and the config half last: a reload in between still runs the old config.
stage "$here/shell/widgets/signpost" "shell/widgets/signpost"
stage "$here/shell/widgets/signpost-update" "shell/widgets/signpost-update"
stage "$here/config/signpost" "signpost"
swap "$here/shell/widgets/signpost" "shell/widgets/signpost"
swap "$here/shell/widgets/signpost-update" "shell/widgets/signpost-update"
swap "$here/config/signpost" "signpost"
# The commands get the same care: each one's checksum is kept next to the config (a bin folder
# is no place for extra files), and a copy changed since is backed up before it is replaced.
mkdir -p "$bin"
for name in signpost-notice signpost-update; do
    cli="$bin/$name"
    cli_sum="$dir/.$name.installed"
    if [ -L "$cli" ]; then
        rm "$cli"
    elif [ -e "$cli" ]; then
        if cmp -s "$here/bin/$name" "$cli" ||
            { [ -f "$cli_sum" ] && [ "$(cksum < "$cli")" = "$(cat "$cli_sum")" ]; }; then
            rm -f "$cli"
        else
            mkdir -p "$backup/bin"
            mv "$cli" "$backup/bin/$name"
        fi
    fi
    if [ "$link" = 1 ]; then
        ln -s "$here/bin/$name" "$cli"
        rm -f "$cli_sum"
    else
        # Copied next to it, then renamed: never half a command.
        cp "$here/bin/$name" "$cli.new.$$"
        chmod +x "$cli.new.$$"
        mv "$cli.new.$$" "$cli"
        cksum < "$cli" > "$cli_sum"
    fi
done
# Where this install came from, for signpost-update: the checkout, "link" or "copy", and the
# folder the commands went to. signpost-update installs a release from a staged export of the
# checkout, and names the checkout in SIGNPOST_SOURCE.
source=${SIGNPOST_SOURCE:-$here}
printf '%s\n%s\n%s\n' "$source" "$([ "$link" = 1 ] && echo link || echo copy)" "$bin" > "$dir/.signpost-source"
# Written last: the version of a complete install. signpost-update reinstalls when it's missing
# or differs, so an install that broke off can be finished by running the update again.
cat "$here/VERSION" > "$dir/.signpost-installed"

how=installed; [ "$link" = 1 ] && how="linked from $here"
echo "signpost $(cat "$here/VERSION") $how into $dir"
if [ -d "$backup" ]; then
    echo "  your changed copy is in $backup"
fi
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo "  note: $bin is not on your PATH, so signpost-notice and signpost-update won't be found by name" ;;
esac

grep -q 'signpost/setup' "$dir/init.luau" 2>/dev/null || cat <<'MSG'

Add to init.luau (once):
  require("./signpost/setup")()
MSG
if [ ! -f "$dir/shell/shell.luau" ]; then
    cat <<'MSG'

Create shell/shell.luau:
  return {
      profile = "default",
      profiles = {
          default = {
              island = { root = "signpost", displays = "all", width = 8192, height = 8192, fullscreen = "hide" },
          },
      },
  }
MSG
elif ! grep -v '^[[:space:]]*--' "$dir/shell/shell.luau" | grep -Eq "root[[:space:]]*=[[:space:]]*[\"']signpost[\"']"; then
    cat <<'MSG'

In shell/shell.luau, set your profile's island (this replaces the island you have now;
keep only one `island =` in the profile):
  island = { root = "signpost", displays = "all", width = 8192, height = 8192, fullscreen = "hide" },
MSG
fi
echo
echo "OmniWM reloads on its own when config files change; restart OmniWM if nothing shows."
