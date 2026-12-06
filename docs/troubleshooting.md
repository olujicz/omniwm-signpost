# Troubleshooting

## Reading Signpost's log

Signpost writes its messages to the macOS log with a `signpost:` prefix. Most problems below start here:

```sh
log show --last 10m --style compact --predicate 'subsystem == "com.barut.OmniWM"' | grep signpost
```

To watch it live while you try something, use `log stream` with the same predicate.

OmniWM also reports widget problems itself:

```sh
omniwmctl query shell-widgets --format json
```

Look for the `signpost` widget's `state` and `problems`.

## Nothing happens after installing

Check the two lines the installer asked you to add:

- `init.luau` has the `require("./signpost/setup")(…)` line.
- The island in `shell/shell.luau` has `root = "signpost"`, and the profile has only one `island = { … }` entry.

OmniWM reloads when these files change. If Signpost still doesn't show, restart OmniWM.

## A key doesn't work, or an option seems ignored

Read the log. Signpost logs a message when:

- an option has the wrong type or an unknown name. It uses the default instead.
- `settings.luau` already binds one of its keys. Your binding wins, and Signpost skips its own. Pick another key with `keys`; see [Keys](configuration.md#keys).
- a key in `keys` has modifiers in it, such as `"Shift+G"`. Give only the key: Signpost adds Hyper.

## A notice from a script doesn't show

- `signpost-notice: command not found`: the installer puts it in `~/.local/bin`. Add that folder to your `PATH`.
- `signpost-notice` exits with a message about a look, an accent or the seconds: the value is wrong. Its message lists the right ones.
- No message, and no notice: the widget dropped it. The log says why, for example `signpost: unknown accent: pink` or `signpost: title is required`.
- A notice with `--display` shows nowhere: the id or name doesn't match a display. Check `omniwmctl query displays`.
- Meeting mode is on: it pauses Signpost's window notices. Your own notices still show.

## An app is missing from the Workspaces card

Signpost asks Spotlight which apps are installed when OmniWM loads your config. After you install a new app, save `init.luau` again or restart OmniWM, so the config loads again. If Spotlight doesn't answer, Signpost shows every app instead.

## Glass is hard to read

Glass shows a blur of whatever is behind it, so a busy wallpaper or window shows through. Two fixes:

- Raise `tint`, for example `tint = 0.8`, to cover more of the glass with the theme's color. Or set System Settings › Appearance › Liquid Glass to Tinted, which Signpost follows when `tint` is unset.
- Switch to the solid style with "Signpost Style: Solid" in the palette, or `style = "solid"` in `setup()`.

## The update check doesn't run

- Look in the log for `signpost: update check:` followed by the reason, such as `main has no upstream branch` or a git error.
- The check needs `git` and the checkout you installed from (`.signpost-source` in your config folder names it).
- `updateCheck = false` in `setup()` turns the check off.

`signpost-update --check` asks the repository directly, without the widget.

## "Signpost needs a reinstall"

The config half (`signpost/`) and the widget (`shell/widgets/signpost/`) come from different versions. That happens when only one of them was copied, or a copy was restored from a backup. Run `signpost-update`, or `install.sh` from your checkout, to put both back in step.

## An update failed

A red "Signpost update failed" notice means the installer stopped partway. An update started from the palette or the bar writes its output to `~/.config/omniwm/.signpost-update.log`, and the notice names that file. Read the log, fix what it reports, then run `signpost-update` again, or `git pull && ./install.sh` in your checkout.

A gray notice is not a failure: Signpost couldn't reach the repository, or your checkout has changes of its own or isn't on a branch. The notice says which.

## Something looks wrong after an update

Run the installer again after `git pull`. It updates both halves, `signpost/` and `shell/widgets/signpost/`, and they must come from the same version.

If you edited an installed copy, the installer moved your copy to `.backups/` in your config folder before it put the new one in place. Compare the two to carry your change over.
