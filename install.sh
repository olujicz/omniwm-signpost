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

# A checksum of a folder's files; each install records it in .installed, so a later run can
# tell an untouched copy (replace it) from one the user changed (back it up first).
sum() { find "$1" -type f ! -name .installed | LC_ALL=C sort | while IFS= read -r f; do cat "$f"; done | cksum; }

place() { # place SRC REL: install SRC at $dir/REL
    dest="$dir/$2"
    if [ -L "$dest" ]; then
        rm "$dest"
    elif [ -e "$dest" ]; then
        if diff -rq -x .installed "$1" "$dest" >/dev/null 2>&1 ||
            { [ -f "$dest/.installed" ] && [ "$(sum "$dest")" = "$(cat "$dest/.installed")" ]; }; then
            rm -rf "$dest"
        else
            mkdir -p "$(dirname "$backup/$2")"
            mv "$dest" "$backup/$2"
        fi
    fi
    mkdir -p "$(dirname "$dest")"
    if [ "$link" = 1 ]; then
        ln -s "$1" "$dest"
    else
        cp -R "$1" "$dest"
        sum "$dest" > "$dest/.installed"
    fi
}

place "$here/config/signpost" "signpost"
place "$here/shell/widgets/signpost" "shell/widgets/signpost"
place "$here/shell/widgets/signpost-update" "shell/widgets/signpost-update"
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
        cp "$here/bin/$name" "$cli"
        chmod +x "$cli"
        cksum < "$cli" > "$cli_sum"
    fi
done
# Where this install came from, for signpost-update: the checkout, then "link" or "copy".
printf '%s\n%s\n' "$here" "$([ "$link" = 1 ] && echo link || echo copy)" > "$dir/.signpost-source"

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
