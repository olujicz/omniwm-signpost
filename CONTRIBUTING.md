# Contributing

Bug reports, ideas and pull requests are welcome. For a bug, open an issue with what you did, what you expected, and the `signpost:` lines from the log (see [Troubleshooting](docs/troubleshooting.md#reading-signposts-log)).

## Set up

```sh
git clone https://github.com/olujicz/omniwm-signpost ~/Projects/omniwm-signpost
cd ~/Projects/omniwm-signpost
./install.sh --link   # link your config to this checkout; edits take effect when OmniWM reloads
```

With `--link` your OmniWM config uses the files in the checkout, so you see a change as soon as you save it. Run `./install.sh` without it to go back to plain copies.

## Tests

```sh
tests/run.sh
```

It runs every test: the Luau tests with `luau`, and the shell tests with `sh`. It needs `luau` and `luau-analyze` 0.748. With [mise](https://mise.jdx.dev) installed, `tests/run.sh` picks that version by itself. CI runs the same script on every push.

Most tests run without OmniWM. `tests/fakeshell.luau` stands in for OmniShell, so `tests/root.test.luau` can build the whole widget and check what it draws.

## How the code is laid out

The code is in two parts:

- `config/signpost/` runs in OmniWM's config, from `init.luau`. It binds the keys, listens for window events and publishes the cheat-sheet data.
- `shell/widgets/signpost/` is the island widget that draws the notices, the sheet, the column map, alerts and the island components.

The widget's `init.luau` only hands OmniShell's globals (`ui`, `omniwm`, `json`) to `root.luau`. `root.luau` puts the layers together (`noticelayer`, `overlays`, `sheetlayer`) and takes the triggers.

The config half sends the cheat-sheet data to the widget as JSON in shell variables (`signpost.sheet.*`). The widget reads it only when the version stamp matches.

A few lists live in both halves, such as the looks and the styles. Each copy names the test that checks the copies match.

## Screenshots

The images in `docs/images` come from the running widget:

```sh
tools/screenshots.sh --both   # every look in both styles, in dark and light mode
```

Run it on an empty workspace, since glass shows a blur of whatever is behind it. It needs `jq`, `luau` and ImageMagick, and `pngquant` if you have it makes the files smaller.

While it runs it hides desktop widgets, and with `--both` it switches macOS to the other appearance. It puts both back when it ends, even after Ctrl-C.

The cheat sheet in the images shows your keys with made-up workspaces and apps (`tools/demo-sheet.luau`). Your own sheet comes back at the end. The script adds a comment line to `init.luau` so OmniWM reloads, then puts the file back as it was. The script can't tell which style you use, so it leaves Signpost in the glass style; pass `--style solid` to end in solid.

## Releases

A release is a `vX.Y.Z` tag on GitHub. `signpost-update` and the daily update check look only at those tags, so pushes to `main` between releases never reach users. Push to `main` as often as you like; release when a set of changes is worth it, not after every push.

- Every change that users notice gets a line under `## Unreleased` in `CHANGELOG.md`, in the same commit.
- To release, on a clean `main`: `scripts/release.sh X.Y.Z`. It sets the version in `VERSION` and both `version.luau` files, dates the changelog section, runs the tests, commits "Release X.Y.Z" and tags `vX.Y.Z`. Then push both at once: `git push --atomic origin main vX.Y.Z`. It refuses to start when your `main` is behind `origin/main`. With `user.signingkey` set in git it signs the tag; without one it says the tag is unsigned.
- Numbers: while Signpost is 0.x, bump the minor (0.2.0) for new features or changed behavior and the patch (0.1.1) for fixes only.
- Never move or delete a published tag. A bad release is fixed by the next one.

To require signed releases on your machine, run `git config signpost.verifyTags true` in your checkout: the updater then refuses a tag `git verify-tag` doesn't accept. Releases up to 0.3.0 are not signed, so turn this on only once a signed release is out.

## Pull requests

- Keep a change to one topic, with tests for new behavior.
- Run `tests/run.sh` before you push.
- Add a line to the top of `CHANGELOG.md` for anything a user would notice.
