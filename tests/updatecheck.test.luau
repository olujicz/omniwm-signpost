-- Run: tests/run.sh (or: luau tests/updatecheck.test.luau)
-- The config side's update check (config/signpost/updatecheck.luau) with a fake omniwm.
local updatecheck = require("../config/signpost/updatecheck")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function parsed(s: string?): string
    local ok, v = updatecheck.parse(s)
    return tostring(ok) .. " " .. tostring(v)
end
check("parse: due", parsed("Signpost 0.7.0 is out (you have 0.6.0)\n") == "true 0.7.0", parsed("Signpost 0.7.0 is out (you have 0.6.0)\n"))
check("parse: up to date", parsed("Signpost 0.6.0 is up to date\n") == "true nil")
check("parse: linked", parsed("Signpost 0.6.0 is up to date (linked to /x)\n") == "true nil")
check("parse: other", parsed("signpost-update: no upstream") == "false nil" and parsed(nil) == "false nil")
check("argv: the recorded bin folder first", string.find(updatecheck.ARGV[3], ".signpost-source", 1, true) ~= nil
    and string.find(updatecheck.ARGV[3], "--check", 1, true) ~= nil)
check("newer", updatecheck.newer("0.10.0", "0.9.9") and not updatecheck.newer("0.6.0", "0.6.0")
    and not updatecheck.newer(nil, "0.6.0"))

local clock = 1000000
local calls, timers, launches, stored, logs
local function fresh(saved: any?)
    calls, timers, launches, logs = {}, {}, {}, {}
    stored = saved or {}
    local wm = {
        dispatch = function(...) table.insert(calls, table.concat({ ... }, " ")) end,
        timer = function(opts, fn) table.insert(timers, { opts = opts, fn = fn }) end,
        launch = function(argv, fn) table.insert(launches, { argv = argv, fn = fn }) end,
        log = function(text) table.insert(logs, text) end,
        store = { get = function(k) return stored[k] end, set = function(k, v) stored[k] = v end },
    }
    updatecheck.start(wm, "0.6.0", function() return clock end)
end
local function fire(kind: string)
    for _, t in timers do
        if (kind == "start" and t.opts.afterSeconds == updatecheck.STARTUP)
            or (kind == "saved" and t.opts.afterSeconds == 1)
            or (kind == "hourly" and t.opts.everySeconds) then
            t.fn()
        end
    end
end
local function last(): string? return calls[#calls] end
local function has(call: string): boolean
    for _, c in calls do if c == call then return true end end
    return false
end

-- First run: nothing saved, nothing published; a check a minute later.
fresh()
fire("saved")
check("start: var cleared", last() == "shell unset signpost.updateAvailable", last())
check("start: no check at once", #launches == 0)
fire("start")
check("start: one check", #launches == 1 and string.find(launches[1].argv[3], "--check", 1, true) ~= nil)
fire("hourly")
check("start: no second while running", #launches == 1, #launches)
launches[1].fn({ status = "exited", code = 0, stdout = "Signpost 0.7.0 is out (you have 0.6.0)\n", stderr = "" })
check("newer: published", last() == "shell set signpost.updateAvailable 0.7.0", last())
check("newer: kept", stored["signpost.updateCheck"].latest == "0.7.0" and stored["signpost.updateCheck"].at == clock)
fire("hourly")
check("hourly: not again within a day", #launches == 1, #launches)
clock += updatecheck.DAY
fire("hourly")
check("daily: again", #launches == 2, #launches)
launches[2].fn({ status = "exited", code = 0, stdout = "Signpost 0.7.0 is out (you have 0.6.0)\n", stderr = "" })

-- A reload publishes the saved answer without asking.
fresh(stored)
fire("saved")
check("reload: published from the store", last() == "shell set signpost.updateAvailable 0.7.0", last())
fire("start")
check("reload: no check within the day", #launches == 0)

-- After the update this half is 0.7.0: the answer saved for 0.6.0 is stale, so nothing shows.
calls, timers = {}, {}
updatecheck.start({
    dispatch = function(...) table.insert(calls, table.concat({ ... }, " ")) end,
    timer = function(opts, fn) table.insert(timers, { opts = opts, fn = fn }) end,
    launch = function() end, log = function() end,
    store = { get = function(k) return stored[k] end, set = function() end },
}, "0.7.0", function() return clock end)
fire("saved")
check("updated: var cleared", last() == "shell unset signpost.updateAvailable", last())

-- A failure: logged once, then tried again after 1, 2, 4 … hours.
fresh()
fire("start")
launches[1].fn({ status = "exited", code = 1, stdout = "", stderr = "signpost-update: origin has no release\n" })
check("failure: logged", #logs == 1 and string.find(logs[1], "no release", 1, true) ~= nil, logs[1])
check("failure: counted", stored["signpost.updateCheck"].failures == 1 and stored["signpost.updateCheck"].at == nil)
fire("hourly")
check("failure: not again at once", #launches == 1, #launches)
clock += updatecheck.HOUR
fire("hourly")
check("failure: again after an hour", #launches == 2, #launches)
launches[2].fn({ status = "timed-out", stdout = "", stderr = "", error = "deadline" })
check("failure: logged once", #logs == 1, #logs)
clock += updatecheck.HOUR
fire("hourly")
check("failure: backs off to two hours", #launches == 2, #launches)
clock += updatecheck.HOUR
fire("hourly")
check("failure: then tries", #launches == 3, #launches)

-- Up to date: nothing published. A release equal to this half's version: nothing either.
fresh()
fire("start")
launches[1].fn({ status = "exited", code = 0, stdout = "Signpost 0.6.0 is up to date\n", stderr = "" })
check("up to date: cleared", last() == "shell unset signpost.updateAvailable"
    and has("shell set signpost.install complete 0.6.0"), last())
check("up to date: kept as an answer", stored["signpost.updateCheck"].at == clock)

-- This same version due: an install that broke off. Said in signpost.install (not as an
-- update), and not kept: a reload (as the repair does) asks again a minute later.
fresh()
fire("start")
launches[1].fn({ status = "exited", code = 0, stdout = "Signpost 0.6.0 is out (you have 0.6.0)\n", stderr = "" })
check("repair: said as broken", has("shell set signpost.install broken 0.6.0"))
check("repair: not as an update", has("shell unset signpost.updateAvailable") and not has("shell set signpost.updateAvailable 0.6.0"))
check("repair: not kept", stored["signpost.updateCheck"].latest == nil and stored["signpost.updateCheck"].repair == true)
fresh(stored)
fire("saved")
check("repair: a reload says nothing yet", has("shell unset signpost.install") and has("shell unset signpost.updateAvailable"))
fire("start")
check("repair: a reload asks again", #launches == 1, #launches)
launches[1].fn({ status = "exited", code = 0, stdout = "Signpost 0.6.0 is up to date\n", stderr = "" })
check("repair: done, complete", has("shell set signpost.install complete 0.6.0") and not stored["signpost.updateCheck"].repair, last())
-- A reload after that: complete from the store.
fresh(stored)
fire("saved")
check("complete: from the store", has("shell set signpost.install complete 0.6.0"))
-- A newer release due: whole or not isn't known.
fresh()
fire("start")
launches[1].fn({ status = "exited", code = 0, stdout = "Signpost 0.7.0 is out (you have 0.6.0)\n", stderr = "" })
check("newer: install unknown", has("shell unset signpost.install"))

-- A release lower than this half (versions restarted): published, as signpost-update said it's due.
fresh()
fire("start")
launches[1].fn({ status = "exited", code = 0, stdout = "Signpost 0.1.0 is out (you have 0.6.0)\n", stderr = "" })
check("restarted versions: published", last() == "shell set signpost.updateAvailable 0.1.0", last())

-- A check saved with a clock that was set ahead: due again now.
fresh({ ["signpost.updateCheck"] = { at = clock + 365 * updatecheck.DAY, latest = nil } })
fire("start")
check("clock ahead: checks", #launches == 1, #launches)

-- Versions restarted: 0.8.0 was due for 0.6.0, but this half is now 0.1.0. The old answer
-- isn't shown, and a minute later it asks again; no version saved counts as stale too.
for _, old in { { at = clock, latest = "0.8.0", installed = "0.6.0" }, { at = clock, latest = "0.8.0" } } do
    calls, timers, launches = {}, {}, {}
    stored = { ["signpost.updateCheck"] = old }
    updatecheck.start({
        dispatch = function(...) table.insert(calls, table.concat({ ... }, " ")) end,
        timer = function(opts, fn) table.insert(timers, { opts = opts, fn = fn }) end,
        launch = function(argv, fn) table.insert(launches, { argv = argv, fn = fn }) end,
        log = function() end,
        store = { get = function(k) return stored[k] end, set = function(k, v) stored[k] = v end },
    }, "0.1.0", function() return clock end)
    fire("saved")
    check("installed since: stale answer not shown", last() == "shell unset signpost.updateAvailable", last())
    fire("start")
    check("installed since: asks again", #launches == 1, #launches)
    launches[1].fn({ status = "exited", code = 0, stdout = "Signpost 0.1.0 is up to date\n", stderr = "" })
    check("installed since: saved for this version", stored["signpost.updateCheck"].installed == "0.1.0")
end

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: updatecheck")
