-- Run: tests/run.sh (or: luau tests/mode.test.luau)
-- Which sheet card a keyboard mode puts first.
local mode = require("../shell/widgets/signpost/mode")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

-- The sheet puts the card for the active mode first.
check("focus: window mode", mode.focusGroup("window", true) == "Window mode")
check("focus: off when not following", mode.focusGroup("window", false) == nil)
check("focus: normal", mode.focusGroup("normal", true) == nil)
check("focus: paused", mode.focusGroup("paused", true) == nil)

if failures > 0 then
    error(failures .. " failure(s)")
end
print("ok: mode")
