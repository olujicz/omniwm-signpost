# Configuration

Signpost reads its options from the `setup()` call in `init.luau`. Every option is optional, and every switch is on by default, so this is enough:

```lua
require("./signpost/setup")()
```

Pass a table to change something:

```lua
require("./signpost/setup")({
    style = "solid",
    notices = { openedElsewhere = false },
    positions = { notice = "topRight" },
    hide = { "switchWorkspace" },
})
```

OmniWM reloads when you save `init.luau`, so a change shows right away.

If an option has the wrong type, Signpost logs a message and uses the default, so a typo doesn't stop the rest of `init.luau`. See [Troubleshooting](troubleshooting.md#a-key-doesnt-work-or-an-option-seems-ignored) for how to read the log.

## Notices

| Option | Default | What it does |
|---|---|---|
| `notices` | `true` | Hyper+I and the "Opened on …" notice. With `false`, Signpost still answers its own keys: Hyper+G says "Nothing to bring" when there is nothing. A table turns notices on and takes the switch below. |
| `bringHere` | `true` | Hyper+G and "Signpost: Bring Window Here", which bring the last window that opened elsewhere. |

`notices = { … }` takes one switch, `true` unless you say otherwise:

| Switch | What it does |
|---|---|
| `openedElsewhere` | The "Opened on …" notice for a window that opens on a workspace you can't see. |

```lua
notices = { openedElsewhere = false },
```

Signpost shows no notice when a window switches between tiled and floating. To tell floating windows apart, set `borders.floatingColor` in OmniWM's `settings.luau`.

## Look

| Option | Default | What it does |
|---|---|---|
| `style` | `"glass"` | `"glass"` puts notices, the sheet and the chips on Liquid Glass. `"solid"` puts them on opaque cards: notices show as a banner with an accent bar. |

Signpost uses your shell theme's colors and follows macOS light and dark mode. How much of the theme's color covers the glass follows System Settings › Appearance › Liquid Glass (Clear to Tinted) and changes with it.

The palette switches the style too, with "Signpost Style: Glass" and "Signpost Style: Solid". Signpost keeps that choice across restarts, but a `style` option in `init.luau` wins when the config reloads.

"Signpost Look: Glass" and "Signpost Look: Banner" in the palette set the default look. Every notice takes it unless it names its own, Signpost's window notices included. Each command shows the focused window's notice in the new look, so you can compare them. Signpost keeps the choice across restarts. In the solid style, `glass` shows as the banner.

## Positions

A notice about a window sits at the bottom of that window. Other notices sit at the top of the display, under the menu bar. The column map sits at the bottom, above the Dock.

Move any of them with `positions`. Give a spot name, or a table with the spot and a nudge in points (`x` to the right, `y` down):

```lua
positions = {
    window = "top",
    notice = "topRight",
    columnMap = { at = "bottom", y = -20 },
}
```

`window` is where a notice about a window sits on that window: `"bottom"` or `"top"`. The other pieces are `notice` and `columnMap`, and their spots are `top`, `bottom`, `center`, `left`, `right`, `topLeft`, `topRight`, `bottomLeft` and `bottomRight`.

A piece slides in from its own edge.

## Cheat sheet

| Option | Default | What it does |
|---|---|---|
| `cheatSheet` | `true` | The Hyper+/ cheat sheet. A table turns it on and picks what it does (below). |
| `hide` | none | Rows to leave off, by action id or the start of one. The mouse rows are `signpost.mouseMove`, `signpost.mouseResize` and `signpost.mouseScroll`. |
| `labels` | none | New names for rows, keyed by action id. |

`cheatSheet = { … }` takes these switches, all `true` unless you say otherwise:

| Switch | What it does |
|---|---|
| `runsActions` | Click a row, or type and press Return, to run it. `false` makes the sheet read-only. |
| `followsMode` | In Window mode, the sheet opens with the Window mode card first. |
| `followsLayout` | Dim keys that only work in the other layout (niri or dwindle). |
| `workspaces` | The Workspaces card, with the apps assigned to each workspace. |
| `floating` | The "Always floating" apps. |

```lua
cheatSheet = { runsActions = false, floating = false },
```

Up to 0.3.0 these were `sheetRunsActions`, `sheetFollowsMode`, `sheetFollowsLayout`, `showWorkspaces` and `showFloating`. Signpost logs those as unknown options.

Action ids are the `id` values in the `hotkeys` list of your `settings.luau`, such as `toggleScratchpad.1` or `switchWorkspace.3`. The start of an id hides every row that begins with it, so `"switchWorkspace"` hides every "Go to workspace" row:

```lua
hide = { "switchWorkspace", "moveColumnToWorkspace" },
labels = { toggleOverview = "Overview", toggleScratchpad = "Scratchpad" },
```

## Keys

| Option | Default | What it does |
|---|---|---|
| `keys` | `{ windowState = "I", cheatSheet = "/", bring = "G" }` | The keys Signpost binds after Hyper. |
| `hyper` | your Hyper modifiers | The modifiers in front of each key. Defaults to `settings.general.hyperKeyModifiers`. |

A key is one character, or a key name such as `F5`, `Space` or `Slash`. Leave out the modifiers: Signpost adds Hyper itself, so `"Shift+G"` binds nothing.

If `settings.luau` already binds one of Signpost's keys, your binding wins. Signpost logs the clash and skips its own key, so pick another one with `keys`.

## Column map

| Option | Default | What it does |
|---|---|---|
| `columnMap` | `true` | The bar at the bottom of a niri workspace that shows which column you're in. |

## Settings file

| Option | Default | What it does |
|---|---|---|
| `settings` | `settings.luau` | The settings table Signpost reads keys, workspaces and app rules from. You only need it if `settings.luau` isn't next to the `signpost/` folder. |
