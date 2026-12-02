# Signpost

Window notices and a searchable keyboard cheat sheet for [OmniWM](https://github.com/OmniNull/OmniWM) 0.8+, in one shell island widget.

- **Notices**: a short notice when a window turns tiled or floating, at the window (top of the screen as fallback). Hyper+I shows the focused window's state and why (app rule, manual toggle, size limits).
- **Cheat sheet**: Hyper+/ opens a panel with every shortcut from your `settings.luau`, your workspaces and their apps (apps that aren't installed are left out; Spotlight tells which are). Type to search; Esc closes.

## Install

```sh
git clone <this repo> ~/Projects/omniwm-signpost
~/Projects/omniwm-signpost/install.sh            # or: install.sh /path/to/omniwm-config
```

It copies `signpost/` and `shell/widgets/signpost/` into your config (old copies go to `.backups/`) and `signpost-notice` into `~/.local/bin`. It never edits your files; it prints the two lines to add:

```lua
-- init.luau
require("./signpost/setup")({ notices = true, cheatSheet = true })
```

```lua
-- shell/shell.luau, in your profile
island = { root = "signpost", displays = "all", width = 8192, height = 8192, fullscreen = "hide" },
```

Then Reload Config. The island covers the whole display so a notice can sit at a window; clicks pass through it.

## Options

```lua
require("./signpost/setup")({
    notices = true,            -- false: no window notices, no Hyper+I
    cheatSheet = true,         -- false: no Hyper+/ sheet
    hide = { "switchWorkspace" },               -- ids or bases to leave off the sheet
    labels = { toggleOverview = "Overview" },   -- rename rows on the sheet
    showWorkspaces = true,
    showFloating = true,
    -- hyper = "Control+Option+Command",        -- default: settings.general.hyperKeyModifiers
    -- settings = require("./settings"),        -- default: ../settings next to signpost/
})
```

## Triggers and CLI

```sh
omniwmctl shell trigger signpost sheet toggle|open|close [display]
omniwmctl shell trigger signpost show '<json>'      # a notice
omniwmctl shell trigger signpost look pill|glass|banner|chip|hud
omniwmctl shell trigger signpost hide
signpost-notice "Build done" --text "42 tests" --symbol checkmark.circle --seconds 4
```

The palette also gets "Signpost Look: …" commands.

## Develop

```sh
./install.sh --link   # config points at this checkout: edit, then Reload Config
tests/run.sh          # needs luau (mise exec luau@0.748)
```

## License

MIT. See [LICENSE](LICENSE).
