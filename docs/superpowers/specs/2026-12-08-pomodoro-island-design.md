# Pomodoro island: design

Status: decided without Zoran (he was away and asked for no approval gates). Open to change.

## Intent

A Pomodoro timer that stays out of sight. The pointer on the notch slides a black island down
with the time and the controls; the pointer leaving slides it back up. Nothing shows the rest of
the time, so the notch looks untouched. A finished session says so with a Signpost notice.

## Goals

- Hide-until-hover works for every island component, not only Pomodoro (one Signpost setting).
- Pomodoro is an ordinary island component package, so it also works under OmniWM's own lake
  island, and its state survives reloads.
- A finished focus or break session shows one Signpost notice, even while the island is hidden.

## Non-goals

- No slim edge or progress line while running (option 2 in the handoff; Zoran's pick was not
  available, the handoff recommended option 1, and the brief said go with it).
- No sounds, statistics or history. No auto-start of the next phase.
- No new OmniShell features: only what build 1e6894dba already offers.

## Anti-goals

- The hidden island must not get in the way: no visible pixel and no stolen clicks outside a
  notch-sized strip at the top middle of the display.
- The default (setting off) must look and behave exactly as before.

## Approaches considered

1. **Signpost setting + separate component package (picked).** `setup{ componentsOnHover = true }`
   publishes `signpost.components = hover`; the widget draws only an invisible hover zone until
   the pointer reaches it. Pomodoro is `shell/widgets/signpost-pomodoro/`. Generic, small change
   to `overlays.luau`, testable with the fake shell.
2. Pomodoro drawn inside Signpost itself. Fewer moving parts, but not reusable, not usable from
   lake, and it grows the widget the MacBook's uncommitted work also touches.
3. Per-component option (`hover = true` on each instance in shell.luau). OmniShell validates
   instance options against each package's own schema, so Signpost can't add a key to other
   people's packages. Ruled out.

## Design

### Hide until hover (Signpost)

- Option `componentsOnHover` (boolean, default false) in `setup{}`; config half sets shell var
  `signpost.components` to `hover`, or unsets it.
- In hover mode, while hidden, the components layer is one hover zone: over the notch
  (`notch.x`, `notch.w`, menu-bar height), or 200 pt wide in the top middle on a display without
  one. Its fill is `#00000001` so it is hit-testable but invisible.
- Pointer on the zone for 0.1 s: the strip appears, sliding down from the top edge. Hovering a
  chip that has an expanded view opens its panel (a click still toggles it too).
- The zone, both strip halves and the panel each report hover; the island stays revealed while
  any of them has the pointer. All of them left for 0.35 s (hover grace): strip and panel slide
  back up.

### Component alerts become notices (Signpost)

- On render, Signpost reads `omniwm.components.activity(id)` for each shown component. An
  `alert` table with a string `id` becomes one notice: title `alert.title` or the component's
  title, text `alert.text`, symbol `alert.symbol`.
- Only on the main display's island, a moment after render (as the update notice does), once
  per component and alert id; the last id is kept in the store so a reload doesn't repeat it.
- Works with lake's timer alerts too (`{ id, seconds }`), titled by the component.

### Pomodoro component (`signpost-pomodoro`)

- Options: `focus` 25, `shortBreak` 5, `longBreak` 15 (minutes), `rounds` 4 (focus sessions
  before a long break).
- Record kept in the instance store: phase (`focus`, `short`, `long`), status (`idle`,
  `running`, `paused`, `done`), deadline or remaining seconds, length, round, serial.
- A timer (`omniwm.after`) marks a running phase done at its deadline; on load a deadline
  already past becomes done, without an alert if it ended over 10 minutes ago.
- Compact view: a tomato-red (focus) or green (break) symbol and `mm:ss`, on black.
- Expanded view: phase and round ("Focus · 2 of 4"), the large time, and buttons: start/pause/
  resume, skip to the next phase, reset. When done: "Focus done" with a "Start break" button
  (or "Break over" / "Start focus").
- Activity: priority by status; `alert` while done (id from serial), with title and text.

## Calls made without Zoran

- Fully hidden (option 1); hover-to-open the panel in hover mode; 0.1 s dwell, 0.35 s grace.
- Package name `signpost-pomodoro`, installed by `install.sh` with the rest.
- No auto-start of the next phase: the notice tells you, one hover and click starts it.
- Not live-tested on a notched display (this Mac mini has none).
