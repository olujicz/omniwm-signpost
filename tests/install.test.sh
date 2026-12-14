#!/bin/sh
# Run: tests/run.sh (or: sh tests/install.test.sh). Installs into throwaway folders only.
set -eu
here=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d "${TMPDIR:-/tmp}/signpost install.XXXXXX")   # a space in the path on purpose
trap 'rm -rf "$tmp"' EXIT
fail=0
check() { if eval "$2"; then :; else echo "FAIL $1"; fail=1; fi; }

cfg="$tmp/my config"; mkdir -p "$cfg"
export SIGNPOST_BIN_DIR="$tmp/bin"
run() { "$here/install.sh" "$@" >"$tmp/out" 2>&1; }

run "$cfg"
check "copy: config"  '[ -f "$cfg/signpost/setup.luau" ] && [ ! -L "$cfg/signpost" ]'
check "copy: widget"  '[ -f "$cfg/shell/widgets/signpost/init.luau" ]'
check "copy: no bar widget" '[ ! -e "$cfg/shell/widgets/signpost-update" ]'
check "copy: cli"     '[ -x "$tmp/bin/signpost-notice" ]'
check "copy: no update cli, no source record" '[ ! -e "$tmp/bin/signpost-update" ] && [ ! -e "$cfg/.signpost-source" ]'
check "copy: no backup when nothing was there" '[ ! -d "$cfg/.backups" ]'
check "says: init line"   'grep -q "signpost/setup" "$tmp/out"'
check "says: create shell.luau" 'grep -q "Create shell/shell.luau" "$tmp/out"'
mkdir -p "$cfg/shell"; printf 'return { profiles = { default = { island = { root = "clock" } } } }\n' > "$cfg/shell/shell.luau"
run "$cfg"
check "says: island replaces" 'grep -q "replaces the island" "$tmp/out"'

run "$cfg"; run "$cfg"
check "same copy twice: no backups" '[ ! -d "$cfg/.backups" ]'

echo "-- changed" >> "$cfg/signpost/setup.luau"
echo "-- changed" >> "$cfg/shell/widgets/signpost/init.luau"
run "$cfg"; run "$cfg"
check "changed copy: backed up once" '[ "$(ls "$cfg/.backups" | wc -l | tr -d " ")" = 1 ]'
b="$cfg/.backups/$(ls "$cfg/.backups")"
check "backup mirrors paths" '[ -f "$b/signpost/setup.luau" ] && [ -f "$b/shell/widgets/signpost/init.luau" ]'
check "fresh copy installed" '! grep -q "changed" "$cfg/signpost/setup.luau"'

# The command: a changed copy is backed up, an untouched one just replaced.
rm -rf "$cfg/.backups"
echo "# changed" >> "$tmp/bin/signpost-notice"
run "$cfg"
check "changed cli: backed up" 'grep -q "# changed" "$cfg"/.backups/*/bin/signpost-notice'
check "changed cli: fresh copy" '! grep -q "# changed" "$tmp/bin/signpost-notice" && [ -x "$tmp/bin/signpost-notice" ]'
rm -rf "$cfg/.backups"
echo "# older version" >> "$tmp/bin/signpost-notice"
cksum < "$tmp/bin/signpost-notice" > "$cfg/.signpost-notice.installed"
run "$cfg"
check "untouched older cli: no backup" '[ ! -d "$cfg/.backups" ]'
check "untouched older cli: replaced" '! grep -q "older version" "$tmp/bin/signpost-notice"'

# An older install the user never touched: replaced without a backup.
sum() { find "$1" -type f ! -name .installed | LC_ALL=C sort | while IFS= read -r f; do cat "$f"; done | cksum; }
rm -rf "$cfg/.backups"
echo "-- older version" >> "$cfg/signpost/setup.luau"
sum "$cfg/signpost" > "$cfg/signpost/.installed"
run "$cfg"
check "upgrade of untouched install: no backup" '[ ! -d "$cfg/.backups" ]'
check "upgrade: new copy" '! grep -q "older version" "$cfg/signpost/setup.luau"'

run "$cfg" --link
check "--link after DIR" '[ -L "$cfg/signpost" ] && [ -L "$cfg/shell/widgets/signpost" ] && [ -L "$tmp/bin/signpost-notice" ]'
run --link "$cfg"
check "--link again" '[ -L "$cfg/signpost" ]'
run "$cfg"
check "copy over link" '[ -d "$cfg/signpost" ] && [ ! -L "$cfg/signpost" ] && [ -f "$here/config/signpost/setup.luau" ]'

if run --bogus "$cfg"; then echo "FAIL unknown flag accepted"; fail=1; fi
check "unknown flag: message" 'grep -q "unknown option" "$tmp/out"'
if run "$tmp/missing"; then echo "FAIL missing dir accepted"; fail=1; fi

# Into this checkout: refused before anything is touched.
if run "$here"; then echo "FAIL checkout accepted"; fail=1; fi
check "checkout: message" 'grep -q "inside this checkout" "$tmp/out"'
check "checkout: sources kept" '[ -f "$here/shell/widgets/signpost/init.luau" ] && [ -f "$here/config/signpost/setup.luau" ]'

# A checkout cloned where Signpost installs (<config>/signpost): refused, and left where it is.
inner="$tmp/clone cfg"; mkdir -p "$inner/signpost"
(cd "$here" && tar cf - --exclude .git --exclude docs/images .) | (cd "$inner/signpost" && tar xf -)
if "$inner/signpost/install.sh" "$inner" >"$tmp/out" 2>&1; then echo "FAIL checkout at <config>/signpost accepted"; fail=1; fi
check "checkout at <config>/signpost: message" 'grep -q "where Signpost installs" "$tmp/out"'
check "checkout at <config>/signpost: left in place" '[ -f "$inner/signpost/install.sh" ] && [ ! -d "$inner/.backups" ]'

# The island hint: a commented-out root doesn't count; single quotes do.
printf -- "-- island = { root = \"signpost\" }\nreturn {}\n" > "$cfg/shell/shell.luau"
run "$cfg"
check "commented root: still says" 'grep -q "replaces the island" "$tmp/out"'
printf "return { profiles = { default = { island = { root = 'signpost' } } } }\n" > "$cfg/shell/shell.luau"
run "$cfg"
check "single-quoted root: quiet" '! grep -q "replaces the island" "$tmp/out"'

# Finder's .DS_Store is no change of the user's: no backup.
rm -rf "$cfg/.backups"; run "$cfg"
touch "$cfg/signpost/.DS_Store"
run "$cfg"
check ".DS_Store: no backup" '[ ! -d "$cfg/.backups" ]'
# A file the user added counts as a change, even an empty one: kept in a backup.
touch "$cfg/signpost/mine.luau"
run "$cfg"
check "added file: backed up" 'ls "$cfg"/.backups/*/signpost/mine.luau >/dev/null 2>&1'
check "no completion record" '[ ! -e "$cfg/.signpost-installed" ]'
check "no staging left" '! ls -d "$cfg"/.signpost-staging.* >/dev/null 2>&1'

# Up to 0.3.0 there was an update bar widget, a completion record and an update lock and log:
# all removed, the widget backed up if it was changed, and the bar named.
rm -rf "$cfg/.backups"
mkdir -p "$cfg/shell/widgets/signpost-update" "$cfg/.signpost-update.lock"
echo "-- old" > "$cfg/shell/widgets/signpost-update/init.luau"
(cd "$cfg/shell/widgets/signpost-update" && find . -type f ! -name .installed | LC_ALL=C sort |
    while IFS= read -r f; do printf '%s\n' "$f"; cat "$f"; done) | cksum > "$cfg/shell/widgets/signpost-update/.installed"
echo 0.3.0 > "$cfg/.signpost-installed"; echo log > "$cfg/.signpost-update.log"
run "$cfg"
check "retired widget: removed" '[ ! -e "$cfg/shell/widgets/signpost-update" ]'
check "retired widget: untouched, no backup" '[ ! -d "$cfg/.backups" ]'
check "retired widget, not in a bar: no note" '! grep -q "out of your bar" "$tmp/out"'
check "retired files: removed" '[ ! -e "$cfg/.signpost-installed" ] && [ ! -e "$cfg/.signpost-update.log" ] && [ ! -e "$cfg/.signpost-update.lock" ]'
mkdir -p "$cfg/shell/widgets/signpost-update"; echo "-- mine" > "$cfg/shell/widgets/signpost-update/init.luau"
cp "$cfg/shell/shell.luau" "$tmp/shell.keep"
printf -- '-- "signpost-update" in a comment\nreturn { trailing = { "media", "signpost-update" } }\n' > "$cfg/shell/shell.luau"
run "$cfg"
check "retired widget, in a bar: says to take it out" 'grep -q "out of your bar" "$tmp/out"'
cp "$tmp/shell.keep" "$cfg/shell/shell.luau"
check "retired widget, changed: backed up" 'grep -q mine "$cfg"/.backups/*/shell/widgets/signpost-update/init.luau'
run "$cfg"
check "nothing retired: no note" '! grep -q "out of your bar" "$tmp/out"'
rm -rf "$cfg/.backups"

# Up to 0.4.0 there was a signpost-update command and its record: removed, the command backed
# up if it was changed. A link into this checkout goes; one into another checkout stays.
printf '#!/bin/sh\n' > "$tmp/bin/signpost-update"; cksum < "$tmp/bin/signpost-update" > "$cfg/.signpost-update.installed"
printf '%s\ncopy\n%s\n' "$here" "$tmp/bin" > "$cfg/.signpost-source"
run "$cfg"
check "retired command: removed" '[ ! -e "$tmp/bin/signpost-update" ] && [ ! -e "$cfg/.signpost-update.installed" ] && [ ! -e "$cfg/.signpost-source" ]'
check "retired command: untouched, no backup" '[ ! -d "$cfg/.backups" ]'
printf '#!/bin/sh\n# mine\n' > "$tmp/bin/signpost-update"
run "$cfg"
check "retired command, changed: backed up" '[ ! -e "$tmp/bin/signpost-update" ] && grep -q mine "$cfg"/.backups/*/bin/signpost-update'
rm -rf "$cfg/.backups"
ln -s "$here/bin/signpost-update" "$tmp/bin/signpost-update"
run "$cfg"
check "retired command, linked here: removed" '[ ! -L "$tmp/bin/signpost-update" ]'
ln -s "$tmp/elsewhere/bin/signpost-update" "$tmp/bin/signpost-update"
run "$cfg"
check "retired command, linked elsewhere: kept" '[ -L "$tmp/bin/signpost-update" ]'
rm "$tmp/bin/signpost-update"

# A copy that fails halfway: the installed copy stays as it was.
co="$tmp/broken checkout"; mkdir "$co"
(cd "$here" && tar cf - --exclude .git --exclude docs/images .) | (cd "$co" && tar xf -)
echo 9.9.9 > "$co/VERSION"
chmod 000 "$co/config/signpost/json.luau"
if "$co/install.sh" "$cfg" >"$tmp/out" 2>&1; then echo "FAIL unreadable source accepted"; fail=1; fi
chmod 644 "$co/config/signpost/json.luau"
check "failed copy: old install intact" '[ -f "$cfg/signpost/setup.luau" ] && [ -f "$cfg/shell/widgets/signpost/init.luau" ]'
check "failed copy: version unchanged" '! grep -q 9.9.9 "$cfg/signpost/version.luau"'
check "failed copy: no staging left" '! ls -d "$cfg"/.signpost-staging.* >/dev/null 2>&1'

# OmniWM watches the files it loaded: an update writes them in place, never a new file or folder.
ino() { ls -i "$1" | awk '{print $1}'; }
rm -rf "$cfg/.backups"; run "$cfg"
before=$(ino "$cfg/signpost/setup.luau"); wbefore=$(ino "$cfg/shell/widgets/signpost/init.luau")
co2="$tmp/next checkout"; mkdir "$co2"
(cd "$here" && tar cf - --exclude .git --exclude docs/images .) | (cd "$co2" && tar xf -)
echo "-- next version" >> "$co2/config/signpost/setup.luau"
echo "-- next version" >> "$co2/shell/widgets/signpost/init.luau"
touch "$co2/config/signpost/added.luau"; rm "$co2/config/signpost/json.luau"
# A file named like an entry point, deeper down, is synced like any other.
echo "-- nested" > "$co2/shell/widgets/signpost/sheet/init.luau"
"$co2/install.sh" "$cfg" >"$tmp/out" 2>&1
check "nested init.luau: installed" 'grep -q "nested" "$cfg/shell/widgets/signpost/sheet/init.luau"'
check "in place: same files" '[ "$(ino "$cfg/signpost/setup.luau")" = "$before" ] && [ "$(ino "$cfg/shell/widgets/signpost/init.luau")" = "$wbefore" ]'
check "in place: new content" 'grep -q "next version" "$cfg/signpost/setup.luau" && grep -q "next version" "$cfg/shell/widgets/signpost/init.luau"'
check "in place: added and removed files" '[ -f "$cfg/signpost/added.luau" ] && [ ! -e "$cfg/signpost/json.luau" ]'
check "in place: no backup of an untouched copy" '[ ! -d "$cfg/.backups" ]'
run "$cfg"
check "back again: same folder still" '[ "$(ino "$cfg/signpost/setup.luau")" = "$before" ] && [ -f "$cfg/signpost/json.luau" ] && [ ! -e "$cfg/signpost/added.luau" ]'

# A command that fails to copy: the installed one stays.
co3="$tmp/cli checkout"; mkdir "$co3"
(cd "$here" && tar cf - --exclude .git --exclude docs/images .) | (cd "$co3" && tar xf -)
echo "# next" >> "$co3/bin/signpost-notice"; chmod 000 "$co3/bin/signpost-notice"
if "$co3/install.sh" "$cfg" >"$tmp/out" 2>&1; then echo "FAIL unreadable command accepted"; fail=1; fi
chmod 755 "$co3/bin/signpost-notice"
check "failed command copy: old command kept" '[ -x "$tmp/bin/signpost-notice" ] && ! grep -q "# next" "$tmp/bin/signpost-notice"'

# --uninstall: refused while init.luau or shell.luau uses Signpost (comments don't count); then
# everything goes, a changed copy backed up first.
u="$tmp/uninstall"; mkdir -p "$u/shell"
run "$u"
printf -- '--[[\nold\n]] require("./signpost/setup")() -- the rest\n' > "$u/init.luau"
printf 'return { profiles = { default = { island = { root = "signpost" } } } }\n' > "$u/shell/shell.luau"
if run --uninstall "$u"; then echo "FAIL uninstall with the require line accepted"; fail=1; fi
check "uninstall: says to remove the require" 'grep -q "remove that line first" "$tmp/out" && [ -d "$u/signpost" ]'
printf -- '-- require("./signpost/setup")()\n--[[\nrequire("./signpost/setup")()\n]]\nlocal x = 1 -- signpost/setup was here\n' > "$u/init.luau"
if run --uninstall "$u"; then echo "FAIL uninstall with the island root accepted"; fail=1; fi
check "uninstall: says to set the island root back" 'grep -q "island root" "$tmp/out" && [ -d "$u/signpost" ]'
printf 'return { profiles = { default = { island = { root = "clock" } } } } -- root = "signpost"\n' > "$u/shell/shell.luau"
echo "-- mine" >> "$u/shell/widgets/signpost/init.luau"
run --uninstall "$u"
check "uninstall: folders and command gone" '[ ! -e "$u/signpost" ] && [ ! -e "$u/shell/widgets/signpost" ] && [ ! -e "$tmp/bin/signpost-notice" ] && [ ! -e "$u/.signpost-notice.installed" ]'
check "uninstall: changed widget backed up, config not" 'grep -q mine "$u"/.backups/*/shell/widgets/signpost/init.luau && ! ls -d "$u"/.backups/*/signpost >/dev/null 2>&1'
run --uninstall "$u"
check "uninstall again: nothing there" 'grep -q "nothing installed" "$tmp/out"'
run "$u" --link
run --uninstall "$u"
check "uninstall linked: links gone, checkout kept" '[ ! -L "$u/signpost" ] && [ ! -L "$tmp/bin/signpost-notice" ] && [ -f "$here/config/signpost/setup.luau" ]'
ln -s "$tmp/elsewhere/bin/signpost-notice" "$tmp/bin/signpost-notice"
run --uninstall "$u"
check "uninstall: another checkout's command kept" '[ -L "$tmp/bin/signpost-notice" ]'
rm "$tmp/bin/signpost-notice"
if run --link --uninstall "$u"; then echo "FAIL --link with --uninstall accepted"; fail=1; fi

[ "$fail" = 0 ] && echo "ok: install"
exit "$fail"
