--!nonstrict
-- Pomodoro (see component.manifest.luau). The views, timer and store are in pomodoro.luau, which
-- takes OmniShell's globals so tests can hand it fakes (tests/pomodoro.test.luau).
-- "@self": OmniShell resolves "./" in component.luau against widgets/, not this folder.
return require("@self/pomodoro")({ ui = ui, omniwm = omniwm })
