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

if failures > 0 then
    error(failures .. " failure(s) in pomodoro-session")
end
print("ok: pomodoro-session")
