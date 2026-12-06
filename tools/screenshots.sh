#!/bin/sh
# Takes the README's screenshots from the running widget: each look in both styles, and the
# cheat sheet. Run it on an empty workspace, since glass shows a blur of whatever is behind it.
#
#   tools/screenshots.sh [--both] [out-dir]
#
# Files are named for the macOS appearance they were taken in (dark-… or light-…). --both also
# switches macOS to the other appearance, takes them again, and switches it back.
# out-dir defaults to docs/images. Needs omniwmctl, jq and ImageMagick (brew install imagemagick);
# pngquant, if installed, makes the files smaller.
# Leaves Signpost in the glass style when done.
set -eu

both=0
if [ "${1:-}" = "--both" ]; then both=1; shift; fi
here=$(cd "$(dirname "$0")/.." && pwd)
out=${1:-"$here/docs/images"}
mkdir -p "$out"

for tool in omniwmctl jq magick screencapture; do
    command -v "$tool" >/dev/null 2>&1 || { echo "screenshots: needs $tool" >&2; exit 1; }
done

# The main display: its id for the notices (screencapture's display 1), and its menu bar's height
# in points, kept out of the comparison since its clock and meters change between shots.
main=$(omniwmctl query displays --format json | jq -c '.result.payload.displays[] | select(.isMain)')
display=$(echo "$main" | jq -r .id)
points=$(echo "$main" | jq -r .frame.width)
menubar=$(echo "$main" | jq -r '.menuBarHeight // 0')
tmp=$(mktemp -d)
# Desktop widgets (weather with your town, photos) would show behind the glass: hide them while
# this runs, and put the setting back after.
widgets=$(defaults read com.apple.WindowManager StandardHideWidgets 2>/dev/null || echo 0)
defaults write com.apple.WindowManager StandardHideWidgets -bool true
trap 'rm -rf "$tmp"; omniwmctl shell trigger signpost hide >/dev/null 2>&1 || true
    defaults write com.apple.WindowManager StandardHideWidgets -bool "$([ "$widgets" = 1 ] && echo true || echo false)"' EXIT

trigger() { omniwmctl shell trigger signpost "$@" >/dev/null; }

# The empty screen, taken just before each shot so little else changes in between.
empty() { screencapture -x -D1 "$tmp/empty.png"; }

# Crops `shot` to what differs from the empty screen, plus `margin` points around it for the
# shadow (never into the menu bar), into `name`, at most `width` pixels wide. A pixel counts as
# changed past `threshold`: a higher one leaves out a faint shadow.
crop() {
    shot=$1 name=$2 width=$3 margin=$4 threshold=$5
    scale=$(( $(magick identify -format '%w' "$shot") / points ))
    bar=$(( menubar * scale ))
    box=$(magick "$tmp/empty.png" "$shot" -compose difference -composite -colorspace gray \
        -fill black -draw "rectangle 0,0 100000,$bar" -threshold "$threshold" -trim -format '%w %h %X %Y' info:)
    # shellcheck disable=SC2086 # split into width, height, x, y
    set -- $box
    pad=$(( margin * scale ))
    x=$(( $3 - pad )); y=$(( $4 - pad ))
    [ "$x" -lt 0 ] && x=0
    [ "$y" -lt "$bar" ] && y=$bar
    magick "$shot" -crop "$(($1 + $3 - x + pad))x$(($2 + $4 - y + pad))+$x+$y" +repage -resize "${width}x>" "$out/$name.png"
    # Smaller files for the repository, when pngquant is there (brew install pngquant).
    if command -v pngquant >/dev/null 2>&1; then
        pngquant --force --skip-if-larger --quality 80-95 --output "$out/$name.png" "$out/$name.png" || true
    fi
    echo "  $out/$name.png"
}

# Shows a notice in `look` (with the icon of app `bundle`, if given), captures it and crops it.
notice() {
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
        notice "$mode-$style-hud" hud "Tiled" "Hyper+F to float" rectangle.split.2x1 green
        empty
        trigger sheet open "$display"
        sleep 2
        screencapture -x -D1 "$tmp/shot.png"
        trigger sheet close
        sleep 1
        # The sheet nearly fills the screen: its edge only, so what's beside it stays out.
        crop "$tmp/shot.png" "$mode-$style-sheet" 1600 2 15%
    done
}

appearance() { if defaults read -g AppleInterfaceStyle >/dev/null 2>&1; then echo dark; else echo light; fi; }
setDark() { osascript -e "tell application \"System Events\" to tell appearance preferences to set dark mode to $1"; }

echo "signpost screenshots into $out"
was=$(appearance)
take "$was"
if [ "$both" = 1 ]; then
    if [ "$was" = dark ]; then setDark false; else setDark true; fi
    sleep 3
    take "$(appearance)"
    if [ "$was" = dark ]; then setDark true; else setDark false; fi
fi
trigger style glass
