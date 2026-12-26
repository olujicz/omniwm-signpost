# Changelog

Releases are the `vX.Y.Z` tags on GitHub. Changes on `main` collect under Unreleased until the next release.

## Unreleased

- Thin lines (the sheet's edge, its separators, the column map's edge) are exactly one pixel on every display. On displays that aren't Retina they were half a pixel, and the sheet and the map could sit between two pixels, so they looked faint or blurry. Needs OmniWM 0.9.7; older versions draw them as before.
- The cheat sheet no longer lists shortcuts that work only inside the command palette or Overview (`palette.*` and `overview.*` in `settings.luau`) as if they worked everywhere. They also no longer keep Signpost from binding its own key.
- The cheat sheet no longer sets layout properties that OmniWM ignores. OmniWM builds after 0.9.7 mark a widget that does with an orange badge. Nothing looks different.

## 0.6.0 (2026-12-25)

- Signpost is now the cheat sheet and the column map, and shows no notices. "Opened on …", Hyper+I (window state and why), the "Signpost Look" commands and the `notices` option are gone. The log says so if you still set the option.
- Hyper+G and "Signpost: Bring Window Here" are gone, with `bringHere`, `keys.bring` and `keys.windowState`.
- The `signpost-notice` command and the `show` trigger behind it are gone, so scripts can't post notices through Signpost anymore. The installer removes the command from `~/.local/bin`, backing it up first if you changed it.
- The `positions` option is gone. The column map sits at the bottom, above the Dock.
- `cheatSheet` is `true` or `false`. The switches `runsActions`, `followsMode`, `followsLayout`, `workspaces` and `floating` are gone, and what they turned off is always on. The log says so if you still pass a table.
- The glass sheet's corners have one clean edge: OmniWM draws the glass with round corners and the tint over it with smoother ones, so the glass and its bright rim showed past the tint at each corner as a second, blurry edge. The glass now sits a hairline inside the tint. The column map gets the same fix.
- The cheat sheet lists your mouse shortcuts from `gestures` in `settings.luau`: "Scroll columns" (modifier + wheel, on Navigate, dimmed outside niri), and "Move tiled window" and "Resize tiled window" (modifier + drag or right-drag, on Windows) when `mouseMoveModifier` or `mouseResizeModifier` is set. Hide them with `signpost.mouseMove`, `signpost.mouseResize` or `signpost.mouseScroll`.
- When nothing matches a search as typed, the cheat sheet matches loosely, as OmniWM's command palette does: a word's letters in order, skipping letters and words between them. `cntr` finds "Center column" and `flwin` finds "Float / tile window". Return runs the first loose match.
- The cheat sheet names OmniWM's new Center Focused Column shortcuts ("Centering: never", "always", "on overflow") on the Columns & sizing card, and runs them on click or Return. They come with OmniWM builds after 0.9.5.
- The cheat sheet looks calmer and lines up: each card's actions start in one column, single-character keys are square, rows span the card with ↩ at its edge, titles sit on a hairline, and dimmed keys are easier to read. In light mode, cards, keys and the search field are white instead of grey, and the ✦ uses a darker blue that reads. The sheet's corners match its cards and search field, its shadow is no longer cut off, and dark mode tints the backdrop less.
- The cheat sheet is easier to read over busy windows: the sheet keeps a minimum tint even with Clear glass, and the search field is darker in dark mode. Light-mode keys are light grey, so they stand out from the white cards. `[` and `]` show as keys instead of "Left Bracket" and "Right Bracket". Rows are a little tighter, so more of a long card fits, and the last card can scroll fully into view. Tools sub-headings are plain labels, with the full shortcut on each row below them. The Hyper and layout tags are plain labels rather than buttons, and the ✦ key is quieter. Window mode's sizing keys have their own "Window mode: sizing" card, so the sheet no longer cuts the Window mode card off. In Window mode both cards come first.
- The cheat sheet looks like a macOS menu: each row shows the action on the left and its shortcut on the right as plain symbols (⌘ ⇧ ✦ and the key) instead of key caps. On Glass, cards have no box, titles are bold grey section headers, and rows have a menu's rounded highlight. The search field matches the macOS search field, with a clear button that shows while you type instead of the Esc button. The glass is tinted more so the text reads over busy windows, and light-mode shortcuts are a darker grey. Thin separators set the sections apart, a family's rows are indented under its heading, and each workspace's apps start in one column. The sheet is at most 1320 points wide, so an action stays near its keys, and its corners are less round.
- In light mode the cheat sheet's section titles are darker, so they stand out more than the shortcuts. A lone comma or period key is spelled out ("Comma", "Period") so it doesn't look like a stray dot. "Always floating" has a sub-heading like the Tools families, and its icons are spread evenly across rows. Separators line up with the text, sections sit closer together, the glass is a little blurrier and more tinted in light mode, and in dark mode the shadow is deeper and the search field's edge is softer.

## 0.5.0 (2026-12-17)

- The notice for a window that switches between tiled and floating is gone, and so is the `notices.ownToggles` option (the log says so if you still set it). OmniWM can give floating windows their own border color instead: `borders.floatingColor` in `settings.luau`. Hyper+I still shows the focused window's state and why.
- The HUD look is gone, with "Signpost Look: HUD" and `positions.hud`. If you had picked it, notices take your style's default look. A script that sends `--look hud` (or `"look": "hud"`) gets an error and no notice: use `glass` or `banner`.
- Island components are gone: Signpost no longer shows the strip around the notch or turns components' alerts into notices. The `componentsOnHover` option is now unknown, and the log says so. Components listed under `island.components` in `shell.luau` no longer show while Signpost is the island root.
- The alert card is gone, with the `alert` trigger and `alert off`: Signpost no longer draws a large card in the middle of the display. Mullion now shows its own meeting card, so nothing sends Signpost an alert anymore. Escape on the cheat sheet just clears the search or closes it.
- "Opened on …" no longer shows for a window that an app rule sends to its workspace while OmniWM takes you there: Signpost looks again a second later and tells you only about a window that is still out of sight.
- The updater is gone: `signpost-update`, the daily update check, its notice and the cheat sheet's "is out" tag. To update, check out the newest release in your checkout and run `install.sh` (see the README). The installer removes the old `signpost-update` command (backing it up if you changed it) and its `.signpost-source` record. An `updateCheck` option is now unknown, and the log says so.
- `install.sh --uninstall` removes Signpost from your config folder: both halves and `signpost-notice`, with a copy you changed moved to `.backups/` first. It waits until `init.luau` no longer requires Signpost and `shell.luau` no longer uses it as the island root.
- The "Signpost needs a reinstall" notice is gone. When the config half and the widget come from different versions, the cheat sheet's "Reinstall" tag and the log still say so.
- The cheat sheet works with app rules for many apps: past about 70, the Spotlight query was too long for OmniWM and the sheet never got its data.
- Looking for installed apps takes a few hundredths of a second at reload instead of most of a second.
- A `style` option no longer stops the version check from reaching the widget when OmniWM refuses the style switch (automation off, Overview open).
- The installer ignores commented-out lines in `init.luau` and `shell.luau`.
- The `tint` and `followAppearance` options are gone. Signpost follows System Settings › Appearance › Liquid Glass for the tint, and your shell theme and macOS light and dark mode for its colors. `setup()` logs either option as unknown and says so.
- Upgrades from 0.3.0 and older are no longer cleaned up: the hints for options removed in 0.2.0 and 0.3.0 are gone, and so is the cleanup of meeting mode, the pause chip, the pill look and the 0.3.0 update bar widget. Coming from 0.3.0 or older, upgrade through 0.4.0 first.

## 0.4.0 (2026-12-14)

- An update notice, a reinstall notice or a component's alert no longer counts as shown when another notice replaces it at once: it waits while another notice is up, and comes back if one cut it short.
- Updating is simpler: run `signpost-update` in a terminal. The "Signpost: Update" palette command, the update in the background with its log and lock, the repair notice and the `signpost-update` bar widget are gone. The daily check, its notice and the cheat sheet's tag stay, and now say to run `signpost-update`. The installer removes the old bar widget (backing it up if you changed it): take `"signpost-update"` out of your bar in `shell/shell.luau`.
- The cheat sheet's switches moved into `cheatSheet = { … }`, as the notices' did: `runsActions`, `followsMode`, `followsLayout`, `workspaces` and `floating` replace `sheetRunsActions`, `sheetFollowsMode`, `sheetFollowsLayout`, `showWorkspaces` and `showFloating`. Signpost logs the new spelling for each old one it finds.
- The pill look is gone; the glass look covers it. A notice or "Signpost Look" that names `pill` gets the default look, and the palette no longer lists it.
- The 0.2.0 option names `noticeOwnToggles`, `noticeOpenedElsewhere` and `noticePosition` are gone. Use `notices = { ownToggles = …, openedElsewhere = … }` and `positions = { window = … }`; Signpost logs the new spelling for each old one it finds.
- `signpost-update` refuses a `.signpost-source` with no checkout on its first line, instead of updating from the repository the current folder is in.

## 0.3.0 (2026-12-14)

- Fewer options for notices and where they sit: `notices = { ownToggles = false, openedElsewhere = false }` replaces `noticeOwnToggles` and `noticeOpenedElsewhere`, and `positions = { window = "top" }` replaces `noticePosition`. The old names still work for now; Signpost logs the new spelling for each.

## 0.2.0 (2026-12-14)

- Meeting mode is gone, with its palette command, its chip and the `meetingMode`, `meetingApps`, `keys.meeting` and `positions.meetingChip` options. Signpost now sticks to notices and the cheat sheet. Remove those options from `setup{}`: Signpost logs them as unknown. Alerts stay, so Mullion's meeting alert with Join still works.
- An island component's alert is no longer lost when the focused display is hidden by a fullscreen app: it shows once the display can be seen. Two monitors of the same model no longer share one alert or update notice.
- Two updates started at the same moment can no longer both take over a lock left behind and install at once, and a lock left by a run that died no longer blocks updates for good when its process number is used again.
- The cheat sheet knows OmniWM's new align-column shortcuts (left, center, right), which replace Center column after OmniWM 0.9, and runs them when clicked. It also names the Community shortcut.
- Island components can stay hidden until you hover the notch: `setup{ componentsOnHover = true }`. The strip slides down while the pointer is there, resting on a component opens it, and both slide back up when you move away.
- An alert from any island component shows as a Signpost notice.
- Notices, alerts and the cheat sheet read better: the alert's button keeps its color under the pointer, and Dismiss sits on the right when it is the only button; symbols on solid cards are darker in light mode; long text no longer runs out of banners and HUDs; the glass banner no longer has extra room on the right; Shift shortcuts on the sheet are no longer greyed out, and its Esc key can be clicked.
- Closer to macOS 27's own look, measured from Apple's UI Kit: the glass banner is shaped like a notification (rounder corners, a bold title, a 32 pt icon); the sheet's search field and the tags beside it are capsules at the system search field's size, and the Hyper tag is neutral; notice shadows are lighter.
- Arrow-key rows on the cheat sheet run from the keyboard: "focus left" and Return focuses left, and "position 3" runs the third of a row on F1–F9.
- OmniShell's island toggle (`omniwmctl shell toggle signpost`, the island shortcut) opens and closes the cheat sheet. The sheet closes when another window or app takes focus, so it no longer comes back after a fullscreen Space.
- An alert for a display that went away is dropped, and a notice that replaces one under the pointer keeps its own time.
- Updates work from a checkout in a git worktree, and a stalled HTTPS connection gives up instead of hanging. A second update no longer wipes the running one's log, and a lock left by a run that died is taken over at once. A linked install says when its checkout has moved on.
- The update no longer offers to go back from a release you made but haven't pushed. If copying a command fails, the installed one stays.
- The update button no longer stays after you install: an update check answered for the version you had is dropped, and Signpost asks again a minute after loading.

## 0.1.0 (2026-12-08)

Versions restart here. Signpost went through nine versions in its first week (tagged 0.1.0 to 0.8.0, now removed); from now on a release comes when a set of changes is worth it, and pushes to `main` between releases never reach you.

Coming from one of those earlier versions: it won't tell you about this release, since it only looks for higher numbers. Update once by hand, by running "Signpost: Update" from the command palette, or in your checkout:

```sh
git pull && ./install.sh
```

### What Signpost does

- Window notices: tiled or floating, and why (an app rule, your own toggle, OmniWM's guess). Hyper+I shows the focused window's state.
- "Opened elsewhere": a new window on a workspace you can't see says where it went, and Hyper+G brings it here.
- The cheat sheet (Hyper+/): every shortcut in `settings.luau`, your workspaces and their apps. Type to filter, Return or a click runs a row.
- Column map, meeting mode, alerts, island components, glass or solid looks that follow your theme.
- `signpost-notice` and `omniwmctl shell trigger signpost …` for your own notices; `signpost-update` and a bar button for updates.

### Changed since 0.8.0

#### Updates
- Updates come from release tags, not from the tip of `main`. The update exports the release from your checkout without touching its branch or your edits in it. A linked install (`--link`) follows its checkout and isn't updated.
- An update that broke off is finished by running it again; before, it could say "up to date" for good. `install.sh` records a complete install last.
- Only one update runs at a time.
- The update and the daily check never prompt for an SSH passphrase or password, and a failed check backs off (1, 2, 4 … hours) instead of retrying every hour. A clock that was set ahead no longer stops the checks.
- The commands are found where you installed them (`SIGNPOST_BIN_DIR`), also by the update and the daily check.
- With `git config signpost.verifyTags true` in your checkout, the update refuses a release without a valid signature.

#### Install
- `install.sh` copies everything to a staging folder first, then writes each changed file in place, config half last. A copy that fails halfway leaves the installed one as it was. Before, it deleted and re-copied the folders: a reload in between failed, and OmniWM could stay on the old config, since it watches the files themselves.
- Finder's `.DS_Store` no longer counts as a change of yours (no more backups on every update), and a file you added, even an empty one, is now backed up instead of deleted.
- `signpost-notice` no longer needs `jq`.

#### Meeting mode
- A call in a browser tab: meeting mode takes the focused window, not an idle Zoom or Teams window open somewhere else. A call app's window that looks like a live call still wins.
- A call app that swaps windows (waiting room, then the meeting) keeps meeting mode on: the new call window is brought here. With no call window after 4 seconds, meeting mode ends.
- Right after a reload, a running meeting is picked up at once, so a toggle ends it instead of starting another, and notices stay paused.
- Ending a meeting whose workspace was removed meanwhile leaves the window where it is and says so.

#### Other fixes
- Hyper+G remembers the window to bring across a config reload, and skips a window that is minimized or whose app is hidden.
- The cheat sheet no longer drops apps that Spotlight's index missed: it also looks in the Applications folders.
- "Signpost: Update" can't start twice at once.
- Numbers in options must be finite: `math.huge` is refused like NaN.
- Opening a window reads less from OmniWM when it only needs windows and workspaces.

#### Notices, alerts and the cheat sheet
- A notice no longer disappears while the pointer is still on it.
- Window notices are measured at the width they really draw, so a long one isn't cut off at the display's edge.
- Light mode: text and symbols on the amber, green and other light accents are dark where white would be hard to read, and accent-colored titles use a darker shade.
- Escape dismisses an alert, also while the cheat sheet is open.
- The "is out" and "needs a reinstall" notices are shown by each display on itself. Before, a timer read another display's data, which OmniWM refuses, and logged an error every second until it gave up.
- Clicking a notice over the cheat sheet no longer closes the sheet too.
- Return runs the row marked for what you typed, even when you type fast.
- A notice that fails to draw is logged and taken down instead of breaking the island, and a bad payload can't make the sheet read without end.
