#!/bin/sh
# Takes the README's screenshots from the running widget: the notice looks and the cheat sheet,
# only those the README shows. Run it on an empty workspace, since glass shows a blur of whatever
# is behind it.
#
#   tools/screenshots.sh [--both] [--style glass|solid] [out-dir]
#
# Files are named for the macOS appearance they were taken in (dark-… or light-…). --both also
# switches macOS to the other appearance, takes them again, and switches it back.
# The script can't read which style you use: it leaves Signpost in --style's (default glass).
# The cheat sheet shows your own keys with made-up workspaces and apps (tools/demo-sheet.luau);
# your own sheet comes back at the end: the script adds a comment line to init.luau, so OmniWM
# reloads (a bare touch doesn't), then puts the file back byte for byte.
# out-dir defaults to docs/images. Needs omniwmctl, jq, luau (or mise) and ImageMagick
# (brew install imagemagick); pngquant, if installed, makes the files smaller.
# OMNIWM_CONFIG names your OmniWM config folder if it isn't ~/.config/omniwm.
set -eu

both=0 finalStyle=glass
while [ $# -gt 0 ]; do
    case "$1" in
        --both) both=1; shift ;;
        --style) [ $# -ge 2 ] || { echo "screenshots: --style needs glass or solid" >&2; exit 2; }
            finalStyle=$2; shift 2 ;;
        *) break ;;
    esac
done
case "$finalStyle" in glass|solid) ;; *) echo "screenshots: unknown style: $finalStyle" >&2; exit 2 ;; esac
config=${OMNIWM_CONFIG:-"$HOME/.config/omniwm"}
here=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-"$here/docs/images"}
mkdir -p "$out"

for tool in omniwmctl jq magick screencapture; do
    command -v "$tool" >/dev/null 2>&1 || { echo "screenshots: needs $tool" >&2; exit 1; }
done
[ -f "$config/settings.luau" ] && [ -f "$config/init.luau" ] \
    || { echo "screenshots: no settings.luau and init.luau in $config (set OMNIWM_CONFIG)" >&2; exit 1; }
luau_run() { if command -v mise >/dev/null 2>&1; then mise exec luau@0.748 -- luau "$@"; else luau "$@"; fi; }

# The main display: its id for the notices (screencapture's display 1), and its menu bar's height
# in points, kept out of the comparison since its clock and meters change between shots.
main=$(omniwmctl query displays --format json | jq -c '.result.payload.displays[] | select(.isMain)')
display=$(echo "$main" | jq -r .id)
points=$(echo "$main" | jq -r .frame.width)
menubar=$(echo "$main" | jq -r '.menuBarHeight // 0')
tmp=$(mktemp -d)

appearance() { if defaults read -g AppleInterfaceStyle >/dev/null 2>&1; then echo dark; else echo light; fi; }
setDark() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1" >/dev/null; }
trigger() { omniwmctl shell trigger signpost "$@" >/dev/null; }

# Whatever this changes goes back on any exit, Ctrl-C and errors included: the appearance, the
# desktop widgets (weather with your town, photos would show behind the glass), the sheet's data
# (a reload makes OmniWM publish yours again) and the style.
was=$(appearance)
widgets=$(defaults read com.apple.WindowManager StandardHideWidgets 2>/dev/null || echo 0)
restore() {
    trigger hide 2>/dev/null || true
    trigger sheet close 2>/dev/null || true
    if [ "$(appearance)" != "$was" ]; then
        if [ "$was" = dark ]; then setDark true; else setDark false; fi
    fi
    defaults write com.apple.WindowManager StandardHideWidgets -bool "$([ "$widgets" = 1 ] && echo true || echo false)"
    if [ -f "$tmp/init.luau" ]; then
        printf '\n-- signpost screenshots: reload\n' >> "$config/init.luau"
        sleep 3
        cp -p "$tmp/init.luau" "$config/init.luau"
    fi
    trigger style "$finalStyle" 2>/dev/null || true
    rm -rf "$tmp"
}
cp -p "$config/init.luau" "$tmp/init.luau"
trap restore EXIT
trap 'exit 130' INT TERM
defaults write com.apple.WindowManager StandardHideWidgets -bool true

# Made-up workspaces and apps on the sheet, with your keys.
mkdir "$tmp/demo"
cp "$config/settings.luau" "$here/config/signpost/cheatsheet.luau" "$here/config/signpost/json.luau" \
    "$here/tools/demo-sheet.luau" "$tmp/demo/"
(cd "$tmp/demo" && luau_run demo-sheet.luau) > "$tmp/sheet.vars"
while IFS="$(printf '\t')" read -r name value; do
    omniwmctl shell set "$name" "$value" >/dev/null
done < "$tmp/sheet.vars"

# The empty screen, taken just before each shot so little else changes in between, and again
# just after it (`after`): a clock that ticks over between two captures would otherwise count
# as part of the piece. It ticks at most once, so the shot matches one of the two there.
empty() { screencapture -x -D1 "$tmp/empty.png"; }
after() { screencapture -x -D1 "$tmp/after.png"; }

# Crops `shot` to what differs from the empty screen both before and after it, plus `margin` points around it for the
# shadow (never into the menu bar), into `name`, at most `width` pixels wide. A pixel counts as
# changed past `threshold`: a higher one leaves out a faint shadow.
crop() {
    shot=$1 name=$2 width=$3 margin=$4 threshold=$5
    scale=$(( $(magick identify -format '%w' "$shot") / points ))
    bar=$(( menubar * scale ))
    box=$(magick "$tmp/empty.png" "$shot" -compose difference -composite \
        \( "$tmp/after.png" "$shot" -compose difference -composite \) -compose darken -composite -colorspace gray \
        -fill black -draw "rectangle 0,0 100000,$bar" -threshold "$threshold" -trim -format '%w %h %X %Y' info:)
    # shellcheck disable=SC2086 # split into width, height, x, y
    set -- $box
    pad=$(( margin * scale ))
    x=$(( $3 - pad )); y=$(( $4 - pad ))
    [ "$x" -lt 0 ] && x=0
    [ "$y" -lt "$bar" ] && y=$bar
    magick "$shot" -crop "$(($1 + $3 - x + pad))x$(($2 + $4 - y + pad))+$x+$y" +repage -strip -resize "${width}x>" "$out/$name.png"
    # Smaller files for the repository, when pngquant is there (brew install pngquant).
    if command -v pngquant >/dev/null 2>&1; then
        pngquant --force --skip-if-larger --strip --quality 80-95 --output "$out/$name.png" "$out/$name.png" || true
    fi
    echo "  $out/$name.png"
}

# Whether the README shows image `name`; the others aren't taken.
used() { grep -q "docs/images/$1\.png" "$here/README.md"; }

# Shows a notice in `look` (with the icon of app `bundle`, if given), captures it and crops it.
notice() {
    used "$1" || return 0
    name=$1 look=$2 title=$3 text=$4 symbol=$5 accent=$6 bundle=${7:-}
    empty
    trigger show "$(jq -cn --arg t "$title" --arg x "$text" --arg s "$symbol" --arg a "$accent" \
        --arg l "$look" --arg d "$display" --arg b "$bundle" \
        '{title: $t, text: $x, symbol: $s, accent: $a, look: $l, display: $d, seconds: 6}
         + (if $b == "" then {} else {bundle: $b} end)')"
    sleep 1.6 # past the slide-in
    screencapture -x -D1 "$tmp/shot.png"
    trigger hide
    sleep 0.8
    after
    crop "$tmp/shot.png" "$name" 900 24 4% # the glass shadow is faint: room for it
}

take() {
    mode=$1
    trigger hide
    trigger sheet close
    sleep 1
    for style in glass solid; do
        trigger style "$style"
        sleep 1.5
        notice "$mode-$style-notice" glass "Floating" "App rule: Finder" macwindow.on.rectangle amber \
            com.apple.finder
        notice "$mode-$style-banner" banner "Opened on Chat" "Messages · ✦ 3 go there · ✦ G bring here" \
            arrow.up.forward.app blue com.apple.MobileSMS
        notice "$mode-$style-hud" hud "Tiled" "✦ F to float" rectangle.split.2x1 green
        used "$mode-$style-sheet" || continue
        empty
        trigger sheet open "$display"
        sleep 2
        screencapture -x -D1 "$tmp/shot.png"
        trigger sheet close
        sleep 1
        after
        # The sheet nearly fills the screen: its edge only, so what's beside it stays out.
        crop "$tmp/shot.png" "$mode-$style-sheet" 1600 2 15%
    done
}

echo "signpost screenshots into $out"
take "$was"
if [ "$both" = 1 ]; then
    if [ "$was" = dark ]; then setDark false; else setDark true; fi
    sleep 3
    take "$(appearance)"
fi
