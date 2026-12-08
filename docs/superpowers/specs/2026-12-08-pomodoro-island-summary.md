# Pomodoro island: what was built (for Zoran)

Branch `pomodoro-island` (not pushed, main untouched). Design: `2026-12-08-pomodoro-island-design.md`.
All tests pass (`tests/run.sh`, 36 files, new ones included).

## What you get

- **Hide until hover, for any island component.** `setup{ componentsOnHover = true }` in
  init.luau. The strip is gone and the notch looks untouched; the pointer on the notch (top
  middle of the menu bar without one) slides it down, resting on a component opens its panel,
  leaving slides everything back up. Off by default: nothing changes unless you turn it on.
- **Pomodoro component** `signpost-pomodoro`, installed by `install.sh` next to the widget.
  Add `{ id = "pomodoro", widget = "signpost-pomodoro" }` under `island.components` in
  shell.luau. Strip: time left. Panel: phase and round, big time, start/pause, skip, start over.
  Options: `focus` 25, `shortBreak` 5, `longBreak` 15, `rounds` 4. Survives reloads and restarts.
- **Component alerts become Signpost notices**, for any component (also lake's timer). A
  finished focus or break shows one notice on the focused display, even while hidden; a reload
  doesn't repeat it.

## Calls I made (change any of them)

- Fully hidden, as you leaned towards (no slim edge while running).
- In hover mode the notch opens the strip and the first component's panel together; hovering
  another chip switches panels (click still works). Dwell 0.1 s, grace 0.35 s.
- No auto-start: when a phase ends, the notice tells you and the panel offers "Start break".
- A focus session you skip doesn't count towards the long break.
- A phase that ended over 10 minutes ago (Mac asleep) ends quietly, without a notice.
- The hover zone is a nearly clear box (`#00000001`) so it takes the pointer; on a display
  without a notch it covers 200 pt in the top middle of the menu bar and takes clicks there.
- Package named `signpost-pomodoro` so it can't clash with a user's own `pomodoro`.

## Not verified / left to do

- **Seen live on the Mac mini** (no notch), after three fixes found there: component.luau must
  `require("@self/…")`; a box moved by its own `dx` isn't drawn; the strip drawn over the zone
  ended its hover under a still pointer, so the zone now sits on top and Signpost keeps its own
  grace timer. Hover reveals strip and panel, a still pointer keeps them, leaving hides them.
- Without a notch, the zone covers the middle 200 pt of the strip, so chips under it can't be
  clicked; with one component that doesn't matter (its panel opens on hover).
- Not tried on a notched MacBook display at all.
- If the island is hidden (fullscreen app) on every display when a phase ends, that alert is
  dropped rather than shown later.
- No sound, no stats, strings not localized (Signpost's other strings aren't either).
- Expect conflicts with the MacBook's uncommitted work in `root.luau` (one added line and two
  requires) and possibly `overlays.luau`.
- Side note: the live log said "config 0.8.0 and widget 0.1.0 differ"; both installed copies
  are 0.1.0, so it's a stale `signpost.configVersion` shell var from an older load, not this work.

## Commits

- Design and plan
- `componentsOnHover` option (config half)
- Hide components until hover (overlays.luau, components.luau)
- Component alerts as notices (componentalerts.luau, root.luau)
- Pomodoro package (shell/widgets/signpost-pomodoro/), install.sh and checks
- Docs and changelog
