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

check("parse: newer", updatecheck.parse("Signpost 0.7.0 is out (you have 0.6.0)\n") == "0.7.0")
check("parse: up to date", updatecheck.parse("Signpost 0.6.0 is up to date\n") == "0.6.0")
check("parse: other", updatecheck.parse("signpost-update: no upstream") == nil and updatecheck.parse(nil) == nil)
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

-- After the update this half is 0.7.0: the saved 0.7.0 isn't newer.
calls, timers = {}, {}
updatecheck.start({
    dispatch = function(...) table.insert(calls, table.concat({ ... }, " ")) end,
    timer = function(opts, fn) table.insert(timers, { opts = opts, fn = fn }) end,
    launch = function() end, log = function() end,
    store = { get = function(k) return stored[k] end, set = function() end },
}, "0.7.0", function() return clock end)
fire("saved")
check("updated: var cleared", last() == "shell unset signpost.updateAvailable", last())

-- A failure: logged once, nothing kept, tried again on the next tick.
fresh()
fire("start")
launches[1].fn({ status = "exited", code = 1, stdout = "", stderr = "signpost-update: main has no upstream branch\n" })
check("failure: logged", #logs == 1 and string.find(logs[1], "no upstream", 1, true) ~= nil, logs[1])
check("failure: nothing kept", stored["signpost.updateCheck"] == nil)
fire("hourly")
check("failure: tried again", #launches == 2, #launches)
launches[2].fn({ status = "timed-out", stdout = "", stderr = "", error = "deadline" })
check("failure: logged once", #logs == 1, #logs)

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: updatecheck")
