# Signpost

[![test](https://github.com/olujicz/omniwm-signpost/actions/workflows/test.yml/badge.svg)](https://github.com/olujicz/omniwm-signpost/actions/workflows/test.yml)
[![version](https://img.shields.io/github/v/tag/olujicz/omniwm-signpost?label=version)](CHANGELOG.md)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

Signpost adds a searchable keyboard cheat sheet and a column map to [OmniWM](https://github.com/OmniNull/OmniWM), the tiling window manager for macOS. It runs as one widget in OmniWM's shell island, so there is no extra app to install or keep running.

<img src="docs/images/dark-glass-sheet.png" alt="The cheat sheet on glass in dark mode, with cards for navigation, columns, windows, tools, workspaces and Window mode" width="800">

## What it does

**Cheat sheet.** Press Hyper+/ for a panel with every shortcut in your `settings.luau`, plus your workspaces and the apps assigned to them. It lists your mouse shortcuts too: the modifier + scroll that moves between columns, and modifier + drag to move or resize a tiled window when you turn those on in `gestures`. Type to filter. When nothing matches what you typed, the sheet lets you skip letters and words, so `cntr` finds "Center column". Esc clears the search, and a second Esc closes the panel.

The sheet also runs what it lists. Click a row to run that action, or a workspace to switch to it. Type a few letters and press Return to run the first match, which the sheet marks with ↩. A numbered row such as "Go to workspace 1–9" runs by Return when you type its key, as in `hyper 2`. For example, Hyper+/ then `float` and Return toggles the focused window between tiled and floating.

The cheat sheet adapts to what you are doing:

- In Window mode, the Window mode cards come first, marked "on now".
- Keys that only work in the other layout (niri or dwindle) are dimmed, and the header shows the focused workspace's layout.
- Apps that aren't installed are left off the Workspaces card.

**Column map.** On a niri workspace with two or more columns, a small bar shows at the bottom of the screen when the focused column changes. It stays for a moment. The long segment is the column you're in, and an outlined segment is a column with tabs. It never takes clicks.

**Follows your theme.** The cheat sheet and the column map use the colors of your shell theme (`theme` in `shell.luau`). They switch with macOS between light and dark.

**Glass or solid.** Signpost draws on Liquid Glass by default. If you'd rather not have glass, `style = "solid"` puts everything on opaque cards. The palette switches between them too: "Signpost Style: Glass" and "Signpost Style: Solid".

The cheat sheet and the column map can each be turned off. See [Configuration](docs/configuration.md).

## Requirements

- macOS with OmniWM 0.9 or later (Signpost needs `init.luau`, which 0.9 added)

## Install

1. Clone the repository and run the installer:

   ```sh
   git clone https://github.com/olujicz/omniwm-signpost ~/Projects/omniwm-signpost
   ~/Projects/omniwm-signpost/install.sh
   ```

   By default it installs into `~/.config/omniwm`. Pass another folder as the first argument to install somewhere else.

2. Add this line to `init.luau`, once:

   ```lua
   require("./signpost/setup")()
   ```

   Options go in the parentheses later; see [Configure](#configure).

3. Point your shell profile's island at Signpost in `shell/shell.luau`:

   ```lua
   island = { root = "signpost", displays = "all", sizing = "display", fullscreen = "hide" },
   ```

   OmniWM has one island root per profile, so edit your existing `island = { ... }` entry if you have one. Replace Signpost's old `width` and `height` entries with `sizing = "display"` on OmniWM 0.9.5 or later. On OmniWM 0.9.0, use `width = 8192, height = 8192` in place of `sizing = "display"`. If you don't have a `shell/shell.luau` yet, the installer prints a complete one to start from.

4. OmniWM reloads on its own when config files change. Press Hyper+/ to check: the cheat sheet should open. If nothing shows, restart OmniWM, then see [Troubleshooting](docs/troubleshooting.md).

The island covers the whole display, so the sheet can open in the middle and the column map at the bottom. Clicks pass through the empty parts.

### What the installer changes

- It copies `signpost/` and `shell/widgets/signpost/` into your config folder. It removes the `signpost-notice` and `signpost-update` commands that earlier versions put in `~/.local/bin`.
- If you edited an installed copy since the last install, it moves that copy to `.backups/` first. An untouched copy is simply replaced.
- It never edits `init.luau`, `shell.luau` or any other file of yours. It prints what to add instead.

If you keep your config in git or yadm, add `.backups/` to your ignore list.

### Update

Releases are the version tags on GitHub; changes pushed to `main` between them don't count. To update, check out the newest release in your checkout and run the installer again:

```sh
git fetch --tags && git checkout "$(git tag -l 'v*' --sort=-v:refname | head -n 1)" && ./install.sh
```

For a linked install, run `./install.sh --link` instead. The new version is live as soon as you check it out; the installer clears away what older versions left behind.

If the config half and the widget come from different versions, the cheat sheet shows a "Reinstall" tag. [CHANGELOG.md](CHANGELOG.md) says what changed in each version.

## Configure

Pass options to `setup()` in `init.luau`. Every option is optional:

```lua
require("./signpost/setup")({
    style = "solid",                 -- opaque cards instead of Liquid Glass
    columnMap = false,               -- no column map
    keys = { cheatSheet = "K" },     -- Hyper+K opens the sheet
    hide = { "switchWorkspace" },    -- leave rows off the cheat sheet
})
```

[docs/configuration.md](docs/configuration.md) lists every option.

## Shortcuts

| Keys | What they do |
|---|---|
| Hyper+/ | Open or close the cheat sheet |
| Return | In the cheat sheet: run the row marked ↩ |
| Esc | In the cheat sheet: clear the search, then close |

Hyper means the modifiers in your OmniWM settings, Control+Option+Command by default. The command palette has "Signpost Style: Glass" and "Signpost Style: Solid".

## Documentation

- [Configuration](docs/configuration.md): every option and key
- [Troubleshooting](docs/troubleshooting.md): when something doesn't show or a key doesn't work
- [Contributing](CONTRIBUTING.md): tests, screenshots, how the code is laid out
- [Changelog](CHANGELOG.md)

## Help and feedback

Found a bug or have an idea? [Open an issue](https://github.com/olujicz/omniwm-signpost/issues). For a bug, include the `signpost:` lines from the log; [Troubleshooting](docs/troubleshooting.md#reading-signposts-log) shows how to get them.

## Uninstall

1. Remove the `require("./signpost/setup")` line from `init.luau`.
2. Set your island root in `shell/shell.luau` back to what it was.
3. Run `./install.sh --uninstall` from your checkout. It removes `signpost/` and `shell/widgets/signpost/`, and moves a copy you changed to `.backups/` first.
4. OmniWM reloads on its own; restart it if the island still shows Signpost.

## License

MIT. See [LICENSE](LICENSE).
