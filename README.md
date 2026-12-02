# Signpost

Window notices and a searchable keyboard cheat sheet for [OmniWM](https://github.com/OmniNull/OmniWM) 0.8+, in one shell island widget.

- **Notices**: a short notice when a window turns tiled or floating, at the window (top of the screen as fallback). A change by an app rule says so; after your own toggle (Hyper+F) it just confirms where the window is. Hyper+I shows the focused window's state and why (app rule, manual toggle, size limits). A new window that opens on a workspace no display shows gets "Opened on Chat · Slack · ✦ 3 to go there".
- **Cheat sheet**: Hyper+/ opens a panel with every shortcut from your `settings.luau`, your workspaces and their apps. Apps that aren't installed are left out (Spotlight tells which are). Type to search; Esc clears, then closes. Opened in Window mode, it puts the Window mode card first, marked "on now". Keys that only work in the other layout (niri or dwindle) are dimmed, and the header shows the focused workspace's layout.

## Install

```sh
git clone https://github.com/olujicz/omniwm-signpost ~/Projects/omniwm-signpost
~/Projects/omniwm-signpost/install.sh            # or: install.sh /path/to/omniwm-config
```

It copies `signpost/` and `shell/widgets/signpost/` into your config and `signpost-notice` into `~/.local/bin` (put that on your `PATH` to use it by name). A copy you changed is moved to `.backups/` first; add `.backups/` to your dotfiles' ignore list. It never edits your files; it prints what to add:

```lua
-- init.luau (call it once)
require("./signpost/setup")({ notices = true, cheatSheet = true })
```

```lua
-- shell/shell.luau, in your profile
island = { root = "signpost", displays = "all", width = 8192, height = 8192, fullscreen = "hide" },
```

⚠️ This **replaces your current island**: OmniWM has one island root per profile. If the profile already has an `island = { ... }`, change that one instead of adding a second. No `shell/shell.luau` yet? The installer prints a complete one.

Then Reload Config. The island covers the whole display so a notice can sit at a window; clicks pass through it.

## Options

```lua
require("./signpost/setup")({
    notices = true,            -- false: no window notices, no Hyper+I
    cheatSheet = true,         -- false: no Hyper+/ sheet
    noticeOwnToggles = true,   -- false: no notice after your own float/tile toggle
    noticeOpenedElsewhere = true,  -- false: no "Opened on …" notice
    sheetFollowsLayout = true, -- false: no dimming of other-layout keys
    sheetFollowsMode = true,   -- false: the sheet keeps its order in Window mode
    keys = { windowState = "I", cheatSheet = "/" },   -- the keys after Hyper
    hide = { "switchWorkspace" },               -- ids or bases to leave off the sheet
    labels = { toggleOverview = "Overview" },   -- rename rows on the sheet
    showWorkspaces = true,
    showFloating = true,
    -- hyper = "Control+Option+Command",        -- default: settings.general.hyperKeyModifiers
    -- settings = require("./settings"),        -- default: settings.luau next to signpost/
})
```

A wrong option type is logged (`signpost: ...` in Console, subsystem `com.barut.OmniWM`) and its default used. If `settings.luau` already binds Hyper+I or Hyper+/, that binding wins: Signpost logs it and skips its own key; pick another with `keys`.

## Triggers and CLI

```sh
omniwmctl shell trigger signpost sheet toggle|open|close [display:N]   # ids from: omniwmctl query displays
omniwmctl shell trigger signpost show '<json>'                         # a notice
omniwmctl shell trigger signpost look pill|glass|banner|chip|hud
omniwmctl shell trigger signpost hide
omniwmctl shell trigger signpost mode <name> [display:N]               # setup sends this on each mode change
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
