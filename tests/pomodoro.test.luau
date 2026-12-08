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
local function ctx(): any
    return { instance = instance, state = {}, data = { seconds = now } }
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
check("idle: compact shows the full time", string.find(texts(pomodoro.views.compact(ctx())), "25:00", 1, true) ~= nil)
local view = pomodoro.views.expanded(ctx())
check("idle: label and time", texts(view) == "Focus · 1 of 4 | 25:00", texts(view))
check("idle: start, skip, reset", find(view, "toggle") and find(view, "skip") and find(view, "reset") and true or false)
check("idle: no timer", #omniwm.timers == 0)
check("idle: no alert", pomodoro.activity(ctx()).alert == nil)

-- Start: a timer to the deadline, saved.
find(view, "toggle").onClick(ctx())
check("start: running", instance.state.record.status == "running")
check("start: timer to the end", #omniwm.timers == 1 and omniwm.timers[1].seconds == 1500, omniwm.timers[1] and omniwm.timers[1].seconds)
check("start: saved", omniwm.stored.session and omniwm.stored.session.status == "running")
now += 61
check("running: time counts down", string.find(texts(pomodoro.views.compact(ctx())), "23:59", 1, true) ~= nil,
    texts(pomodoro.views.compact(ctx())))
view = pomodoro.views.expanded(ctx())
check("running: pause button", find(view, "toggle").help == "Pause")

-- Pause and resume: the old timer is cancelled, a new one set.
find(view, "toggle").onClick(ctx())
check("pause: timer cancelled", omniwm.timers[1].cancelled == true)
check("pause: saved", omniwm.stored.session.status == "paused")
now += 600
check("paused: time stays", string.find(texts(pomodoro.views.compact(ctx())), "23:59", 1, true) ~= nil)
find(pomodoro.views.expanded(ctx()), "toggle").onClick(ctx())
check("resume: new timer", #omniwm.timers == 2 and omniwm.timers[2].seconds == 1439, omniwm.timers[2] and omniwm.timers[2].seconds)

-- The timer fires: done, alert, the break button.
now += 1439
omniwm.fire()
check("end: done", instance.state.record.status == "done")
check("end: saved", omniwm.stored.session.status == "done")
local act = pomodoro.activity(ctx())
check("end: alert", act.alert ~= nil and act.alert.title == "Focus done" and act.alert.id == "1")
view = pomodoro.views.expanded(ctx())
check("end: says so", string.find(texts(view), "Focus done", 1, true) ~= nil and string.find(texts(view), "Start break", 1, true) ~= nil)
find(view, "next").onClick(ctx())
check("break: running", instance.state.record.phase == "short" and instance.state.record.status == "running")
check("break: 5 minutes", omniwm.timers[1].seconds == 300)
check("break: alert gone", pomodoro.activity(ctx()).alert == nil)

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
pomodoro.deinit(instance)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: pomodoro")
