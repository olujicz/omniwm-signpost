-- Run: tests/run.sh (or: luau tests/pomodoro.test.luau)
-- The Pomodoro component (shell/widgets/signpost-pomodoro/pomodoro.luau) with fake globals and a
-- fake clock: views, buttons, the timer that ends a phase, the store and the alert.
local fake = require("./fakeshell")
local makePomodoro = require("../shell/widgets/signpost-pomodoro/pomodoro")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local T = 2000000
local now = T
local omniwm, pomodoro, instance
local function fresh(stored: any?)
    omniwm = fake.omniwm()
    if stored then omniwm.stored = stored end
    pomodoro = makePomodoro({ ui = fake.ui, omniwm = omniwm, now = function() return now end })
    instance = { id = "pomodoro", options = { focus = 25, shortBreak = 5, longBreak = 15, rounds = 4 }, state = {} }
    pomodoro.init(instance)
end
local function ctx(fmt: any?): any
    return { instance = instance, state = {}, data = { seconds = now }, format = fmt }
end
local function find(tree: any, k: string): any
    return fake.find(tree, function(n) return n.key == k end)
end
local function texts(tree: any): string
    local out = {}
    fake.walk(tree, function(n) if n.kind == "text" then table.insert(out, n.text) end end)
    return table.concat(out, " | ")
end

fresh()
local idleCompact = pomodoro.views.compact(ctx())
check("idle: compact shows the full time", string.find(texts(idleCompact), "25:00", 1, true) ~= nil)
check("idle: compact uses static mark, not ring", find(idleCompact, "mark") ~= nil and find(idleCompact, "ring") == nil)
local view = pomodoro.views.expanded(ctx())
check("idle: label and time", find(view, "label").text == "Focus · 1 of 4" and find(view, "time").text == "25:00", texts(view))
check("idle: start, skip, reset", find(view, "toggle") and find(view, "skip") and find(view, "reset") and true or false)
check("idle: buttons use ui.stack for centering",
    find(view, "toggle").kind == "stack" and find(view, "skip").kind == "stack" and find(view, "reset").kind == "stack"
    and find(view, "add1").kind == "stack" and find(view, "phase-focus").kind == "stack")
check("idle: phase switcher and nudge buttons",
    find(view, "phase-focus") ~= nil and find(view, "phase-short") ~= nil and find(view, "phase-long") ~= nil
    and find(view, "add1") ~= nil and find(view, "add5") ~= nil)
check("idle: 4 round dots", find(view, "rounds") ~= nil and #find(view, "rounds") == 4)
check("idle: glowing dial", find(view, "dial") ~= nil and find(view, "track") ~= nil and find(view, "arc") ~= nil)
check("idle: no timer", #omniwm.timers == 0)
check("idle: no alert", pomodoro.activity(ctx()).alert == nil)

-- Start: a timer to the deadline, saved.
find(view, "toggle").onClick(ctx())
check("start: running", instance.state.record.status == "running")
check("start: timer to the end", #omniwm.timers == 1 and omniwm.timers[1].seconds == 1500, omniwm.timers[1] and omniwm.timers[1].seconds)
check("start: saved", omniwm.stored.session and omniwm.stored.session.status == "running")
now += 61
local runCompact = pomodoro.views.compact(ctx())
check("running: time counts down", string.find(texts(runCompact), "23:59", 1, true) ~= nil, texts(runCompact))
check("running: compact shows mini progress ring", find(runCompact, "ring") ~= nil and find(runCompact, "arc") ~= nil)
local fmt = { date = function(_ts: number, _tpl: string) return "17:42" end }
view = pomodoro.views.expanded(ctx(fmt))
check("running: pause button", find(view, "toggle").help == "Pause")
check("running: ends at time", find(view, "endsAt") ~= nil and find(view, "endsAt").text == "Ends at 17:42",
    find(view, "endsAt") and find(view, "endsAt").text)

-- Quick extend (+1m / +5m) while running reschedules the timer.
find(view, "add1").onClick(ctx())
check("add1 running: timer extended by 60s", omniwm.timers[#omniwm.timers].seconds == 1499,
    omniwm.timers[#omniwm.timers] and omniwm.timers[#omniwm.timers].seconds)
check("add1 running: old timer cancelled", omniwm.timers[1].cancelled == true)
find(pomodoro.views.expanded(ctx()), "add5").onClick(ctx())
check("add5 running: timer extended by 300s", omniwm.timers[#omniwm.timers].seconds == 1799,
    omniwm.timers[#omniwm.timers] and omniwm.timers[#omniwm.timers].seconds)

-- Pause and resume: the old timer is cancelled, a new one set.
find(pomodoro.views.expanded(ctx()), "toggle").onClick(ctx())
check("pause: timer cancelled", omniwm.timers[#omniwm.timers].cancelled == true)
check("pause: saved", omniwm.stored.session.status == "paused")
now += 600
local pauseCompact = pomodoro.views.compact(ctx())
check("paused: time stays", string.find(texts(pauseCompact), "29:59", 1, true) ~= nil, texts(pauseCompact))
check("paused: compact ring shows paused dot", find(pauseCompact, "ring") ~= nil and find(pauseCompact, "pausedDot") ~= nil)
local pauseView = pomodoro.views.expanded(ctx())
check("paused: shows paused status", find(pauseView, "status") ~= nil and find(pauseView, "status").text == "Paused")
find(pauseView, "toggle").onClick(ctx())
local activeTimer = omniwm.timers[#omniwm.timers]
check("resume: new timer", activeTimer.seconds == 1799, activeTimer and activeTimer.seconds)

-- The timer fires: done, alert, the break button.
now += 1799
omniwm.fire()
check("end: done", instance.state.record.status == "done")
check("end: saved", omniwm.stored.session.status == "done")
local act = pomodoro.activity(ctx())
check("end: alert", act.alert ~= nil and act.alert.title == "Focus done" and act.alert.id == "1")
local doneCompact = pomodoro.views.compact(ctx())
check("end: compact says Done", string.find(texts(doneCompact), "Done", 1, true) ~= nil, texts(doneCompact))
view = pomodoro.views.expanded(ctx())
check("end: says so", string.find(texts(view), "Focus done", 1, true) ~= nil and string.find(texts(view), "Start break", 1, true) ~= nil)
check("end: up next subline", find(view, "status") ~= nil and find(view, "status").text == "Up next: Short break")

-- Extending a done phase resumes it for +5m and clears the alert.
find(view, "add5").onClick(ctx())
check("end +5m: running again", instance.state.record.status == "running" and instance.state.record.phase == "focus")
check("end +5m: 5 min timer", omniwm.timers[#omniwm.timers].seconds == 300)
check("end +5m: alert cleared", pomodoro.activity(ctx()).alert == nil)
now += 300
omniwm.fire()
check("end +5m finished: round counted once", instance.state.record.round == 1, instance.state.record.round)

find(pomodoro.views.expanded(ctx()), "next").onClick(ctx())
check("break: running", instance.state.record.phase == "short" and instance.state.record.status == "running")
check("break: 5 minutes", omniwm.timers[#omniwm.timers].seconds == 300)
check("break: alert gone", pomodoro.activity(ctx()).alert == nil)

-- Phase switcher: clicking Long jumps directly to long break; clicking active phase is a no-op.
find(pomodoro.views.expanded(ctx()), "phase-short").onClick(ctx())
check("phase switcher: active phase no-op", instance.state.record.status == "running" and instance.state.record.phase == "short")
find(pomodoro.views.expanded(ctx()), "phase-long").onClick(ctx())
check("phase switcher: jumps to long idle", instance.state.record.phase == "long" and instance.state.record.status == "idle")
check("phase switcher: long break time", find(pomodoro.views.expanded(ctx()), "time").text == "15:00")
find(pomodoro.views.expanded(ctx()), "phase-short").onClick(ctx())
find(pomodoro.views.expanded(ctx()), "toggle").onClick(ctx())
check("break restarted for reload check", instance.state.record.phase == "short" and instance.state.record.status == "running")

-- A reload carries on: the running break comes back from the store, with its timer.
local stored = omniwm.stored
now += 100
fresh(stored)
check("reload: still running", instance.state.record.status == "running" and instance.state.record.phase == "short")
check("reload: timer for what is left", #omniwm.timers == 1 and omniwm.timers[1].seconds == 200, omniwm.timers[1] and omniwm.timers[1].seconds)
-- Away past its end (the Mac slept): done at load, alert while recent.
stored = omniwm.stored
now += 500
fresh(stored)
check("late load: done", instance.state.record.status == "done" and #omniwm.timers == 0)
check("late load: recent, alert", pomodoro.activity(ctx()).alert ~= nil)
now += 3600
fresh(omniwm.stored)
check("much later: no alert", pomodoro.activity(ctx()).alert == nil)

-- Skip and reset.
fresh()
find(pomodoro.views.expanded(ctx()), "skip").onClick(ctx())
check("skip: the break, idle", instance.state.record.phase == "short" and instance.state.record.status == "idle")
check("skip: break label", string.find(texts(pomodoro.views.expanded(ctx())), "Short break", 1, true) ~= nil)
find(pomodoro.views.expanded(ctx()), "reset").onClick(ctx())
check("reset: focus again", instance.state.record.phase == "focus" and instance.state.record.status == "idle")

-- No timer from OmniShell: logged; the view still shows done once the time is up.
fresh()
omniwm.refuseTimers = true
find(pomodoro.views.expanded(ctx()), "toggle").onClick(ctx())
check("no timer: logged", #omniwm.logs == 1)
now += 1500
check("no timer: view shows done", string.find(texts(pomodoro.views.expanded(ctx())), "Focus done", 1, true) ~= nil)

-- Options: the minutes come from the instance.
fresh()
instance.options = { focus = 50 }
check("options: focus length", string.find(texts(pomodoro.views.compact(ctx())), "50:00", 1, true) ~= nil)

-- Full-screen overlay view: focus done -> postpone (+2m) -> focus done -> start break -> active break -> break over -> skip.
fresh()
local function overlayCtx(fmtArg: any?): any
    return { instance = instance, state = {}, data = { seconds = now }, format = fmtArg, view = { name = "overlay", w = 1920, h = 1080 } }
end
find(pomodoro.views.expanded(ctx()), "toggle").onClick(ctx())
now += 1500
omniwm.fire()
local ovAct = pomodoro.activity(ctx())
check("overlay: activity asks for overlay when focus ends", ovAct.views ~= nil and ovAct.views[1] == "overlay")
local focusDoneOv = pomodoro.views.overlay(overlayCtx())
check("overlay focus done: borderless lock-screen column", focusDoneOv.key == "takeover-card" and find(focusDoneOv, "glass") == nil)
check("overlay focus done: title and actions",
    find(focusDoneOv, "takeover-title").text == "Time for a break"
    and find(focusDoneOv, "takeover-start") ~= nil
    and find(focusDoneOv, "takeover-postpone-2") ~= nil
    and find(focusDoneOv, "takeover-postpone-5") ~= nil
    and find(focusDoneOv, "takeover-skip") ~= nil)
-- Postpone +2m resumes focus and hides overlay.
find(focusDoneOv, "takeover-postpone-2").onClick(overlayCtx())
check("overlay postpone +2m: running focus 120s",
    instance.state.record.phase == "focus" and instance.state.record.status == "running"
    and omniwm.timers[#omniwm.timers].seconds == 120)
check("overlay postpone +2m: hides overlay", pomodoro.activity(ctx()).views == nil)
-- Finish postponed focus -> Start break -> active break overlay stays up.
now += 120
omniwm.fire()
find(pomodoro.views.overlay(overlayCtx()), "takeover-start").onClick(overlayCtx())
check("overlay start break: running short break", instance.state.record.phase == "short" and instance.state.record.status == "running")
check("overlay start break: overlay stays active", pomodoro.activity(ctx()).views ~= nil and pomodoro.activity(ctx()).views[1] == "overlay")
local breakOv = pomodoro.views.overlay(overlayCtx({ date = function() return "18:05" end }))
check("overlay active break: countdown ring and endsAt",
    find(breakOv, "takeover-dial") ~= nil and find(breakOv, "takeover-time").text == "5:00"
    and find(breakOv, "takeover-endsAt").text == "Ends at 18:05")
-- The +2m put the break off: one strike, so firm lines and a note on the break screen.
local motivation = require("../shell/widgets/signpost-pomodoro/motivation")
check("postpone: one strike", instance.state.record.strikes == 1, instance.state.record.strikes)
check("overlay active break: firm line after a strike",
    table.find(motivation.lines("firm", "short"), find(breakOv, "takeover-subtitle").text) ~= nil, find(breakOv, "takeover-subtitle").text)
check("overlay active break: strike note", find(breakOv, "takeover-strikes") ~= nil
    and find(breakOv, "takeover-strikes").text == "1 break skipped · keep this one to earn trust back",
    find(breakOv, "takeover-strikes") and find(breakOv, "takeover-strikes").text)
check("overlay active break: level 1 keeps Pause and End early",
    find(breakOv, "takeover-toggle") ~= nil and find(breakOv, "takeover-skip") ~= nil)
-- Break finishes -> Break over screen -> Not yet dismisses to idle focus.
now += 300
omniwm.fire()
local breakDoneOv = pomodoro.views.overlay(overlayCtx())
check("overlay break over: title and Start focus",
    find(breakDoneOv, "takeover-title").text == "Break over" and find(breakDoneOv, "takeover-start") ~= nil)
find(breakDoneOv, "takeover-skip").onClick(overlayCtx())
check("overlay Not yet: idle focus, overlay gone",
    instance.state.record.phase == "focus" and instance.state.record.status == "idle"
    and pomodoro.activity(ctx()).views == nil)
check("full break: strike taken off", instance.state.record.strikes == nil, instance.state.record.strikes)
check("break over Not yet: no strike", instance.state.record.strikes == nil)

-- Gentle lines with no strikes; the breakTone option picks firm ones.
local function runBreak()
    find(pomodoro.views.expanded(ctx()), "toggle").onClick(ctx())
    now += 1500
    omniwm.fire()
end
runBreak()
find(pomodoro.views.overlay(overlayCtx()), "takeover-start").onClick(overlayCtx())
check("no strikes: gentle line", table.find(motivation.lines("gentle", "short"),
    find(pomodoro.views.overlay(overlayCtx()), "takeover-subtitle").text) ~= nil)
instance.options.breakTone = "firm"
check("breakTone firm: firm line", table.find(motivation.lines("firm", "short"),
    find(pomodoro.views.overlay(overlayCtx()), "takeover-subtitle").text) ~= nil)
instance.options.breakTone = nil
-- End the break early: a strike, and the 5 minutes it had left are owed to the next break.
find(pomodoro.views.overlay(overlayCtx()), "takeover-skip").onClick(overlayCtx())
check("end early: strike and owed time", instance.state.record.strikes == 1 and instance.state.record.owed == 300,
    tostring(instance.state.record.strikes) .. " " .. tostring(instance.state.record.owed))
-- Skip the next one outright: level 2, the break that is due grows by what is owed.
runBreak()
local due = pomodoro.views.overlay(overlayCtx())
check("level 1: +5 gone, +2 kept", find(due, "takeover-postpone-5") == nil and find(due, "takeover-postpone-2") ~= nil)
check("level 1: owed time in the break", find(due, "takeover-start") ~= nil and find(due, "takeover-strikes").text == "1 break skipped · 5 min added to this one")
find(due, "takeover-skip").onClick(overlayCtx())
check("skip break: two strikes, owed capped at 10 min", instance.state.record.strikes == 2 and instance.state.record.owed == 600,
    tostring(instance.state.record.strikes) .. " " .. tostring(instance.state.record.owed))
runBreak()
due = pomodoro.views.overlay(overlayCtx())
check("level 2: no postpone at all", find(due, "takeover-postpone-row") == nil and find(due, "takeover-skip") ~= nil)
find(due, "takeover-skip").onClick(overlayCtx())
runBreak()
due = pomodoro.views.overlay(overlayCtx())
check("level 3: only Start break", find(due, "takeover-skip") == nil and find(due, "takeover-postpone-row") == nil
    and find(due, "takeover-start") ~= nil)
check("level 3: expanded has no skip for a due break", find(pomodoro.views.expanded(ctx()), "skip") == nil)
find(due, "takeover-start").onClick(overlayCtx())
local strictBreak = pomodoro.views.overlay(overlayCtx())
check("level 3 break: 15 min (5 + 10 owed), no Pause, no End early",
    find(strictBreak, "takeover-time").text == "15:00" and find(strictBreak, "takeover-toggle") == nil
    and find(strictBreak, "takeover-skip") == nil, find(strictBreak, "takeover-time").text)
check("level 3 break: owed time used up", instance.state.record.owed == nil)
-- Keeping it to the end takes one strike off.
now += 900
omniwm.fire()
check("kept break: one strike off", instance.state.record.strikes == 2, instance.state.record.strikes)
instance.options.discipline = "off"
find(pomodoro.views.overlay(overlayCtx()), "takeover-start").onClick(overlayCtx())
now += 1500
omniwm.fire()
check("discipline off: every button", find(pomodoro.views.overlay(overlayCtx()), "takeover-postpone-5") ~= nil)
instance.options.discipline = nil
find(pomodoro.views.expanded(ctx()), "reset").onClick(ctx())
check("start over keeps strikes", instance.state.record.strikes ~= nil and instance.state.record.status == "idle")

-- Back at the Mac: a fresh presence var starts focus when idle; an old or repeated one does not.
local function withVar(value: string): any
    local c = ctx()
    c.data.vars = { ["signpost.pomodoro.present"] = value }
    return c
end
pomodoro.activity(withVar(tostring(now - 600) .. ":900"))
check("presence: stale is ignored", instance.state.record.status == "idle")
pomodoro.activity(withVar(tostring(now) .. ":30"))
check("presence: idle focus starts", instance.state.record.phase == "focus" and instance.state.record.status == "running")
find(pomodoro.views.expanded(ctx()), "reset").onClick(ctx())
pomodoro.activity(withVar(tostring(now) .. ":30"))
check("presence: same one only once", instance.state.record.status == "idle")
-- A break due: a short absence leaves it waiting, one as long as the break counts as it.
runBreak()
now += 5
pomodoro.activity(withVar(tostring(now) .. ":60"))
check("presence: short absence keeps the due break", instance.state.record.phase == "focus" and instance.state.record.status == "done")
now += 1
local strikesBefore = instance.state.record.strikes
pomodoro.activity(withVar(tostring(now) .. ":900"))
check("presence: long absence was the break, focus runs, no strike",
    instance.state.record.phase == "focus" and instance.state.record.status == "running"
    and instance.state.record.strikes == strikesBefore)

-- Cadence: the chip switches classic 25/5 and deep work 50/10, kept in the store.
fresh()
local chip = find(pomodoro.views.expanded(ctx()), "cadence")
check("cadence: classic label", chip ~= nil and find(chip, "label").text == "25/5", chip and find(chip, "label").text)
chip.onClick(ctx())
local deepView = pomodoro.views.expanded(ctx())
check("cadence: deep 50 min focus", find(deepView, "time").text == "50:00" and find(find(deepView, "cadence"), "label").text == "50/10",
    find(deepView, "time").text)
check("cadence: saved", omniwm.store.get("cadence") == "deep")
fresh(omniwm.stored)
check("cadence: survives reload", find(pomodoro.views.expanded(ctx()), "time").text == "50:00")
find(pomodoro.views.expanded(ctx()), "cadence").onClick(ctx())
check("cadence: back to classic", find(pomodoro.views.expanded(ctx()), "time").text == "25:00")

pomodoro.deinit(instance)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: pomodoro")
