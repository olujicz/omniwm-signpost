# Changelog

## Unreleased

### Fixed

- After a `git pull` in your checkout without `install.sh`, Signpost said a newer version was out, but "Signpost: Update" found nothing to do. The update check now compares with the version you have installed, and the update installs it.
- `install.sh` refuses a checkout cloned where Signpost installs (such as `~/.config/omniwm/signpost`). It used to move the checkout into `.backups/` and then fail.
- A meeting carried over a reload ends if its call window closed meanwhile. Before, the chip stayed and notices stayed paused.
- The "is out" and "needs a reinstall" notices wait for a display you can see. Under a fullscreen app they used to show on a hidden island and never come back.
- A bad meeting-chip or cheat-sheet payload logs why it couldn't be read, not "nil".

## 0.8.0 (2026-12-07)

### Added

- Alerts: `omniwmctl shell trigger signpost alert '<json>'` shows a large card in the middle of every display, over a light dim, for what must not be missed, such as a meeting about to start. It stays until you click its button or Dismiss, `alert off` comes, or its `until` time passes. With a `url` it gets a button that opens it (`button` names it, say "Join"), and with a `start` time it counts down to it. See [Your own notices](docs/notices.md#alerts).

## 0.7.1 (2026-12-06)

### Changed

- A notice stays up while the pointer is on it and shows a close button on its top left corner, as macOS's notifications do. After the pointer leaves, it goes within 4 seconds.
- Notices can stay up to 30 seconds (was 10).
- The update notices stay longer: "is out" 15 seconds, "needs a reinstall" and "update failed" 12. A failed update in the background says where its log is.

## 0.7.0 (2026-12-06)

Updating from 0.6.0 or earlier takes one manual step, since those versions have no updater: in your checkout, run `git pull && ./install.sh`. From 0.7.0 on, Signpost tells you about new versions and updates itself from a click.

### New

- Update check: once a day Signpost asks the checkout it was installed from whether its upstream has a newer version, and shows a notice once for each new version and a tag in the cheat sheet's header. `updateCheck = false` turns it off.
- The `signpost-update` bar widget: an update button that shows only when a newer version is out, and updates in one click.
- `signpost-update` pulls the checkout you installed from and installs again. A notice says when it updated Signpost or couldn't; with nothing new it stays quiet. `--check` only says whether a newer version is out. "Signpost: Update" in the command palette runs it in the background; clicking the update notice opens the palette there.
- `signpost-notice --command <name>` (and `command` in the JSON): clicking the notice runs that `init.luau` command, or opens the palette where it is.
- A "needs a reinstall" notice when the config half and the widget come from different versions.

## 0.6.0 (2026-12-06)

### New

- `positions` in setup() moves the notice, the HUD, the column map and the meeting chip to one of nine spots on the display (top, bottom, center, left, right and the four corners), with a nudge in points. Each piece slides in from its own edge, stays clear of the menu bar and the Dock, and a notice in the meeting chip's spot goes past the chip.

### Look

- The HUD has its own spot, low in the middle of the display as on older macOS, instead of sharing the notice's spot at the top. Move it with `positions = { hud = "…" }`.
- The solid style is a smaller, better set: its banner (now the solid default) and a new solid HUD, an opaque card with the accent as a bar along the top, and the solid cheat sheet. Glass and pill notices show as the banner in the solid style.
- Dark-mode glass has depth: a deeper tint, more blur and the glass's own lit rim, so notices, the HUD, the meeting chip, the column map, the component panel and the cheat sheet stand off dark windows instead of turning flat grey. The light veil over dark glass is gone. Light mode is unchanged.
- The solid style is solid: its banner, meeting chip, column map and component panel are opaque (the window's buttons and toolbar no longer show through), and the chip and the map get the banner's outline and a soft shadow. A `tint` set by hand still makes them see-through.
- The pill is a one-line Liquid Glass capsule: the symbol in the accent (or the app's icon), a plain title, then text and detail in the muted color. The green outline and accent title are gone.
- The glass HUD's title is plain text, like the other glass looks; the accent stays on its symbol.
- The glass banner's symbol tile takes more of the accent on dark glass, and a short glass notice is centred instead of leaving a gap on the right.
- The command palette has four "Signpost Look" commands: Pill, Glass, Banner and HUD.

### Fixed

- The meeting chip is sized to its measured text.
- A notice or the meeting chip naming an app that has no icon (it isn't installed) shows the notice's symbol, or a camera on the chip, instead of a dashed square.

### Removed

- The chip look. A notice or `look` trigger that names it gets the default look, and the log says so; `signpost-notice --look chip` still runs.
- The solid style's own glass look (a frosted capsule with a glowing outline and the title in a badge), and its see-through pill and HUD.

## 0.5.0 (2026-12-05)

### Look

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
- The glass notice's second line (text and detail) is a size larger and in the text color, so it stays readable on light glass.
- The solid style's banner starts its title at the left, above the text, as the glass style's banner does; it was centred.

### New

- Bring it here: Hyper+G (or "Signpost: Bring Window Here" in the palette) brings the window that last opened out of sight next to the focused one. The "Opened on …" notice names the key. Switch: `bringHere`; key: `keys.bring`.
- Column map: on niri workspaces with two or more columns, a small bar at the bottom shows for a moment which column you're in when that changes. Switch: `columnMap`.
- Meeting mode: "Signpost: Meeting Mode" in the palette brings the call's window here, pauses Signpost's notices and shows a "Meeting" chip; run it again to send the window back. Switches: `meetingMode`, `meetingApps`; key: `keys.meeting` (none by default).
- The cheat sheet runs actions: click a row to run it, or type and press Return to run the first match (marked ↩). Click a workspace to switch to it. Rows OmniWM can't run from outside a key press (undo, marks, opening apps) stay plain text. A numbered row such as "Go to workspace 1–9" runs by Return when you type its key ("hyper 2"); a workspace whose name has a space can't be clicked, since OmniWM commands have no quoting. Switch: `sheetRunsActions`.
- Island components: the components listed under `island.components` in `shell.luau` show in a strip on the menu bar, split around the notch. Click one to open its expanded view. Nothing shows when the list is empty.

### Fixed

- The column map showed almost never: it waited for the island to hold keyboard focus, which it does only while the sheet is open. It now shows on the display with the focused workspace.
- Return in the cheat sheet could run a row it didn't mark (a "Next / previous" pair line), and ran the first row on the sheet for a query of only spaces or "+". Pair lines are now clickable (each key cap runs its own action) and marked when Return picks them; a query with nothing to search for runs nothing.
- Return prefers a workspace whose name is exactly what you typed over a row that only mentions it, and compares labels the way the sheet shows them (accents and case folded, "Palette: " dropped).
- Search folds Č Ć Š Ž Đ Ł and the rest of Latin Extended-A, and Greek and Cyrillic capitals, so "cet" finds "Čet". Workspaces with non-ASCII names can be clicked.
- With `hyper` set in setup(), the sheet listed Signpost's keys with settings.luau's Hyper, and a settings.luau `Hyper+…` binding could be taken for a clash. Each Hyper now means its own modifiers.
- `keys = { … }` takes one key only ("G", "/", "F5"); a chord such as "Shift+G" is logged and skipped, and a chord OmniWM refuses no longer stops init.luau.
- Meeting mode survives a config reload: the chip comes back, and ending the meeting still sends the call's window home.
- Key names, bundle ids, window titles and mode names are no longer bent by OmniWM's locale (it treats bytes of ⇧, ⌘ or "č" as letters or spaces), and a test now fails if a locale-sensitive pattern or case change comes back.
- After a reload, un-toggling a window you floated before it counts as your own toggle again (quiet with `noticeOwnToggles = false`), except for the very first window to change.
- Hyper+G keeps the window to bring when it's pressed while no workspace is focused, such as mid-switch.
- Clicking a component's chip again closes its panel; before, the panel closed and opened again.
- Notices without a `display` show on the focused display even when it has no workspace bar.
- A notice at the top of the display goes under the meeting chip instead of over it.
- Window notices stay clear of the Dock, stay on the display next to a narrow window (or move to the top of the display when the window is far too narrow), and rise from below at the bottom of a window.
- A notice or column map whose timer OmniShell refused is no longer left on screen, and a notice look that fails to build no longer leaves later notices unclickable.
- The README and `install.sh` no longer say to choose Reload Config: OmniWM reloads on its own when config files change.
- `install.sh` refuses to install into its own checkout, which would have deleted the files it installs from, and no longer takes a commented-out `root = "signpost"` in shell.luau for the real thing.
- An empty workspace display name no longer leaves a trailing " · " in notices.
- Two Signpost keys set to the same key (say `keys = { bring = "I" }`) were both bound. The first one keeps the key now, and the log names the one left without.
- A `settings.luau` hotkey that writes Hyper's modifiers in another order, or as `cmd`/`ctrl`/`alt`, now counts as a clash with Signpost's keys.
- "Nothing to bring" says why: the window is in a scratchpad, it has closed, or nothing opened elsewhere.
- The column map no longer flashes an old change when you close the sheet or come back to a display.
- `signpost-notice` wants options with their dashes: `text foo` is an error now, not `--text foo`.
- `install.sh` backs up a `signpost-notice` you changed, like the config folders. The first run after this update may back up an older copy once, since it has no checksum yet.
- The `mode` trigger takes just the mode's name; a display after it is still accepted and ignored.
- The widget's 850-line `init.luau` is split into modules that take OmniShell's globals as arguments (`root`, `noticelayer`, `overlays`, `sheetlayer`, `looks`, `context`), and `tests/root.test.luau` runs the whole widget against fakes. Notice looks no longer swap a module-wide constructor set while they build.
- Tests also type-check the sources (`luau-analyze`) and the `signpost-notice` command, and run on GitHub for every push and pull request.
- Each list of looks, styles, accents and modifier names now lives in one place per half, and tests check that the config half, the widget and `signpost-notice` still agree on them.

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
