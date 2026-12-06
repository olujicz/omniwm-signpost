# Configuration

Signpost reads its options from the `setup()` call in `init.luau`. Every option is optional, and every switch is on by default, so this is enough:

```lua
require("./signpost/setup")()
```

Pass a table to change something:

```lua
require("./signpost/setup")({
    style = "solid",
    noticeOwnToggles = false,
    positions = { notice = "topRight" },
    hide = { "switchWorkspace" },
})
```

OmniWM reloads when you save `init.luau`, so a change shows right away.

If an option has the wrong type, Signpost logs a message and uses the default, so a typo doesn't stop the rest of `init.luau`. See [Troubleshooting](troubleshooting.md#a-key-doesnt-work-or-an-option-seems-ignored) for how to read the log.

## Notices

| Option | Default | What it does |
|---|---|---|
| `notices` | `true` | Window notices and Hyper+I. With `false`, Signpost still answers its own keys: Hyper+G says "Nothing to bring" when there is nothing. |
| `noticeOwnToggles` | `true` | A notice after your own float or tile toggle. `false` keeps only the ones an app rule caused. |
| `noticeOpenedElsewhere` | `true` | The "Opened on …" notice for a window that opens on a workspace you can't see. |
| `noticePosition` | `"bottom"` | Where a notice about a window sits on that window: `"bottom"` or `"top"`. |
| `bringHere` | `true` | Hyper+G and "Signpost: Bring Window Here", which bring the last window that opened elsewhere. |

## Look

| Option | Default | What it does |
|---|---|---|
| `style` | `"glass"` | `"glass"` puts notices, the sheet and the chips on Liquid Glass. `"solid"` puts them on opaque cards: notices show as a banner with an accent bar, or as a solid HUD. |
| `tint` | macOS | How much of the theme's color covers the glass, from `0` (a clear blur) to `1` (solid). Unset, it follows System Settings › Appearance › Liquid Glass (Clear to Tinted) and changes with it. |
| `followAppearance` | `true` | Use your shell theme's colors and follow macOS light and dark mode. `false` keeps Signpost's original always-dark look. |

The palette switches the style too, with "Signpost Style: Glass" and "Signpost Style: Solid". Signpost keeps that choice across restarts, but a `style` option in `init.luau` wins when the config reloads.

"Signpost Look: Pill", "Glass", "Banner" and "HUD" in the palette set the default look. Every notice takes it unless it names its own, Signpost's window notices included. Each command shows the focused window's notice in the new look, so you can compare them. Signpost keeps the choice across restarts. In the solid style, `pill` and `glass` show as the banner.

## Positions

By default a notice and the meeting chip sit at the top, under the menu bar. The HUD sits low in the middle, as on older macOS, and the column map sits at the bottom, above the Dock.

Move any of them with `positions`. Give a spot name, or a table with the spot and a nudge in points (`x` to the right, `y` down):

```lua
positions = {
    notice = "topRight",
    hud = "center",
    meetingChip = "topLeft",
    columnMap = { at = "bottom", y = -20 },
}
```

The pieces are `notice`, `hud`, `columnMap` and `meetingChip`. The spots are `top`, `bottom`, `center`, `left`, `right`, `topLeft`, `topRight`, `bottomLeft` and `bottomRight`.

A piece slides in from its own edge. A notice in the same spot as the meeting chip sits past it instead of on top of it. Notices about a window ignore `positions` and use `noticePosition`: the top or bottom of that window.

## Cheat sheet

| Option | Default | What it does |
|---|---|---|
| `cheatSheet` | `true` | The Hyper+/ cheat sheet. |
| `sheetRunsActions` | `true` | Click a row, or type and press Return, to run it. `false` makes the sheet read-only. |
| `sheetFollowsMode` | `true` | In Window mode, the sheet opens with the Window mode card first. |
| `sheetFollowsLayout` | `true` | Dim keys that only work in the other layout (niri or dwindle). |
| `showWorkspaces` | `true` | The Workspaces card, with the apps assigned to each workspace. |
| `showFloating` | `true` | The "Always floating" apps. |
| `hide` | none | Rows to leave off, by action id or the start of one. |
| `labels` | none | New names for rows, keyed by action id. |

Action ids are the `id` values in the `hotkeys` list of your `settings.luau`, such as `toggleScratchpad.1` or `switchWorkspace.3`. The start of an id hides every row that begins with it, so `"switchWorkspace"` hides every "Go to workspace" row:

```lua
hide = { "switchWorkspace", "moveColumnToWorkspace" },
labels = { toggleOverview = "Overview", toggleScratchpad = "Scratchpad" },
```

## Keys

| Option | Default | What it does |
|---|---|---|
| `keys` | `{ windowState = "I", cheatSheet = "/", bring = "G" }` | The keys Signpost binds after Hyper. Add `meeting = "…"` to give meeting mode a key. |
| `hyper` | your Hyper modifiers | The modifiers in front of each key. Defaults to `settings.general.hyperKeyModifiers`. |

A key is one character, or a key name such as `F5`, `Space` or `Slash`. Leave out the modifiers: Signpost adds Hyper itself, so `"Shift+G"` binds nothing.

If `settings.luau` already binds one of Signpost's keys, your binding wins. Signpost logs the clash and skips its own key, so pick another one with `keys`.

## Column map and meeting mode

| Option | Default | What it does |
|---|---|---|
| `columnMap` | `true` | The bar at the bottom of a niri workspace that shows which column you're in. |
| `meetingMode` | `true` | The "Signpost: Meeting Mode" palette command. |
| `meetingApps` | Zoom, Teams, Webex, FaceTime | Bundle ids of the call apps meeting mode looks for. It takes the focused window if that belongs to a call app, then any call app's window, and otherwise the focused window, for a call in a browser. |

To add another call app, list the defaults along with it, since `meetingApps` replaces the list:

```lua
meetingApps = {
    "us.zoom.xos", "com.microsoft.teams2", "com.microsoft.teams",
    "com.cisco.webexmeetingsapp", "Cisco-Systems.Spark", "com.apple.FaceTime",
    "com.tinyspeck.slackmacgap", -- Slack huddles
},
```

## Updates

| Option | Default | What it does |
|---|---|---|
| `updateCheck` | `true` | Once a day, ask GitHub whether a newer Signpost is out. `false` stops the requests. |

The check reads the version tags of the Signpost repository from `api.github.com`. It sends nothing about your setup; GitHub sees it like any other web request. Before the first request, OmniWM asks whether Signpost may reach that host. Change the answer later in OmniWM's Settings › Network & Permissions.

When a newer version is out, Signpost shows a notice once for that version. The cheat sheet's header shows it too, until you update.

`signpost-update` installs it: it pulls the checkout you installed from, then runs `install.sh` again, copied or linked as before. It refuses when the checkout has commits of its own that clash. To run it from the command palette, add a Launcher entry to `settings.luau`:

```lua
launcher = {
    entries = {
        { name = "Signpost: Update", kind = "command", command = "~/.local/bin/signpost-update",
          shell = "zsh", terminal = "background" },
    },
},
```

Or add it in OmniWM's Launcher with Add › Command. Background runs show their output in Settings › Launcher, and `signpost-update` shows a notice when it updated Signpost or couldn't. When there is nothing new it stays quiet.

If you installed into a config folder other than `~/.config/omniwm`, set `OMNIWM_CONFIG_DIR` for `signpost-update` too.

## Settings file

| Option | Default | What it does |
|---|---|---|
| `settings` | `settings.luau` | The settings table Signpost reads keys, workspaces and app rules from. You only need it if `settings.luau` isn't next to the `signpost/` folder. |

## Island components

Signpost takes over OmniWM's island, so it also hosts the island's components: small packages such as a clock or a timer. List them under `island.components` in `shell/shell.luau`:

```lua
island = {
    root = "signpost",
    -- ...
    components = {
        { id = "tokyo", widget = "world-clock", zone = "Asia/Tokyo", label = "Tokyo" },
    },
},
```

They show in a strip on the menu bar, split around the notch if your display has one. Click one to open its larger view below the strip. The strip stays black so it blends with the notch, and it shows only when `components` lists something.

OmniWM's Default profile ships no components, so you add the packages to `shell/widgets/` yourself. See OmniWM's [component reference](https://github.com/OmniNull/OmniWM/blob/main/website/src/content/docs/omnishell/reference/components-configuration.mdx).
