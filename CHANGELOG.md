# Changelog

## Unreleased

- The cheat sheet runs actions: click a row to run it, or type and press Return to run the first match (marked ↩). Click a workspace to switch to it. Rows OmniWM can't run from outside a key press (undo, marks, opening apps) stay plain text. Switch: `sheetRunsActions`.
- Island components: the components listed under `island.components` in `shell.luau` show in a strip on the menu bar, split around the notch. Click one to open its expanded view. Nothing shows when the list is empty.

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
