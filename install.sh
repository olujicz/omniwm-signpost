#!/bin/sh
# Install Signpost into an OmniWM config folder. Safe to run again: existing copies are
# moved to .backups/ first. Never edits init.luau or shell.luau; it prints what to add.
#   ./install.sh [CONFIG_DIR]      default: ~/.config/omniwm
set -eu

here=$(cd "$(dirname "$0")" && pwd)
dir=${1:-${OMNIWM_CONFIG_DIR:-$HOME/.config/omniwm}}
bin=${SIGNPOST_BIN_DIR:-$HOME/.local/bin}
stamp=$(date +%Y%m%d-%H%M%S)

[ -d "$dir" ] || { echo "signpost: no OmniWM config at $dir" >&2; exit 1; }

place() { # place SRC DEST
    if [ -e "$2" ]; then
        mkdir -p "$dir/.backups/signpost-$stamp"
        mv "$2" "$dir/.backups/signpost-$stamp/$(basename "$2")"
    fi
    mkdir -p "$(dirname "$2")"
    cp -R "$1" "$2"
}

place "$here/config/signpost" "$dir/signpost"
place "$here/shell/widgets/signpost" "$dir/shell/widgets/signpost"
mkdir -p "$bin"
cp "$here/bin/signpost-notice" "$bin/signpost-notice"
chmod +x "$bin/signpost-notice"

echo "signpost $(cat "$here/VERSION") installed into $dir"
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
