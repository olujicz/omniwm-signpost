#!/bin/sh
# Install Signpost into an OmniWM config folder. Safe to run again: a copy you changed since the
# last install is moved to .backups/ first; an untouched one is just replaced. Never edits init.luau or shell.luau;
# it prints what to add.
#   ./install.sh [--link | --uninstall] [CONFIG_DIR]      default: ~/.config/omniwm
#   --link: symlink to this checkout instead of copying, so edits here go live when OmniWM reloads.
#   --uninstall: remove what an install put there (a copy you changed goes to .backups/ first).
set -eu

usage() { echo "usage: install.sh [--link | --uninstall] [CONFIG_DIR]" >&2; exit 2; }

here=$(cd "$(dirname "$0")" && pwd)
link=0
uninstall=0
dir=
for arg in "$@"; do
    case $arg in
        --link) link=1 ;;
        --uninstall) uninstall=1 ;;
        -h|--help) usage ;;
        -*) echo "signpost: unknown option $arg" >&2; usage ;;
        *) [ -z "$dir" ] || usage; dir=$arg ;;
    esac
done
[ "$link" = 1 ] && [ "$uninstall" = 1 ] && usage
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
for rel in signpost shell/widgets/signpost; do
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

# A Luau file without its comments (-- to the end of a line, and --[[ … ]] blocks), so a line the
# user commented out doesn't count. Empty when the file is missing.
code() {
    awk '{
        line = $0; out = ""
        while (line != "") {
            if (inblock) { i = index(line, "]]"); if (!i) break; line = substr(line, i + 2); inblock = 0; continue }
            i = index(line, "--"); if (!i) { out = out line; break }
            out = out substr(line, 1, i - 1); rest = substr(line, i + 2)
            if (substr(rest, 1, 2) == "[[") { inblock = 1; line = substr(rest, 3); continue }
            break
        }
        print out
    }' "$1" 2>/dev/null || :
}
requires() { code "$dir/init.luau" | grep -q 'signpost/setup'; }
island_root() { code "$dir/shell/shell.luau" | grep -Eq "root[[:space:]]*=[[:space:]]*[\"']signpost[\"']"; }

# What earlier versions left that this one has no use for. Sets `retired` when the old bar
# widget was there.
retire() {
    # Left by versions up to 0.3.0: the update bar widget (gone in 0.4.0; one you changed is backed up
    # first), the completion record and the background update's lock and log.
    retired=0
    old="$dir/shell/widgets/signpost-update"
    if [ -L "$old" ]; then rm "$old"; retired=1
    elif [ -d "$old" ]; then
        { [ -f "$old/.installed" ] && { [ "$(sum "$old")" = "$(cat "$old/.installed")" ] || [ "$(oldsum "$old")" = "$(cat "$old/.installed")" ]; }; } \
            || { mkdir -p "$backup/shell/widgets"; cp -R "$old" "$backup/shell/widgets/signpost-update"; }
        rm -rf "$old"; retired=1
    fi
    rm -rf "$dir/.signpost-installed" "$dir/.signpost-update.log" "$dir/.signpost-update.lock" "$dir/.signpost-update.lock.takeover"
    # Left by versions up to 0.4.0: the signpost-update command (a copy you changed is backed up
    # first, a link to another checkout is left alone) and its record of where Signpost came from.
    cli="$bin/signpost-update"
    if [ -L "$cli" ]; then
        case "$(readlink "$cli")" in "$here"/*) rm "$cli" ;; esac
    elif [ -f "$cli" ]; then
        { [ -f "$dir/.signpost-update.installed" ] && [ "$(cksum < "$cli")" = "$(cat "$dir/.signpost-update.installed")" ]; } \
            || { mkdir -p "$backup/bin"; cp "$cli" "$backup/bin/signpost-update"; }
        rm "$cli"
    fi
    rm -f "$dir/.signpost-update.installed" "$dir/.signpost-source"
}

# --uninstall: Signpost's folders and command go; a copy changed since the last install is backed
# up first. init.luau and shell.luau must stop using it first: OmniWM's next reload would fail
# without the config half, and the island would lose its root widget.
if [ "$uninstall" = 1 ]; then
    if requires; then
        echo "signpost: init.luau still requires signpost/setup; remove that line first, then run this again" >&2
        exit 1
    fi
    if island_root; then
        echo "signpost: shell/shell.luau still uses signpost as the island root; set it back to what it was, then run this again" >&2
        exit 1
    fi
    removed=0
    for pair in config/signpost:signpost shell/widgets/signpost:shell/widgets/signpost; do
        rel=${pair#*:} dest="$dir/${pair#*:}"
        if [ -L "$dest" ]; then rm "$dest"; removed=1
        elif [ -d "$dest" ]; then
            untouched "$here/${pair%%:*}" "$dest" || { mkdir -p "$(dirname "$backup/$rel")"; cp -R "$dest" "$backup/$rel"; }
            rm -rf "$dest"; removed=1
        fi
    done
    cli="$bin/signpost-notice"
    if [ -L "$cli" ]; then
        # Only a link into this checkout: one into another checkout is that one's install.
        case "$(readlink "$cli")" in "$here"/*) rm "$cli"; removed=1 ;; esac
    elif [ -f "$cli" ]; then
        { [ -f "$dir/.signpost-notice.installed" ] && [ "$(cksum < "$cli")" = "$(cat "$dir/.signpost-notice.installed")" ]; } \
            || { mkdir -p "$backup/bin"; cp "$cli" "$backup/bin/signpost-notice"; }
        rm "$cli"; removed=1
    fi
    rm -f "$dir/.signpost-notice.installed"
    retire
    if [ "$removed" = 1 ]; then echo "signpost removed from $dir"; else echo "signpost: nothing installed in $dir"; fi
    if [ -d "$backup" ]; then
        echo "  your changed copy is in $backup"
    fi
    exit 0
fi

# Everything is copied to a staging folder first: a copy that fails halfway leaves the installed
# one as it was. Then the installed folders are brought in step file by file, each file written
# in place. OmniWM reloads when a file it loaded changes, and it watches the files themselves:
# a folder moved or deleted under it leaves it watching nothing, stuck on the old version (and
# a reload that lands while a folder is missing fails). Writing in place keeps every watched
# file where it is, and the last write is followed by a reload of the whole new version.
staging="$dir/.signpost-staging.$$"
trap 'rm -rf "$staging"' EXIT
trap 'exit 1' HUP INT TERM
rm -rf "$staging"; mkdir -p "$staging"

stage() { # stage SRC REL: copy SRC to $staging/REL
    mkdir -p "$(dirname "$staging/$2")"
    cp -R "$1" "$staging/$2"
    sum "$staging/$2" > "$staging/$2/.installed"
}
# sync FROM DEST: make folder DEST hold what FROM holds, writing each changed file in place,
# then removing files FROM doesn't have. `last` (a file at the top of FROM) is written last of all;
# a file of that name deeper down is synced like any other.
sync() {
    from=$1 to=$2
    (cd "$from" && find . -type f ! -path "./$last" | LC_ALL=C sort) | while IFS= read -r f; do
        if ! cmp -s "$from/$f" "$to/$f"; then
            mkdir -p "$(dirname "$to/$f")"
            cat "$from/$f" > "$to/$f"
        fi
    done
    (cd "$to" && find . -type f ! -name .DS_Store | LC_ALL=C sort) | while IFS= read -r f; do
        [ -e "$from/$f" ] || rm -f "$to/$f"
    done
    find "$to" -mindepth 1 -type d -empty -delete 2>/dev/null || :
    if [ -n "$last" ] && [ -f "$from/$last" ]; then cat "$from/$last" > "$to/$last"; fi
}
place() { # place SRC REL: install SRC at $dir/REL; a copy the user changed goes to $backup first
    dest="$dir/$2"
    if [ "$link" = 1 ]; then
        if [ -L "$dest" ]; then rm "$dest"
        elif [ -e "$dest" ]; then
            untouched "$1" "$dest" || { mkdir -p "$(dirname "$backup/$2")"; cp -R "$dest" "$backup/$2"; }
            rm -rf "$dest"
        fi
        mkdir -p "$(dirname "$dest")"
        ln -s "$1" "$dest"
        return
    fi
    if [ -L "$dest" ] || [ ! -d "$dest" ]; then
        # Nothing there yet, or a link: a fresh folder.
        rm -f "$dest"
        mkdir -p "$(dirname "$dest")"
        mv "$staging/$2" "$dest"
        return
    fi
    untouched "$1" "$dest" || { mkdir -p "$(dirname "$backup/$2")"; cp -R "$dest" "$backup/$2"; }
    sync "$staging/$2" "$dest"
}

# The widget halves first and the config half last, its entry point (setup.luau, which
# init.luau requires) written after every other file, so the final reload sees all of it.
if [ "$link" = 0 ]; then
    stage "$here/shell/widgets/signpost" "shell/widgets/signpost"
    stage "$here/config/signpost" "signpost"
fi
last=init.luau
place "$here/shell/widgets/signpost" "shell/widgets/signpost"
last=setup.luau
place "$here/config/signpost" "signpost"
# The commands get the same care: each one's checksum is kept next to the config (a bin folder
# is no place for extra files), and a copy changed since is backed up before it is replaced.
mkdir -p "$bin"
for name in signpost-notice; do
    cli="$bin/$name"
    cli_sum="$dir/.$name.installed"
    # An untouched copy or a link stays until the new one replaces it: a copy that fails leaves
    # a working command.
    if [ ! -L "$cli" ] && [ -e "$cli" ] && ! cmp -s "$here/bin/$name" "$cli" &&
        ! { [ -f "$cli_sum" ] && [ "$(cksum < "$cli")" = "$(cat "$cli_sum")" ]; }; then
        mkdir -p "$backup/bin"
        mv "$cli" "$backup/bin/$name"
    fi
    if [ "$link" = 1 ]; then
        ln -s "$here/bin/$name" "$cli.new.$$"
        mv -f "$cli.new.$$" "$cli"
        rm -f "$cli_sum"
    else
        # Copied next to it, then renamed over it: never half a command, and never none.
        cp "$here/bin/$name" "$cli.new.$$"
        chmod +x "$cli.new.$$"
        mv "$cli.new.$$" "$cli"
        cksum < "$cli" > "$cli_sum"
    fi
done
retire

how=installed; [ "$link" = 1 ] && how="linked from $here"
echo "signpost $(cat "$here/VERSION") $how into $dir"
if [ -d "$backup" ]; then
    echo "  your changed copy is in $backup"
fi
# Named only while a bar still lists it (comments aside).
if [ "$retired" = 1 ] && code "$dir/shell/shell.luau" | grep -q '"signpost-update"'; then
    echo "  removed the signpost-update bar widget: take \"signpost-update\" out of your bar in shell/shell.luau"
fi
case ":$PATH:" in
    *":$bin:"*) ;;
    *) echo "  note: $bin is not on your PATH, so signpost-notice won't be found by name" ;;
esac

requires || cat <<'MSG'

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
              island = { root = "signpost", displays = "all", sizing = "display", fullscreen = "hide" },
          },
      },
  }

On OmniWM 0.9.0, use width = 8192, height = 8192 in place of sizing = "display".
MSG
elif ! island_root; then
    cat <<'MSG'

In shell/shell.luau, set your profile's island (this replaces the island you have now;
keep only one `island =` in the profile):
  island = { root = "signpost", displays = "all", sizing = "display", fullscreen = "hide" },

On OmniWM 0.9.0, use width = 8192, height = 8192 in place of sizing = "display".
MSG
fi
echo
echo "OmniWM reloads on its own when config files change; restart OmniWM if nothing shows."
