#!/bin/sh
# Run: tests/run.sh (or: sh tests/locale.test.sh). In OmniWM's runtime locale the Lua classes
# %a %c %d %g %l %p %s %u %w %x (and %A %S …) also match UTF-8 bytes, and string.lower/upper
# mangle them, which breaks glyphs such as ⇧ ⌘ · and accented letters. This guard fails on any
# such class inside a string literal, and on string.lower/string.upper/:lower()/:upper() calls.
# Use byte ranges ("[ \t\r\n]", "[0-9]", "[A-Za-z]", "[0-9A-Fa-f]") or search.fold instead.
# Allowed without a marker: string.format's first string, and the ASCII-only idioms
# gsub(s, "[A-Z]", string.lower) and gsub(s, "[a-z]", string.upper) (optionally anchored "^").
# Opt out a line that only ever sees ASCII with a trailing `-- locale-safe: <reason>`.
set -eu
cd "$(dirname "$0")/.."
hits=$(awk '
/--[ \t]*locale-safe:/ { next }
/^[ \t]*--/ { next }
{
    line = $0; code = ""; strs = ""; n = length(line); i = 1
    while (i <= n) {
        c = substr(line, i, 1)
        if (c == "-" && substr(line, i + 1, 1) == "-") break
        if (c == "\"" || c == "\047") {
            q = c; s = ""; i++
            while (i <= n) {
                d = substr(line, i, 1)
                if (d == "\\") { s = s substr(line, i, 2); i += 2; continue }
                if (d == q) break
                s = s d; i++
            }
            if (code !~ /format\([ \t]*$/) strs = strs " " s
            code = code q s q
            i++
            continue
        }
        code = code c; i++
    }
    gsub(/%%/, "", strs)
    gsub(/"\^?\[A-Z\]",[ \t]*string\.lower/, "", code)
    gsub(/"\^?\[a-z\]",[ \t]*string\.upper/, "", code)
    if (strs ~ /%[acdglpsuwxACDGLPSUWX]/ || code ~ /string\.(lower|upper)/ || code ~ /:(lower|upper)[ \t]*\(/)
        print FILENAME ":" FNR ": " $0
}
' config/signpost/*.luau shell/widgets/signpost/*.luau shell/widgets/signpost/sheet/*.luau shell/widgets/signpost-update/*.luau shell/widgets/signpost-pomodoro/*.luau)
if [ -n "$hits" ]; then
    printf '%s\n' "$hits" | sed 's/^/FAIL locale: /'
    exit 1
fi
echo "ok: locale"
