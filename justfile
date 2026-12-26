# Signpost's development commands. Run `just` for the list, and
# `just help <command>` for one command's options. The tools they call are
# pinned in mise.toml: run `mise install` once, then activate mise in your
# shell or prefix commands with `mise exec --` (CONTRIBUTING.md, Commands).

set minimum-version := "1.55.0"
set quiet

alias i := install

# Show every command, or one command's options: just help install
[default]
[private]
[script]
help *command:
    if [ -z {{ quote(command) }} ]; then
        {{ quote(just_executable()) }} --justfile {{ quote(justfile()) }} --list --unsorted \
            --list-heading $'Usage: just <command> [options]\n\nCommands:\n'
        echo
        echo "See a command's options with just help <command>, for example: just help install"
    else
        {{ quote(just_executable()) }} --justfile {{ quote(justfile()) }} --usage {{ command }}
    fi

# Every check, then every test: what CI runs
[group("check")]
ci: check test

# Lint the scripts, workflows and justfile, and type-check the Luau
[group("check")]
check:
    {{ quote(just_executable()) }} --justfile {{ quote(justfile()) }} --fmt --check
    shellcheck -s sh -S warning install.sh scripts/*.sh tools/*.sh
    shellcheck -s sh -S warning -e SC2016,SC2034,SC2154 tests/*.sh
    actionlint
    sh tests/run.sh analyze locale

# Run every test, or only the ones named: just test sheet-view install
[arg("NAMES", help="Test files in tests/, without .test.luau or .test.sh")]
[group("check")]
test *NAMES:
    sh tests/run.sh {{ NAMES }}

# Check, then install this checkout into ~/.config/omniwm (--link)
[arg("link", long, value="--link", help="Link to this checkout instead of copying, so edits show when OmniWM reloads")]
[group("install")]
install link="": check
    sh install.sh {{ link }}

# Remove Signpost from ~/.config/omniwm; a copy you changed goes to .backups first
[group("install")]
uninstall:
    sh install.sh --uninstall

# Retake the README's screenshots; takes over the screen
[arg("both", long, value="--both", help="Also switch macOS to the other appearance and take those")]
[arg("DIR", long="out", short="o", help="Folder for the PNGs, instead of docs/images")]
[arg("STYLE", long="style", pattern="glass|solid", help="Style to leave Signpost in when done")]
[confirm("Take over the screen? Run this on an empty workspace.")]
[group("develop")]
screenshots both="" STYLE="glass" DIR="":
    sh tools/screenshots.sh {{ both }} --style {{ STYLE }} {{ if DIR == "" { "" } else { quote(DIR) } }}

# Set the version, run the tests, commit and tag; pushes nothing: just release 0.7.0
[arg("VERSION", help="The new version, X.Y.Z")]
[group("develop")]
release VERSION:
    sh scripts/release.sh {{ quote(VERSION) }}
