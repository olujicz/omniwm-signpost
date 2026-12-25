# Configuration

Signpost reads its options from the `setup()` call in `init.luau`. Every option is optional, and every switch is on by default, so this is enough:

```lua
require("./signpost/setup")()
```

Pass a table to change something:

```lua
require("./signpost/setup")({
    style = "solid",
    columnMap = false,
    hide = { "switchWorkspace" },
})
```

OmniWM reloads when you save `init.luau`, so a change shows right away.

If an option has the wrong type, Signpost logs a message and uses the default, so a typo doesn't stop the rest of `init.luau`. See [Troubleshooting](troubleshooting.md#a-key-doesnt-work-or-an-option-seems-ignored) for how to read the log.

## Look

| Option | Default | What it does |
|---|---|---|
| `style` | `"glass"` | `"glass"` puts the sheet and the column map on Liquid Glass. `"solid"` puts them on opaque cards. |

Signpost uses your shell theme's colors and follows macOS light and dark mode. How much of the theme's color covers the glass follows System Settings › Appearance › Liquid Glass (Clear to Tinted) and changes with it.

The palette switches the style too, with "Signpost Style: Glass" and "Signpost Style: Solid". Signpost keeps that choice across restarts, but a `style` option in `init.luau` wins when the config reloads.

## Cheat sheet

| Option | Default | What it does |
|---|---|---|
| `cheatSheet` | `true` | The Hyper+/ cheat sheet. |
| `hide` | none | Rows to leave off, by action id or the start of one. The mouse rows are `signpost.mouseMove`, `signpost.mouseResize` and `signpost.mouseScroll`. |
| `labels` | none | New names for rows, keyed by action id. |

Action ids are the `id` values in the `hotkeys` list of your `settings.luau`, such as `toggleScratchpad.1` or `switchWorkspace.3`. The start of an id hides every row that begins with it, so `"switchWorkspace"` hides every "Go to workspace" row:

```lua
hide = { "switchWorkspace", "moveColumnToWorkspace" },
labels = { toggleOverview = "Overview", toggleScratchpad = "Scratchpad" },
```

## Keys

| Option | Default | What it does |
|---|---|---|
| `keys` | `{ cheatSheet = "/" }` | The key that opens the cheat sheet, after Hyper. |
| `hyper` | your Hyper modifiers | The modifiers in front of the key. Defaults to `settings.general.hyperKeyModifiers`. |

A key is one character, or a key name such as `F5`, `Space` or `Slash`. Leave out the modifiers: Signpost adds Hyper itself, so `"Shift+G"` binds nothing.

If `settings.luau` already binds that key, your binding wins. Signpost logs the clash and skips its own key, so pick another one with `keys`.

## Column map

| Option | Default | What it does |
|---|---|---|
| `columnMap` | `true` | The bar at the bottom of a niri workspace, above the Dock, that shows which column you're in. |

## Settings file

| Option | Default | What it does |
|---|---|---|
| `settings` | `settings.luau` | The settings table Signpost reads keys, workspaces and app rules from. You only need it if `settings.luau` isn't next to the `signpost/` folder. |
