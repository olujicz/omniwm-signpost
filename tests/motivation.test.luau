-- Run: tests/run.sh (or: luau tests/motivation.test.luau)
local motivation = require("../shell/widgets/signpost-pomodoro/motivation")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

check("tone: firm kept", motivation.tone("firm") == "firm")
check("tone: unknown is gentle", motivation.tone("loud") == "gentle" and motivation.tone(nil) == "gentle")

for _, tone in motivation.TONES do
    for _, phase in { "short", "long" } do
        local list = motivation.lines(tone, phase)
        check(tone .. " " .. phase .. ": at least 6 lines", #list >= 6, #list)
        for _, line in list do
            check(tone .. " " .. phase .. ": short enough", utf8.len(line) <= 48, line)
        end
    end
end

local a = motivation.pick("gentle", "short", 1, 1000)
check("pick: stable within a minute", motivation.pick("gentle", "short", 1, 1000 + 15) == a)
check("pick: turns over after a minute", motivation.pick("gentle", "short", 1, 1000 + 60) ~= a)
check("pick: differs between breaks", motivation.pick("gentle", "short", 2, 1000) ~= a)
check("pick: firm uses firm lines", table.find(motivation.lines("firm", "long"), motivation.pick("firm", "long", 5, 7)) ~= nil)

if failures > 0 then error(failures .. " failure(s)") end
print("motivation: ok")
