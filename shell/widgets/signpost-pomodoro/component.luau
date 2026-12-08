--!nonstrict
-- Pomodoro (see component.manifest.luau). The views, timer and store are in pomodoro.luau, which
-- takes OmniShell's globals so tests can hand it fakes (tests/pomodoro.test.luau).
return require("./pomodoro")({ ui = ui, omniwm = omniwm })
