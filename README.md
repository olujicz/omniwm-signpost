# Signpost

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

**Island components.** Signpost takes over OmniWM's island, so it also hosts the island's components: small packages such as a clock or a timer. List them under `island.components` in `shell.luau` and they show in a strip on the menu bar, split around the notch if your display has one. Click one to open its larger view below the strip. OmniWM's Default profile ships no components, so you add the packages to `shell/widgets/` yourself. See OmniWM's [component reference](https://github.com/OmniNull/OmniWM/blob/main/website/src/content/docs/omnishell/reference/components-configuration.mdx).

```lua
island = {
    root = "signpost",
    -- ...
    components = {
        { id = "tokyo", widget = "world-clock", zone = "Asia/Tokyo", label = "Tokyo" },
    },
},
```

**Follows your theme.** Notices, the cheat sheet, the column map and the meeting chip use the colors of your shell theme (`theme` in `shell.luau`). They switch with macOS between light and dark. The component strip stays black so it blends with the notch.

**Glass or solid.** Signpost draws on Liquid Glass by default. If you'd rather not have glass, `style = "solid"` puts everything on opaque cards, with an accent bar on notices. The palette switches between them too: "Signpost Style: Glass" and "Signpost Style: Solid".

| | Glass | Solid |
|---|---|---|
| Banner | <img src="docs/images/dark-glass-banner.png" alt="Glass banner: Opened on Chat, Messages, 3 go there, G bring here" width="337"> | <img src="docs/images/dark-solid-banner.png" alt="Solid banner with a blue accent bar and title" width="328"> |
| HUD | <img src="docs/images/dark-glass-hud.png" alt="Glass HUD: Tiled, Hyper+F to float" width="248"> | <img src="docs/images/dark-solid-hud.png" alt="Solid HUD with a green bar along the top" width="248"> |
| Light mode | <img src="docs/images/light-glass-banner.png" alt="Glass banner in light mode" width="351"> | <img src="docs/images/light-solid-banner.png" alt="Solid banner in light mode" width="366"> |

Every feature can be turned off. See [Options](#options). The strip shows only when `island.components` lists something.

## Requirements

- macOS with OmniWM 0.9 or later (Signpost needs `init.luau`, which 0.9 added)
- `jq`, only for the `signpost-notice` command (`brew install jq`)

## Install

1. Clone the repository and run the installer:

   ```sh
   git clone https://github.com/olujicz/omniwm-signpost ~/Projects/omniwm-signpost
   ~/Projects/omniwm-signpost/install.sh
   ```

   By default it installs into `~/.config/omniwm`. Pass another folder as the first argument to install somewhere else.

2. Add this line to `init.luau`, once:

   ```lua
   require("./signpost/setup")({ notices = true, cheatSheet = true })
   ```

3. Point your shell profile's island at Signpost in `shell/shell.luau`:

   ```lua
   island = { root = "signpost", displays = "all", width = 8192, height = 8192, fullscreen = "hide" },
   ```

   OmniWM has one island root per profile, so this replaces the island you have now. If your profile already has an `island = { ... }` entry, change that one instead of adding a second. If you don't have a `shell/shell.luau` yet, the installer prints a complete one to start from.

4. OmniWM reloads on its own when config files change. If Signpost doesn't show, restart OmniWM.

The island covers the whole display so a notice can appear next to any window. Clicks pass through it.

### What the installer changes

- It copies `signpost/` and `shell/widgets/signpost/` into your config folder, and `signpost-notice` into `~/.local/bin`.
- If you edited an installed copy since the last install, it moves that copy to `.backups/` first. An untouched copy is simply replaced.
- It never edits `init.luau`, `shell.luau` or any other file of yours. It prints what to add instead.

It is safe to run again, for example after `git pull`. If you keep your config in git or yadm, add `.backups/` to your ignore list.

## Options

Pass options to `setup()` in `init.luau`. All are optional, and every switch is on by default.

```lua
require("./signpost/setup")({
    notices = true,
    cheatSheet = true,
    hide = { "switchWorkspace" },
    labels = { toggleOverview = "Overview" },
})
```

| Option | Default | What it does |
|---|---|---|
| `notices` | `true` | Window notices and Hyper+I. `false` turns them off; Signpost still answers its own keys (Hyper+G says "Nothing to bring" when there is nothing). |
| `noticeOwnToggles` | `true` | A notice after your own float or tile toggle. `false` keeps only the ones caused by rules. |
| `noticeOpenedElsewhere` | `true` | The "Opened on …" notice for windows that open out of sight. |
| `followAppearance` | `true` | Signpost uses your shell theme's colors and follows macOS light and dark mode. `false` keeps the original always-dark look. |
| `style` | `"glass"` | `"glass"` puts notices, the sheet and the chips on Liquid Glass. `"solid"` puts them on solid cards instead, for anyone who prefers that to glass: notices show as a banner with an accent bar, or as a solid HUD. The palette switches it too: "Signpost Style: Glass" or "Signpost Style: Solid". |
| `tint` | macOS | How much of the theme's color covers the glass of notices, the sheet and the chips, from `0` (clear blur) to `1` (solid). Unset, it follows macOS's Liquid Glass setting (System Settings › Appearance, Clear to Tinted) and changes with it. |
| `bringHere` | `true` | Hyper+G and the palette command that bring the last window that opened elsewhere. |
| `noticePosition` | `"bottom"` | Where a window notice (Hyper+I and the others) sits on its window: `"bottom"` or `"top"`. |
| `positions` | see below | Where the notice, the HUD, the column map and the meeting chip sit on the display. |
| `columnMap` | `true` | The column map at the bottom of niri workspaces. |
| `meetingMode` | `true` | The "Signpost: Meeting Mode" palette command. |
| `meetingApps` | Zoom, Teams, Webex, FaceTime | Bundle ids of call apps that meeting mode looks for. |
| `cheatSheet` | `true` | The Hyper+/ cheat sheet. |
| `sheetFollowsMode` | `true` | In Window mode, the sheet opens with the Window mode card first. |
| `sheetFollowsLayout` | `true` | Dims keys that only work in the other layout. |
| `sheetRunsActions` | `true` | Click a row, or type and press Return, to run it. `false` makes the sheet read-only. |
| `showWorkspaces` | `true` | The Workspaces card on the sheet. |
| `showFloating` | `true` | The "Always floating" apps on the sheet. |
| `hide` | none | Action ids, or the first part of an id, to leave off the sheet, such as `"switchWorkspace"`. |
| `labels` | none | New names for rows on the sheet, keyed by action id. |
| `keys` | `{ windowState = "I", cheatSheet = "/", bring = "G" }` | The keys Signpost binds after Hyper. Add `meeting = "…"` to give meeting mode a key. |
| `hyper` | your Hyper modifiers | Defaults to `settings.general.hyperKeyModifiers`. |
| `settings` | `settings.luau` | The settings table to read. You only need this if `settings.luau` isn't next to the `signpost/` folder. |

### Positions

By default, a notice and the meeting chip sit at the top, under the menu bar. The HUD sits low in the middle, as on older macOS, and the column map at the bottom, above the Dock. Move any of them with `positions`: a spot name, or a table with the spot and a nudge in points (`x` to the right, `y` down).

```lua
positions = {
    notice = "topRight",
    hud = "center",
    meetingChip = "topLeft",
    columnMap = { at = "bottom", y = -20 },
}
```

Spots: `top`, `bottom`, `center`, `left`, `right`, `topLeft`, `topRight`, `bottomLeft`, `bottomRight`. A piece slides in from its own edge, and a notice in the same spot as the meeting chip goes past it. Notices on a window keep `noticePosition`: the top or bottom of the window.

If an option has the wrong type, Signpost logs a message and uses the default, so a typo doesn't stop the rest of `init.luau`. If `settings.luau` already binds Hyper+I, Hyper+/ or Hyper+G, your binding wins. Signpost logs the clash and skips its own key, and you can pick another one with `keys`.

## Shortcuts

| Keys | What they do |
|---|---|
| Hyper+I | Show the focused window's state and why |
| Hyper+/ | Open or close the cheat sheet |
| Hyper+G | Bring the window that last opened elsewhere |
| Return | In the cheat sheet: run the row marked ↩ |
| Esc | In the cheat sheet: clear the search, then close |

Hyper means the modifiers in your OmniWM settings, Control+Option+Command by default.

## Show your own notices

Any script can post a notice. The `signpost-notice` command is the easy way:

```sh
signpost-notice "Build done" --text "42 tests passed" --symbol checkmark.circle --seconds 4
```

| Flag | Value |
|---|---|
| `--text`, `--detail` | Second and third lines |
| `--bundle` | App bundle id, to show its icon (the symbol when the app isn't installed) |
| `--symbol` | SF Symbol name |
| `--accent` | `blue`, `amber`, `green`, `red`, `purple`, `gray` or `#rrggbb` |
| `--look` | `glass` (a two-line capsule), `pill` (one line), `banner` or `hud`. In the solid style, `pill` and `glass` show as the banner. |
| `--seconds` | How long it stays, from 0.5 to 10 |
| `--display` | A display id such as `display:2` |

If the title starts with a dash, put `--` before it: `signpost-notice -- "-3 tests failed"`.

The widget also takes triggers straight from `omniwmctl`:

```sh
omniwmctl shell trigger signpost show '{"title":"Hello","accent":"green"}'
omniwmctl shell trigger signpost look glass        # default look, kept across restarts
omniwmctl shell trigger signpost style solid     # glass or solid, kept across restarts
omniwmctl shell trigger signpost hide
omniwmctl shell trigger signpost sheet toggle      # also: open, close
omniwmctl shell trigger signpost sheet open display:2
```

Get display ids from `omniwmctl query displays`. The command palette also has "Signpost Look" commands for trying the four looks.

## Troubleshooting

**Nothing happens after installing.** Check that `init.luau` has the `setup` line and that the island root in `shell/shell.luau` is `"signpost"`. Then restart OmniWM.

**A key doesn't work, or an option seems ignored.** Signpost writes its messages to the macOS log with a `signpost:` prefix:

```sh
log show --last 10m --style compact --predicate 'subsystem == "com.barut.OmniWM"' | grep signpost
```

**An app is missing from the Workspaces card.** Signpost asks Spotlight which apps are installed when OmniWM loads your config. Save `init.luau` again (or restart OmniWM) after installing a new app, so the config loads again. If Spotlight doesn't answer, Signpost shows every app instead.

## Uninstall

1. Remove the `require("./signpost/setup")` line from `init.luau`.
2. Set your island root in `shell/shell.luau` back to what it was.
3. Delete `signpost/` and `shell/widgets/signpost/` from your config folder, and `~/.local/bin/signpost-notice`.
4. OmniWM reloads on its own; restart it if the island still shows Signpost.

## Development

```sh
./install.sh --link   # link your config to this checkout; edits take effect when OmniWM reloads
tests/run.sh          # every test; needs luau and luau-analyze (mise exec luau@0.748) and sh
tools/screenshots.sh --both   # retake the images in docs/images, in dark and light mode
```

Run `tools/screenshots.sh` on an empty workspace: glass shows a blur of whatever is behind it. It needs `jq`, `luau` and ImageMagick. While it runs it hides desktop widgets, and with `--both` it switches macOS to light mode. It puts both back when it ends, even after Ctrl-C.

The cheat sheet in the images shows your keys with made-up workspaces and apps. Your own sheet comes back at the end: the script adds a comment line to `init.luau` so OmniWM reloads, then puts the file back as it was. The script can't tell which style you use, so it leaves Signpost in the glass style; pass `--style solid` to end in solid.

The code is in two parts:

- `config/signpost/` runs in OmniWM's config. It binds the keys, listens for window events and publishes the cheat-sheet data.
- `shell/widgets/signpost/` is the island widget that draws the notices and the sheet. Its `init.luau` only hands OmniShell's globals (`ui`, `omniwm`, `json`) to `root.luau`, which builds the layers (`noticelayer`, `overlays`, `sheetlayer`), so `tests/root.test.luau` runs the whole widget with fakes (`tests/fakeshell.luau`).

The config side sends the cheat-sheet data to the widget as JSON in shell variables (`signpost.sheet.*`). The widget reads it only when the version stamp matches.

## License

MIT. See [LICENSE](LICENSE).
