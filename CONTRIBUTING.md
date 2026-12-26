# Contributing

Bug reports, ideas and pull requests are welcome. For a bug, open an issue with what you did, what you expected, and the `signpost:` lines from the log (see [Troubleshooting](docs/troubleshooting.md#reading-signposts-log)).

## Set up

```sh
git clone https://github.com/olujicz/omniwm-signpost ~/Projects/omniwm-signpost
cd ~/Projects/omniwm-signpost
./install.sh --link   # link your config to this checkout; edits take effect when OmniWM reloads
```

With `--link` your OmniWM config uses the files in the checkout, so you see a change as soon as you save it. Run `./install.sh` without it to go back to plain copies.

## Commands

The commands are in the `justfile`. [mise](https://mise.jdx.dev) installs the tools they use (just, luau, shellcheck, actionlint) at the versions pinned in `mise.toml`. Run them through mise, or activate mise in your shell and leave out `mise exec --`:

```sh
mise install
mise exec -- just ci
```

`just` on its own lists every command, and `just help <command>` shows a command's options.

```sh
just ci                  # every check, then every test, as CI runs them
just check               # lint the scripts and workflows, type-check the Luau
just test                # every test
just test sheet-view     # one test file: tests/sheet-view.test.luau
just install             # check, then copy this checkout into ~/.config/omniwm (--link to link it)
just uninstall           # remove it again
just screenshots --both  # retake the README's images
just release X.Y.Z       # make a release (see Releases)
```

Each one calls a script you can also run by itself.

## Tests

`just test` runs `tests/run.sh`: the Luau tests with `luau`, and the shell tests with `sh`. Without just, `tests/run.sh` needs only `luau` and `luau-analyze` 0.748, and picks that version by itself when mise is installed.

Most tests run without OmniWM. `tests/fakeshell.luau` stands in for OmniShell, so `tests/root.test.luau` can build the whole widget and check what it draws.

## How the code is laid out

The code is in two parts:

- `config/signpost/` runs in OmniWM's config, from `init.luau`. It binds the cheat-sheet key and publishes the cheat-sheet data.
- `shell/widgets/signpost/` is the island widget that draws the sheet and the column map.

The widget's `init.luau` only hands OmniShell's globals (`ui`, `omniwm`, `json`) to `root.luau`. `root.luau` puts the layers together (`overlays`, `sheetlayer`) and takes the triggers.

The config half sends the cheat-sheet data to the widget as JSON in shell variables (`signpost.sheet.*`). The widget reads it only when the version stamp matches.

The list of styles lives in both halves. Each copy names the test that checks they match.

## Screenshots

The images in `docs/images` come from the running widget:

```sh
just screenshots --both   # the images the README shows, in dark and light mode
```

Run it on an empty workspace, since glass shows a blur of whatever is behind it. It needs `jq`, `luau` and ImageMagick, and `pngquant` if you have it makes the files smaller.

While it runs it hides desktop widgets, and with `--both` it switches macOS to the other appearance. It puts both back when it ends, even after Ctrl-C.

The cheat sheet in the images shows your keys with made-up workspaces and apps (`tools/demo-sheet.luau`). Your own sheet comes back at the end. The script adds a comment line to `init.luau` so OmniWM reloads, then puts the file back as it was. The script can't tell which style you use, so it leaves Signpost in the glass style; pass `--style solid` to end in solid. It asks before it starts; `just --yes screenshots` skips the question.

## Releases

A release is a `vX.Y.Z` tag on GitHub. The README tells users to install the newest tag, so pushes to `main` between releases don't reach them. Push to `main` as often as you like; release when a set of changes is worth it, not after every push.

- Every change that users notice gets a line under `## Unreleased` in `CHANGELOG.md`, in the same commit.
- To release, on a clean `main`: `just release X.Y.Z` (`scripts/release.sh`). It sets the version in `VERSION` and both `version.luau` files, dates the changelog section, runs the tests, commits "Release X.Y.Z" and tags `vX.Y.Z`. Then push both at once: `git push --atomic origin main vX.Y.Z`. It refuses to start when your `main` is behind `origin/main`. With `user.signingkey` set in git it signs the tag; without one it says the tag is unsigned.
- Numbers: while Signpost is 0.x, bump the minor (0.2.0) for new features or changed behavior and the patch (0.1.1) for fixes only.
- Never move or delete a published tag. A bad release is fixed by the next one.

## Pull requests

- Keep a change to one topic, with tests for new behavior.
- Run `just ci` before you push.
- Add a line to the top of `CHANGELOG.md` for anything a user would notice.
