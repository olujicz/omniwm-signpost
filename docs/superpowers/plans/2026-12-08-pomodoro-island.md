# Pomodoro island: plan

Spec: docs/superpowers/specs/2026-12-08-pomodoro-island-design.md. Branch `pomodoro-island`.

1. Config half: `componentsOnHover` in options.luau (+ tests/options), publish the shell var in
   core.luau (+ tests/setup), document in setup.luau and docs/configuration.md.
2. Widget: `components.reveal` helpers (hover set, hover zone geometry) in components.luau
   (+ tests/components); hover mode in overlays.components (+ tests/root).
3. Widget: component alerts to notices (`componentalerts.luau`, root.luau, fake
   `omniwm.components`) with tests.
4. Pomodoro: `session.luau` (pure, tests/pomodoro-session), `pomodoro.luau` (views, timer,
   store; tests/pomodoro), `component.luau`, manifest.
5. install.sh, analyze and locale tests cover the package; install test checks it.
6. CHANGELOG, README/configuration docs; full `tests/run.sh`; live check if safe; summary doc.
