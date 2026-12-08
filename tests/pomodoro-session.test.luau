-- Run: tests/run.sh (or: luau tests/pomodoro-session.test.luau)
local session = require("../shell/widgets/signpost-pomodoro/session")

local failures = 0
local function eq(name: string, got: any, want: any)
    if got ~= want then
        failures += 1
        print("FAIL " .. name .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end

-- Options: whole numbers in range, else the defaults.
local o = session.options(nil)
eq("defaults focus", o.focus, 25)
eq("defaults rounds", o.rounds, 4)
o = session.options({ focus = 50, shortBreak = 0, longBreak = 2.5, rounds = "4" })
eq("options: good kept", o.focus, 50)
eq("options: out of range", o.shortBreak, 5)
eq("options: not whole", o.longBreak, 15)
eq("options: wrong type", o.rounds, 4)
o = session.options({ rounds = 2 })

local T = 1000000
local r = session.new(o)
eq("new: idle focus", r.status .. " " .. r.phase, "idle focus")
eq("idle: full length", session.remaining(r, o, T), 1500)
eq("format: idle", session.format(session.remaining(r, o, T)), "25:00")
eq("format: rounds up", session.format(244.2), "4:05")
eq("format: zero", session.format(-3), "0:00")
eq("label: idle focus", session.label(r, o), "Focus · 1 of 2")

-- Start, pause, resume.
local s = session.toggle(r, o, T)
eq("start: running", s.status, "running")
eq("start: deadline", s.deadline, T + 1500)
eq("start: serial", s.serial, 1)
eq("start: record given unchanged", r.status, "idle")
eq("running: left", session.remaining(s, o, T + 100), 1400)
local p = session.toggle(s, o, T + 100)
eq("pause: paused", p.status, "paused")
eq("pause: left kept", session.remaining(p, o, T + 5000), 1400)
local q = session.toggle(p, o, T + 5000)
eq("resume: deadline moved", q.deadline, T + 6400)
eq("toggle running again pauses", session.toggle(q, o, T + 5001).status, "paused")

-- Time up: done, counted, alert once named by serial.
eq("tick: not yet", session.tick(q, T + 6399), q)
local d = session.tick(q, T + 6400)
eq("tick: done", d.status, "done")
eq("tick: ended at deadline", d.endedAt, T + 6400)
eq("tick: round counted", d.round, 1)
eq("done: nothing left", session.remaining(d, o, T + 7000), 0)
eq("done: label", session.label(d, o), "Focus done")
eq("done: next label", session.nextLabel(d, o), "Start break")
local a = session.activity(d, o, T + 6401)
eq("activity: alert id", a.alert and a.alert.id, "1")
eq("activity: alert title", a.alert and a.alert.title, "Focus done")
eq("activity: priority", a.priority, 80)
eq("activity: stale, no alert", session.activity(d, o, T + 6400 + session.STALE).alert, nil)
eq("activity: running, no alert", session.activity(q, o, T).alert, nil)
eq("pause after time up: done", session.pause(q, T + 7000).status, "done")

-- Start after done: the break.
local b = session.start(d, o, T + 7000)
eq("break: phase", b.phase, "short")
eq("break: running", b.status, "running")
eq("break: 5 minutes", b.deadline, T + 7300)
eq("break: serial", b.serial, 2)
eq("break: label", session.label(b, o), "Short break")
local bd = session.tick(b, T + 7300)
eq("break done: not counted", bd.round, 1)
eq("break done: label", session.label(bd, o), "Break over")
eq("break done: alert title", session.activity(bd, o, T + 7300).alert.title, "Break over")
-- Second focus, then the long break (rounds = 2), then focus from round 0.
local f2 = session.tick(session.start(bd, o, T + 8000), T + 9500)
eq("focus 2: label", session.label(session.start(bd, o, T + 8000), o), "Focus · 2 of 2")
eq("focus 2: round", f2.round, 2)
eq("after 2: long break next", session.nextLabel(f2, o), "Start long break")
local lb = session.start(f2, o, T + 9600)
eq("long: phase", lb.phase, "long")
eq("long: 15 minutes", lb.deadline, T + 9600 + 900)
local back = session.advance(session.tick(lb, T + 20000), o)
eq("after long: focus", back.phase, "focus")
eq("after long: round reset", back.round, 0)

-- Skip: to the next phase, idle; a skipped focus doesn't count.
local sk = session.advance(s, o)
eq("skip focus: short break", sk.phase, "short")
eq("skip focus: idle", sk.status, "idle")
eq("skip focus: not counted", sk.round, 0)
eq("skip break: focus", session.advance(sk, o).phase, "focus")
eq("reset: idle focus, serial kept", session.reset(b, o).phase .. session.reset(b, o).status .. session.reset(b, o).serial, "focusidle2")

-- Load: what was saved, checked.
eq("load: junk", session.load("x", o).status, "idle")
eq("load: bad phase", session.load({ phase = "nap", length = 60, round = 0, serial = 0 }, o).status, "idle")
local l = session.load({ phase = "focus", status = "running", length = 1500, deadline = T + 10, round = 1, serial = 5 }, o)
eq("load: running", l.status, "running")
eq("load: running deadline", l.deadline, T + 10)
eq("load: paused", session.load({ phase = "short", status = "paused", length = 300, remaining = 120, round = 1, serial = 5 }, o).remaining, 120)
eq("load: paused with too much left", session.load({ phase = "short", status = "paused", length = 300, remaining = 900, round = 1, serial = 5 }, o).status, "idle")
eq("load: done", session.load({ phase = "focus", status = "done", length = 1500, endedAt = T, round = 1, serial = 5 }, o).endedAt, T)
local idle = session.load({ phase = "focus", status = "idle", length = 60, round = 0, serial = 3 }, session.options({ focus = 50 }))
eq("load: idle takes the current length", idle.length, 3000)
local idleExtra = session.load({ phase = "focus", status = "idle", length = 1800, extra = 300, round = 0, serial = 3 }, o)
eq("load: idle keeps valid extra", idleExtra.extra, 300)
eq("load: idle remaining includes extra", session.remaining(idleExtra, o, T), 1800)

-- Phase switcher: jumps directly to another phase, no-op on the already-active phase.
local toLong = session.setPhase(s, "long", o)
eq("setPhase: jumps to long idle", toLong.phase .. " " .. toLong.status, "long idle")
eq("setPhase: keeps round and serial", toLong.round .. " " .. toLong.serial, "0 1")
eq("setPhase: active phase is a no-op while running", session.setPhase(s, "focus", o), s)

-- Extend (+1m / +5m): idle, running, paused, done, capped at MAX_SECONDS.
local extIdle = session.extend(r, 300, o, T)
eq("extend idle: remaining", session.remaining(extIdle, o, T), 1800)
eq("extend idle: follows option change too", session.remaining(extIdle, session.options({ focus = 30 }), T), 2100)
local extStarted = session.start(extIdle, o, T)
eq("extend idle -> start: uses extended length", extStarted.length, 1800)
eq("extend idle -> start: clears extra", extStarted.extra, nil)

local extRun = session.extend(s, 60, o, T + 100)
eq("extend running: deadline moved", extRun.deadline, T + 1560)
eq("extend running: length grew", extRun.length, 1560)
eq("extend running: remaining", session.remaining(extRun, o, T + 100), 1460)

local extPause = session.extend(p, 300, o, T + 500)
eq("extend paused: remaining", extPause.remaining, 1700)
eq("extend paused: length", extPause.length, 1800)

local extDone = session.extend(d, 300, o, T + 6410)
eq("extend done: running again", extDone.status, "running")
eq("extend done: deadline from now", extDone.deadline, T + 6710)
eq("extend done: undoes focus round", extDone.round, 0)
eq("extend done: bumps serial for new alert", extDone.serial, d.serial + 1)
eq("extend done -> finish: round counted once", session.tick(extDone, T + 6710).round, 1)

local capped = session.extend(r, 999999, o, T)
eq("extend: capped at MAX_SECONDS", session.remaining(capped, o, T), session.MAX_SECONDS)

-- Fraction: 1 idle, drains while running, holds paused, 0 done.
eq("fraction: idle", session.fraction(r, o, T), 1)
eq("fraction: halfway running", session.fraction(s, o, T + 750), 0.5)
eq("fraction: done", session.fraction(d, o, T + 7000), 0)

-- Dots: progress through the cycle toward a long break.
local d0 = session.dots(r, o)
eq("dots: focus 1 idle", d0.done .. "/" .. d0.total .. ":" .. tostring(d0.active), "0/2:1")
local d1 = session.dots(d, o)
eq("dots: focus 1 done", d1.done .. "/" .. d1.total .. ":" .. tostring(d1.active), "1/2:nil")
local db = session.dots(b, o)
eq("dots: short break", db.done .. "/" .. db.total .. ":" .. tostring(db.active), "1/2:nil")
local df2 = session.dots(f2, o)
eq("dots: final focus done fills all", df2.done .. "/" .. df2.total .. ":" .. tostring(df2.active), "2/2:nil")
local dlb = session.dots(lb, o)
eq("dots: long break fills all", dlb.done .. "/" .. dlb.total .. ":" .. tostring(dlb.active), "2/2:nil")

-- Full-screen overlay signaling & skipToFocus.
eq("overlay: idle focus hidden", session.showsOverlay(r, T), false)
eq("overlay: running focus hidden", session.showsOverlay(s, T), false)
eq("overlay: focus done shows", session.showsOverlay(d, T + 6401), true)
eq("overlay: stale focus done hidden", session.showsOverlay(d, T + 6400 + session.STALE), false)
eq("overlay: running short break shows", session.showsOverlay(b, T + 7010), true)
eq("overlay: paused short break shows", session.showsOverlay(session.pause(b, T + 7050), T + 7100), true)
eq("overlay: break done shows", session.showsOverlay(bd, T + 7301), true)
eq("overlay: activity requests overlay view", a.views and a.views[1], "overlay")
local skippedFromFocusDone = session.skipToFocus(d, o)
eq("skipToFocus: from focus done -> idle focus", skippedFromFocusDone.phase .. " " .. skippedFromFocusDone.status, "focus idle")
local skippedFromLongDone = session.skipToFocus(f2, o)
eq("skipToFocus: from final focus done -> idle focus round 0", skippedFromLongDone.phase .. " " .. skippedFromLongDone.round, "focus 0")
local skippedFromBreak = session.skipToFocus(b, o)
eq("skipToFocus: from running break -> idle focus", skippedFromBreak.phase .. " " .. skippedFromBreak.status, "focus idle")

-- Strikes and owed break time (session.judge), kept through load and reset.
do
    local so = session.options(nil)
    local t = 5000000
    local f = session.tick(session.start(session.new(so), so, t), t + 1500) -- focus done, break due
    local skipped = session.judge(f, session.skipToFocus(f, so), so, t + 1500)
    eq("judge: skip due break strikes", skipped.strikes, 1)
    eq("judge: skip due break owes it", skipped.owed, 300)
    local put = session.judge(f, session.extend(f, 120, so, t + 1500), so, t + 1500)
    eq("judge: postpone strikes", put.strikes, 1)
    eq("judge: postpone owes nothing", put.owed, nil)
    local b = session.start(session.advance(skipped, so), so, t + 2000)
    eq("start: owed in the break", b.length, 600)
    eq("start: owed used up", b.owed, nil)
    local early = session.judge(b, session.skipToFocus(b, so), so, t + 2100)
    eq("judge: end early owes what is left", early.owed, 500)
    eq("judge: end early strikes again", early.strikes, 2)
    local fine = session.judge(f, session.advance(f, so), so, t + 1500)
    eq("judge: going to the break is fine", fine.strikes, nil)
    eq("load: keeps strikes and owed", session.load(early, so).strikes .. " " .. session.load(early, so).owed, "2 500")
    eq("reset: keeps strikes", session.reset(early, so).strikes, 2)
    local kept = session.tick(b, t + 2600)
    eq("tick: a kept break takes a strike off", kept.strikes, nil)
end

if failures > 0 then
    error(failures .. " failure(s) in pomodoro-session")
end
print("ok: pomodoro-session")
