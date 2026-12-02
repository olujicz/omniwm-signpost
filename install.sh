#!/bin/sh
# Install Signpost into an OmniWM config folder. Safe to run again: existing copies are
# moved to .backups/ first. Never edits init.luau or shell.luau; it prints what to add.
#   ./install.sh [--link] [CONFIG_DIR]      default: ~/.config/omniwm
#   --link: symlink to this checkout instead of copying, so edits here go live on Reload Config.
set -eu

here=$(cd "$(dirname "$0")" && pwd)
link=0
if [ "${1:-}" = --link ]; then link=1; shift; fi
dir=${1:-${OMNIWM_CONFIG_DIR:-$HOME/.config/omniwm}}
bin=${SIGNPOST_BIN_DIR:-$HOME/.local/bin}
stamp=$(date +%Y%m%d-%H%M%S)

[ -d "$dir" ] || { echo "signpost: no OmniWM config at $dir" >&2; exit 1; }

place() { # place SRC DEST
    if [ -L "$2" ]; then
        rm "$2"
    elif [ -e "$2" ]; then
        mkdir -p "$dir/.backups/signpost-$stamp"
        mv "$2" "$dir/.backups/signpost-$stamp/$(basename "$2")"
    fi
    mkdir -p "$(dirname "$2")"
    if [ "$link" = 1 ]; then ln -s "$1" "$2"; else cp -R "$1" "$2"; fi
}

place "$here/config/signpost" "$dir/signpost"
place "$here/shell/widgets/signpost" "$dir/shell/widgets/signpost"
mkdir -p "$bin"
rm -f "$bin/signpost-notice"
if [ "$link" = 1 ]; then
    ln -s "$here/bin/signpost-notice" "$bin/signpost-notice"
else
    cp "$here/bin/signpost-notice" "$bin/signpost-notice"
    chmod +x "$bin/signpost-notice"
fi

how=installed; [ "$link" = 1 ] && how="linked from $here"
echo "signpost $(cat "$here/VERSION") $how into $dir"
[ -d "$dir/.backups/signpost-$stamp" ] && echo "  old copies: $dir/.backups/signpost-$stamp"

grep -q 'signpost/setup' "$dir/init.luau" 2>/dev/null || cat <<'MSG'

Add to init.luau:
  require("./signpost/setup")({ notices = true, cheatSheet = true })
MSG
grep -q '"signpost"' "$dir/shell/shell.luau" 2>/dev/null || cat <<'MSG'

Set the island in shell/shell.luau (your profile):
  island = { root = "signpost", displays = "all", width = 8192, height = 8192, fullscreen = "hide" },
MSG
echo
echo "Then Reload Config (or restart OmniWM)."
