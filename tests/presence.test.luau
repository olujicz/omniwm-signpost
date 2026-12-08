-- Run: tests/run.sh (or: luau tests/presence.test.luau)
local presence = require("../config/signpost/presence")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local l, i = presence.parse("1 42\n")
check("parse: locked and idle", l == true and i == 42)
check("parse: junk", presence.parse("nope") == nil and presence.parse(nil) == nil)

local T = 1000
local s, back = presence.step({ away = false }, false, 3, T)
check("in use: nothing", not s.away and back == nil)
s, back = presence.step(s, true, 2, T + 10)
check("lock: away", s.away and s.since == T + 8 and back == nil)
s, back = presence.step(s, true, 70, T + 80)
check("still locked: no change", s.away and s.since == T + 8 and back == nil)
s, back = presence.step(s, false, 120, T + 130)
check("unlocked, no input yet: still away", s.away and back == nil)
s, back = presence.step(s, false, 2, T + 140)
check("back: event with time away", not s.away and back ~= nil and back.at == T + 140 and back.away == 130, back and back.away)
s, back = presence.step(s, false, 400, T + 600)
check("idle 5 min: away from the last input", s.away and s.since == T + 200)
s, back = presence.step(s, false, 1, T + 900)
check("back from idle", back ~= nil and back.away == 699, back and back.away)
s = presence.asleep(s, T + 1000)
s, back = presence.step(s, false, 0, T + 4600)
check("back after sleep", back ~= nil and back.away == 3600, back and back.away)

-- start(): probes on a timer, sets the shell var once on return.
local dispatched, timers, ons = {}, {}, {}
local out = "0 1"
local wm = {
    launch = function(_argv, fn) fn({ status = "exited", code = 0, stdout = out }) end,
    timer = function(_o, fn) table.insert(timers, fn) end,
    on = function(name, fn) ons[name] = fn end,
    dispatch = function(...) table.insert(dispatched, { ... }) end,
    log = function() end,
}
local now = T
presence.start(wm, function() return now end)
timers[1]()
check("start: present at start sends nothing", #dispatched == 0)
ons["system.sleep"]()
now += 1800
ons["system.wake"]()
check("start: wake probes and sends", #dispatched == 1 and dispatched[1][3] == presence.VAR
    and dispatched[1][4] == string.format("%d:%d", now, 1799), dispatched[1] and dispatched[1][4])

if failures > 0 then error(failures .. " failure(s)") end
print("presence: ok")
