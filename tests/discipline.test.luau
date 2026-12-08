-- Run: tests/run.sh (or: luau tests/discipline.test.luau)
local discipline = require("../shell/widgets/signpost-pomodoro/discipline")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

check("mode: default escalating", discipline.mode(nil) == "escalating" and discipline.mode("x") == "escalating")
check("level: escalating follows strikes", discipline.level(nil, "escalating") == 0 and discipline.level(2, "escalating") == 2)
check("level: capped", discipline.level(5, "escalating") == 3)
check("level: strict and off", discipline.level(0, "strict") == 3 and discipline.level(5, "off") == 0)
local a0, a1, a2, a3 = discipline.allows(0), discipline.allows(1), discipline.allows(2), discipline.allows(3)
check("level 0: all", a0.postpone5 and a0.postpone2 and a0.endEarly and a0.skip and a0.pause)
check("level 1: no +5", not a1.postpone5 and a1.postpone2 and a1.endEarly)
check("level 2: no postpone, no end early", not a2.postpone2 and not a2.endEarly and a2.skip and a2.pause)
check("level 3: no skip, no pause", not a3.skip and not a3.pause)
check("note: none without strikes", discipline.note(nil, 300) == nil)
check("note: owed", discipline.note(2, 150) == "2 breaks skipped · 3 min added to this one", discipline.note(2, 150))

if failures > 0 then error(failures .. " failure(s)") end
print("discipline: ok")
