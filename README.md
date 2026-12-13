# Signpost

[![test](https://github.com/olujicz/omniwm-signpost/actions/workflows/test.yml/badge.svg)](https://github.com/olujicz/omniwm-signpost/actions/workflows/test.yml)
[![version](https://img.shields.io/github/v/tag/olujicz/omniwm-signpost?label=version)](CHANGELOG.md)
[![license: MIT](https://img.shields.io/badge/license-MIT-blue)](LICENSE)

Signpost adds window notices and a searchable keyboard cheat sheet to [OmniWM](https://github.com/OmniNull/OmniWM), the tiling window manager for macOS. It runs as one widget in OmniWM's shell island, so there is no extra app to install or keep running.

<p align="center">
  <img src="docs/images/dark-glass-notice.png" alt="A glass notice in dark mode: Floating, App rule: Finder" width="215">
  <img src="docs/images/light-glass-notice.png" alt="The same notice in light mode" width="232">
</p>

## What it does

**Notices.** When a window switches between tiled and floating, a short notice appears at that window. If an app rule caused the change, the notice says so. After your own toggle (Hyper+F) it only confirms where the window is.

**Window state on demand.** Press Hyper+I to see whether the focused window is tiled or floating. The notice also says why: an app rule, your own toggle, or OmniWM's guess.

**Opened elsewhere.** A new window can open on a workspace you can't see. A notice then tells you where it went and which key takes you there. For example: "Opened on Chat · Slack · ✦ 3 go there · ✦ G bring here".

**Bring it here.** Press Hyper+G to bring the window that last opened out of sight next to the one you're working in, and focus it. The palette has it too, as "Signpost: Bring Window Here".

**Column map.** On a niri workspace with two or more columns, a small bar shows at the bottom of the screen when the focused column changes. It stays for a moment. The long segment is the column you're in, and an outlined segment is a column with tabs. It never takes clicks.

**Meeting mode.** Run "Signpost: Meeting Mode" from the command palette when a call starts. Signpost brings the call's window next to the window you're in: Zoom, Teams, Webex or FaceTime, or the focused window for a call in a browser. It pauses its own notices and shows a small "Meeting" chip. Run it again afterwards and the call's window goes back to its workspace. Closing the call's window ends meeting mode too. It has no key unless you give it one with `keys = { meeting = "Y" }`.

**Cheat sheet.** Press Hyper+/ for a panel with every shortcut in your `settings.luau`, plus your workspaces and the apps assigned to them. Type to filter. Esc clears the search, and a second Esc closes the panel.

<img src="docs/images/dark-glass-sheet.png" alt="The cheat sheet on glass in dark mode, with cards for navigation, columns, windows, tools, workspaces and Window mode" width="800">

The sheet also runs what it lists. Click a row to run that action, or a workspace to switch to it. Type a few letters and press Return to run the first match, which the sheet marks with ↩. A numbered row such as "Go to workspace 1–9" runs by Return when you type its key, as in `hyper 2`. For example, Hyper+/ then `float` and Return toggles the focused window between tiled and floating.

The cheat sheet adapts to what you are doing:

- In Window mode, the Window mode card comes first, marked "on now".
- Keys that only work in the other layout (niri or dwindle) are dimmed, and the header shows the focused workspace's layout.
- Apps that aren't installed are left off the Workspaces card.

**Island components.** Signpost takes over OmniWM's island, so it also hosts the island's components: small packages such as a clock or a timer. They show in a strip on the menu bar, split around the notch if your display has one, or stay hidden until you hover the notch. Signpost also has an experimental Pomodoro timer, which the installer skips unless you ask for it. See [Island components](docs/configuration.md#island-components).

**Follows your theme.** Notices, the cheat sheet, the column map and the meeting chip use the colors of your shell theme (`theme` in `shell.luau`). They switch with macOS between light and dark. The component strip stays black so it blends with the notch.

**Glass or solid.** Signpost draws on Liquid Glass by default. If you'd rather not have glass, `style = "solid"` puts everything on opaque cards, with an accent bar on notices. The palette switches between them too: "Signpost Style: Glass" and "Signpost Style: Solid".

| | Glass | Solid |
|---|---|---|
| Banner | <img src="docs/images/dark-glass-banner.png" alt="Glass banner: Opened on Chat, Messages, 3 go there, G bring here" width="337"> | <img src="docs/images/dark-solid-banner.png" alt="Solid banner with a blue accent bar and title" width="328"> |
| HUD | <img src="docs/images/dark-glass-hud.png" alt="Glass HUD: Tiled, Hyper+F to float" width="248"> | <img src="docs/images/dark-solid-hud.png" alt="Solid HUD with a green bar along the top" width="248"> |
| Light mode | <img src="docs/images/light-glass-banner.png" alt="Glass banner in light mode" width="351"> | <img src="docs/images/light-solid-banner.png" alt="Solid banner in light mode" width="366"> |

Every feature can be turned off. See [Configuration](docs/configuration.md).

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

The island covers the whole display so a notice can appear next to any window. Clicks pass through it.

### What the installer changes

- It copies `signpost/` and `shell/widgets/signpost/` into your config folder, and `signpost-notice` into `~/.local/bin`.
- If you edited an installed copy since the last install, it moves that copy to `.backups/` first. An untouched copy is simply replaced.
- It never edits `init.luau`, `shell.luau` or any other file of yours. It prints what to add instead.

If you keep your config in git or yadm, add `.backups/` to your ignore list.

### Update

Signpost checks once a day whether a new release is out. Releases are the version tags on GitHub; changes pushed between them don't count. When one is, a notice tells you once, and the cheat sheet shows it in its header. With the `signpost-update` widget in your bar, an update button shows there too: one click updates.

To update, click the notice and choose "Signpost: Update" in the palette that opens, or run `signpost-update` in a terminal. It installs the newest release from the checkout you installed from, without changing that checkout's branch or your edits in it. A notice tells you when it updated Signpost or couldn't; with nothing new it stays quiet. `signpost-update --check` only says whether there is a new release. A linked install (`--link`) follows its checkout and isn't updated. See [Updates](docs/configuration.md#updates).

Versions restarted at 0.1.0 on 2026-12-08. An install from before (it says 0.1.0 to 0.8.0) won't tell you about the new release on its own: update once by hand.

```sh
cd ~/Projects/omniwm-signpost && git pull && ./install.sh
```

If the config half and the widget come from different versions, Signpost shows a "needs a reinstall" notice. [CHANGELOG.md](CHANGELOG.md) says what changed in each version.

## Configure

Pass options to `setup()` in `init.luau`. Every option is optional:

```lua
require("./signpost/setup")({
    style = "solid",                 -- opaque cards instead of Liquid Glass
    noticeOwnToggles = false,        -- notices only when an app rule moves a window
    keys = { meeting = "Y" },        -- Hyper+Y toggles meeting mode
    hide = { "switchWorkspace" },    -- leave rows off the cheat sheet
})
```

[docs/configuration.md](docs/configuration.md) lists every option, the positions you can move things to, and the island components.

## Shortcuts

| Keys | What they do |
|---|---|
| Hyper+I | Show the focused window's state and why |
| Hyper+/ | Open or close the cheat sheet |
| Hyper+G | Bring the window that last opened elsewhere |
| Return | In the cheat sheet: run the row marked ↩ |
| Esc | In the cheat sheet: clear the search, then close |

Hyper means the modifiers in your OmniWM settings, Control+Option+Command by default. The command palette has the rest: "Signpost: Meeting Mode", "Signpost: Bring Window Here", "Signpost Style: …" and "Signpost Look: …".

## Show your own notices

Any script can post a notice:

```sh
signpost-notice "Build done" --text "42 tests passed" --symbol checkmark.circle --accent green
```

[docs/notices.md](docs/notices.md) covers every flag, the JSON the widget takes, and a few recipes.

## Documentation

- [Configuration](docs/configuration.md): every option, positions, keys, island components
- [Your own notices](docs/notices.md): `signpost-notice`, `omniwmctl` triggers, alerts, recipes
- [Troubleshooting](docs/troubleshooting.md): when something doesn't show or a key doesn't work
- [Contributing](CONTRIBUTING.md): tests, screenshots, how the code is laid out
- [Changelog](CHANGELOG.md)

## Help and feedback

Found a bug or have an idea? [Open an issue](https://github.com/olujicz/omniwm-signpost/issues). For a bug, include the `signpost:` lines from the log; [Troubleshooting](docs/troubleshooting.md#reading-signposts-log) shows how to get them.

## Uninstall

1. Remove the `require("./signpost/setup")` line from `init.luau`.
2. Set your island root in `shell/shell.luau` back to what it was.
3. Delete `signpost/`, `shell/widgets/signpost/`, `shell/widgets/signpost-update/` and `shell/widgets/signpost-pomodoro/` from your config folder, and `~/.local/bin/signpost-notice` and `~/.local/bin/signpost-update`. Take `"signpost-update"` out of your bar if you added it.
4. OmniWM reloads on its own; restart it if the island still shows Signpost.

## License

MIT. See [LICENSE](LICENSE).
