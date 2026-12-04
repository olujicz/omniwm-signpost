# Changelog

## Unreleased

- Quieter glass edges, closer to macOS's own notifications: no bright highlight along the top, a faint light hairline all the way round and a softer dark one outside, half a point wide. Applies to notices, the cheat sheet, the column map, the meeting chip and the component panel.
- `noticePosition = "top"` puts window notices (Hyper+I and the others) at the top of the window instead of the bottom, below the menu bar when the window reaches under it. The default stays `"bottom"`.
- Closer to native macOS: notices default to a Liquid Glass capsule (the "glass" look, rebuilt), and the cheat sheet, column map, meeting chip and component panel use Liquid Glass too. Text uses macOS sizes, card titles are plain text, and the row Return runs is filled with the accent like Spotlight's top hit. The other looks stay as they were; pick one with `--look` or "Signpost Look: …" in the palette. A look you picked before is kept.
- Styles: `style = "solid"`, or "Signpost Style: Solid" in the palette, brings back the earlier solid look, pill notices included. "Signpost Style: Glass" switches back. Its see-through notices (pill, glass, chip, HUD) now sit on native glass, so the window behind is blurred instead of showing through. The pill does in the glass style too.
- Tint follows macOS: without a `tint` of your own, Signpost reads the Liquid Glass setting (System Settings › Appearance, Clear to Tinted) and matches it, again whenever you leave System Settings. `tint` (0 to 1) still sets it by hand: try `omniwmctl shell set signpost.tint 0.7` to see a value at once.
- In the glass style, the glass notice, the column map, the meeting chip and the HUD notice sit on native Liquid Glass (soft shadow). They stay solid with Reduce Transparency on. The glass notice fits its text (up to 400 points): the title on top, text and detail below, cut short with "…" when longer, and an app's icon carries the notice's symbol as a badge.
- Glass surfaces match macOS's own notifications: a dense, neutral tint over the blur, a dark hairline around the edge and a soft light along the top, without the bright glossy rim of OmniShell's glass.
- The banner and chip looks sit on native Liquid Glass in the glass style. The banner reads like a macOS notification: the app's icon with the symbol as a badge, a bold title and the text below, no accent bar.
- The sheet's cards drop their outlines (a faint fill sets them apart, as in Control Center), with larger, concentric corners.
- The cheat sheet sits on native Liquid Glass too, so it blurs the windows behind it. The frosted material it used before only blurred Signpost's own layers, which left the text of the window behind readable through the sheet.
- Notice accents (blue, amber, green, red, purple, gray) and the meeting chip's dot use the theme's system colors, so they stay readable in light mode.
- The cheat sheet names OmniWM 0.9's new actions (Undo and Redo layout change, Columns on screen, Resize toward…, OmniWM settings) and puts them on the right cards.
- Fixed: the cheat sheet's catalog held eight stray copies of its layout table inside the grouping code (left over from 0.4.0). It worked, but rebuilt that table on every lookup.
- Signpost needs OmniWM 0.9 or later; the README said 0.8.
- Fixed: with Reduce Transparency on, notices, the sheet and the chips turn solid. Before, a see-through surface lost its blur but stayed see-through.
- Signpost follows your theme: notices, the sheet, the column map and the meeting chip use the shell palette's colors and switch with macOS light and dark mode. Switch: `followAppearance = false` keeps the always-dark look.

- Bring it here: Hyper+G (or "Signpost: Bring Window Here" in the palette) brings the window that last opened out of sight next to the focused one. The "Opened on …" notice names the key. Switch: `bringHere`; key: `keys.bring`.
- Column map: on niri workspaces with two or more columns, a small bar at the bottom shows for a moment which column you're in when that changes. Switch: `columnMap`.
- Meeting mode: "Signpost: Meeting Mode" in the palette brings the call's window here, pauses Signpost's notices and shows a "Meeting" chip; run it again to send the window back. Switches: `meetingMode`, `meetingApps`; key: `keys.meeting` (none by default).

- The cheat sheet runs actions: click a row to run it, or type and press Return to run the first match (marked ↩). Click a workspace to switch to it. Rows OmniWM can't run from outside a key press (undo, marks, opening apps) stay plain text. Switch: `sheetRunsActions`.
- Island components: the components listed under `island.components` in `shell.luau` show in a strip on the menu bar, split around the notch. Click one to open its expanded view. Nothing shows when the list is empty.

- Fixed: two Signpost keys set to the same key (say `keys = { bring = "I" }`) were both bound. The first one keeps the key now, and the log names the one left without.
- Fixed: a `settings.luau` hotkey that writes Hyper's modifiers in another order, or as `cmd`/`ctrl`/`alt`, now counts as a clash with Signpost's keys.
- Fixed: "Nothing to bring" says why: the window is in a scratchpad, it has closed, or nothing opened elsewhere.
- Fixed: the column map no longer flashes an old change when you close the sheet or come back to a display.
- `signpost-notice` wants options with their dashes: `text foo` is an error now, not `--text foo`.
- `install.sh` backs up a `signpost-notice` you changed, like the config folders. The first run after this update may back up an older copy once, since it has no checksum yet.
- The `mode` trigger takes just the mode's name; a display after it is still accepted and ignored.
- Tests also type-check the sources (`luau-analyze`) and the `signpost-notice` command, and run on GitHub for every push and pull request.

## 0.4.0 (2026-12-02)

- "Opened elsewhere" notice: a new window on a workspace no display shows says where it went and which key switches there. Quiet for the first seconds after loading. Switch: `noticeOpenedElsewhere`.
- Layout-aware sheet: keys that only work in the other layout (niri or dwindle) are dimmed, and the header shows the focused workspace's layout. Switch: `sheetFollowsLayout`.

## 0.3.0 (2026-12-02)

- After your own float/tile toggle (Hyper+F, palette, CLI) the notice no longer says "you toggled it"; it just confirms where the window is. Switch: `noticeOwnToggles = false` turns those notices off (rule changes still show).
- The cheat sheet follows the mode: opened in Window mode, the Window mode card comes first, marked "on now". Switch: `sheetFollowsMode`.

## 0.2.0 (2026-12-02)

- `keys` option to change Hyper+I and Hyper+/; a key `settings.luau` already binds is left to it and logged.
- Wrong option types are logged and replaced by their defaults instead of stopping init.luau; a second `setup()` call is refused.
- Cheat sheet: columns balanced by height, the panel fits its content, apps that aren't installed are left out (bundle ids match in any case), and "Always floating" shows even without workspace apps.
- Leftover sheet data is cleared when the sheet shrinks or is switched off.
- Faster sheet: the view is rebuilt only when it changes, and an incomplete data set isn't re-read on every render.
- `install.sh`: `--link` for development (anywhere on the line), unknown options rejected, backups only of copies you changed (mirroring their paths), a PATH note, and a complete `shell.luau` when there is none.

## 0.1.0 (2026-12-02)

- First release: window notices (tiled/floating, Hyper+I) and the Hyper+/ cheat sheet, each behind a switch in `setup()`.
