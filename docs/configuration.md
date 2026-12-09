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
| `updateCheck` | `true` | Once a day, check whether a new Signpost release is out. `false` turns the check off. |

The check runs `signpost-update --check`, which asks the origin of the checkout you installed from for its release tags (`vX.Y.Z`) and compares the newest with yours. Commits pushed between releases don't count. It never prompts: an SSH key that wants a passphrase makes the check fail quietly instead. After a failed check it tries again after 1, 2, 4 … hours, at most once a day. It is the same source the update itself uses, so Signpost says a version is out exactly when an update would install one. It sends nothing about your setup, and it needs no network permission in OmniWM, since `init.luau` starts it.

When a newer version is out, Signpost shows a notice once for that version, for 15 seconds. It stays up while your pointer is on it, and its close button dismisses it (see [Hover, dismiss and click](notices.md#hover-dismiss-and-click)). The cheat sheet's header shows it too, until you update; clicking it does the same as clicking the notice.

To update, click the notice: the command palette opens on its commands, and you choose "Signpost: Update". The palette has that command at any time. It runs `signpost-update` in the background, and a notice says when Signpost is updated or why it couldn't be. With nothing new it stays quiet. The update's output goes to `.signpost-update.log` in your config folder.

`signpost-update` exports the newest release from the checkout you installed from and runs its `install.sh`. The checkout's branch and any edits in it stay as they are. A linked install (`install.sh --link`) follows the checkout instead: pull there yourself. Only one update runs at a time, and an update that broke off is finished by running it again. You can also run it in a terminal.

### Update button in the bar

If you use OmniWM's workspace bar, add the `signpost-update` widget to it. It stays out of sight while Signpost is up to date. When a new release is out it shows an arrow, and one click on it updates: OmniWM lets a click in the bar run the update directly, which it doesn't allow from the notices.

```lua
-- In shell/shell.luau, in your profile:
trailing = { "media", "signpost-update" },
```

Or add it with Add Widget… in Settings › Styles & Widgets › Bar. It uses your style's look for bar items.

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

When a component raises an alert, Signpost shows it as a notice, so a timer that finishes says so even while the strip is hidden.

### Hidden until you hover

With `componentsOnHover = true` in `setup{}` (default `false`), the strip stays hidden and the notch looks untouched. Move the pointer onto the notch and the strip slides down; rest on a component to open its larger view. Move away and both slide back up. On a display without a notch, the spot is the top middle of the menu bar.

### Pomodoro (experimental)

Signpost has one component of its own, `signpost-pomodoro`: focus and break sessions in the island. It is experimental, so the installer skips it unless you ask for it:

```sh
SIGNPOST_POMODORO=1 ./install.sh
```

Updates skip it too unless `SIGNPOST_POMODORO=1` is set where they run, so a copy you installed stays as it was. Once installed, it is off until you list it; take the line out of `components` to turn it off again (a running session stops showing, and its state is kept for next time).

```lua
components = {
    { id = "pomodoro", widget = "signpost-pomodoro" },
    -- or with your own lengths, in minutes, and the break screen's rules:
    -- { id = "pomodoro", widget = "signpost-pomodoro", focus = 50, shortBreak = 10, discipline = "off" },
},
```

The strip shows the time left. The larger view has start or pause, skip, start over, and a chip that switches between classic 25/5 and deep work 50/10 (a 30-minute long break after 2 rounds). When focus ends, a full-screen break screen offers the break; during it, a short line nudges you to rest. A session keeps running through a reload or a restart.

Breaks you skip, cut short or put off count as strikes, and their time is added to the next break (up to 10 minutes). Each strike takes a way out off the break screen: first +5 min, then +2 min and End break early, then Skip and Pause. A break you keep to the end takes a strike off; a long one clears them all.

| Option | Default | What it does |
|---|---|---|
| `focus` | `25` | Minutes of a focus session. |
| `shortBreak` | `5` | Minutes of a short break. |
| `longBreak` | `15` | Minutes of the long break. |
| `rounds` | `4` | Focus sessions before the long break. |
| `breakTone` | `"gentle"` | The break screen's lines: `"gentle"` or `"firm"`. Firm from the first strike either way. |
| `discipline` | `"escalating"` | `"escalating"` as above, `"strict"` (no way out from the start) or `"off"` (every button, always). |

**Start when you're back.** With `pomodoroAutoStart = true` in `setup{}` (default `false`), focus starts by itself when the Mac is back in use after a lock, a sleep or 5 idle minutes, if nothing is running. Time away at least as long as a due break counts as that break. Leave it out and nothing starts by itself.

OmniWM's Default profile ships no other components, so you add those packages to `shell/widgets/` yourself. See OmniWM's [component reference](https://github.com/OmniNull/OmniWM/blob/main/website/src/content/docs/omnishell/reference/components-configuration.mdx).
