# Your own notices

Any script can show a notice in the Signpost island: when a build ends, a download finishes or a long command fails. Use the `signpost-notice` command, or send the JSON straight to `omniwmctl`.

## signpost-notice

The installer puts `signpost-notice` in `~/.local/bin`.

```sh
signpost-notice "Build done" --text "42 tests passed" --symbol checkmark.circle --accent green --seconds 4
```

The title comes first. Every flag after it takes one value:

| Flag | Value |
|---|---|
| `--text` | The second line |
| `--detail` | The third line |
| `--symbol` | An SF Symbol name, such as `checkmark.circle` or `exclamationmark.triangle` |
| `--bundle` | An app's bundle id, to show its icon. When the app isn't installed, the symbol shows instead. |
| `--accent` | `blue` (the default), `amber`, `green`, `red`, `purple`, `gray` or `#rrggbb` |
| `--look` | `glass` (a two-line capsule), `pill` (one line), `banner` or `hud`. In the solid style, `pill` and `glass` show as the banner. |
| `--seconds` | How long it stays, from 0.5 to 30. The default is 1.8. |
| `--display` | Which display shows it: an id such as `display:2`, or a display's name |
| `--command` | A command from your `init.luau` to run when the notice is clicked (see below) |

Without `--look`, the notice takes the default look you picked in the palette ("Signpost Look: …"). Without `--display`, it shows on the display you're working on.

If the title starts with a dash, put `--` before it:

```sh
signpost-notice -- "-3 tests failed"
```

The command checks the look, the accent and the seconds before it sends anything. The widget checks the rest. A notice it can't show is dropped, and the reason goes to the log (see [Troubleshooting](troubleshooting.md#a-notice-from-a-script-doesnt-show)).

## Hover, dismiss and click

A notice at the top of the display (or wherever `positions` puts it) stays up while the pointer is on it, and a small close button shows on its top left corner, as on macOS. Once the pointer leaves, the notice goes after 4 seconds, or sooner if its own time is shorter. A click on the notice hides it too. A notice at a window doesn't take the pointer: clicks there go to the window.

## Clickable notices

With `--command`, a click on the notice runs a command from your `init.luau` (display notices only: window-anchored notices are click-through and ignore `command`). Export the command for widgets with `fromWidgets`:

```lua
omniwm.command("Open Build Log", function()
    omniwm.launch({ "/usr/bin/open", "/tmp/build.log" })
end, { fromWidgets = true })
```

```sh
signpost-notice "Build failed" --accent red --symbol xmark.octagon --command "Open Build Log"
```

OmniWM 0.9 runs such commands only from clicks in a bar, popout or drawer, not from the island where notices show. Until it does, the click opens the command palette's commands, where you choose the command yourself. Signpost tries the direct way first, so a later OmniWM that allows it needs no change.

## Recipes

A notice for how a build ended:

```sh
make test && signpost-notice "Tests passed" --accent green --symbol checkmark.circle \
          || signpost-notice "Tests failed" --accent red --symbol xmark.octagon --seconds 6
```

A shell function that tells you when a long command is done, so you can switch away while it runs:

```sh
notify() {
    "$@"
    rc=$?
    if [ $rc -eq 0 ]; then
        signpost-notice "Done" --text "$*" --accent green --symbol checkmark.circle
    else
        signpost-notice "Failed ($rc)" --text "$*" --accent red --symbol xmark.octagon --seconds 6
    fi
    return $rc
}

notify brew upgrade
```

A notice with an app's icon:

```sh
signpost-notice "Recording" --text "Screen capture is on" --bundle com.apple.QuickTimePlayerX --look banner --accent red
```

Find an app's bundle id with `osascript -e 'id of app "Safari"'`.

## omniwmctl triggers

`signpost-notice` is a wrapper around one `omniwmctl` call. You can send the triggers yourself:

```sh
omniwmctl shell trigger signpost show '{"title":"Hello","text":"From a script","accent":"green"}'
```

The `show` trigger takes a JSON object of at most 4 KB. Only `title` is required:

| Field | Type | Meaning |
|---|---|---|
| `title` | string | The first line |
| `text` | string | The second line |
| `detail` | string | The third line |
| `symbol` | string | An SF Symbol name |
| `bundle` | string | An app's bundle id, for its icon |
| `accent` | string | `blue`, `amber`, `green`, `red`, `purple`, `gray` or `#rrggbb` |
| `look` | string | `pill`, `glass`, `banner` or `hud` |
| `seconds` | number | From 0.5 to 30, default 1.8 |
| `display` | string | A display id or name |
| `command` | string | An `init.luau` command to run on a click (ignored on window-anchored notices, which are click-through) |

The other triggers:

```sh
omniwmctl shell trigger signpost hide                     # hide the notice that shows now
omniwmctl shell trigger signpost look banner              # the default look, kept across restarts
omniwmctl shell trigger signpost style solid              # glass or solid, kept across restarts
omniwmctl shell trigger signpost sheet toggle             # also: open, close
omniwmctl shell trigger signpost sheet open display:2     # open the sheet on one display
```

Get display ids and names from `omniwmctl query displays`.

## Alerts

An alert is for what must not be missed. It shows as a large card in the middle of every display, over a light dim, and stays until you answer it: its button, Dismiss, or `alert off`. Answering it on one display takes it off all of them.

```sh
omniwmctl shell trigger signpost alert '{"title":"All-Hands","detail":"15:00–15:45 · Google Meet",
  "url":"https://meet.google.com/abc-defg-hij","button":"Join","symbol":"video.fill",
  "start":1796652000,"until":1796654700}'
omniwmctl shell trigger signpost alert off
```

The `alert` trigger takes a JSON object of at most 4 KB. Only `title` is required:

| Field | Type | Meaning |
|---|---|---|
| `title` | string | The large line |
| `text` | string | The line above it, next to the symbol |
| `detail` | string | A smaller line under that one |
| `symbol` | string | An SF Symbol name, default `bell.fill` |
| `accent` | string | `blue`, `amber`, `green`, `red`, `purple` or `gray` |
| `url` | string | An `https://` link; the alert gets a button that opens it |
| `button` | string | The button's label, default "Open" |
| `start` | number | Unix seconds: "Starts in 3 min", "Starting now" or "Started 2 min ago" takes the place of `text` |
| `until` | number | Unix seconds: the alert goes by itself then |
| `display` | string | A display id or name; without one, every display |

A new alert replaces the one that shows. The [Mullion](https://github.com/olujicz/omniwm-mullion) style's helper sends one a minute before each meeting with a call.
