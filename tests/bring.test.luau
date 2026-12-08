-- Run: tests/run.sh (or: luau tests/bring.test.luau)
-- Bringing a window here: summon next to the focused window, else move, else nothing.
local bring = require("../config/signpost/bring")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function flat(plan: { { string } }?): string
    local out = {}
    for _, d in plan or {} do table.insert(out, table.concat(d, " ")) end
    return table.concat(out, "; ")
end

local e = { windowId = "f1",
    windows = { { id = "n1", workspace = "3" }, { id = "f1", workspace = "1" }, { id = "h1", workspace = "1" },
        { id = "s1", workspace = "3", scratchpad = true } },
    workspaces = { { id = "ws1", name = "1", focused = true }, { id = "ws3", name = "3" } } }

check("summon next to the focused window", flat(bring.plan(e, "n1")) == "window summon-right n1; window focus n1",
    flat(bring.plan(e, "n1")))
check("already here: just focus", flat(bring.plan(e, "h1")) == "window focus h1")
local empty = table.clone(e); empty.windowId = nil
check("empty workspace: move, then focus", flat(bring.plan(empty, "n1")) == "window move-to-workspace n1 1; window focus n1",
    flat(bring.plan(empty, "n1")))
local plan, why = bring.plan(e, "gone")
check("closed window: nothing", plan == nil and why == "gone")
plan, why = bring.plan(e, nil)
check("no window: nothing", plan == nil and why == "gone")
plan, why = bring.plan(e, "s1")
check("scratchpad: left alone", plan == nil and why == "scratchpad")
local hidden = table.clone(e)
hidden.windows = { { id = "m1", workspace = "3", minimized = true }, { id = "a1", workspace = "3", appHidden = true },
    { id = "f1", workspace = "1" } }
plan, why = bring.plan(hidden, "m1")
check("minimized: left alone", plan == nil and why == "hidden")
plan, why = bring.plan(hidden, "a1")
check("app hidden: left alone", plan == nil and why == "hidden")
local current = table.clone(e)
current.workspaces = { { id = "ws1", name = "1", current = true }, { id = "ws3", name = "3" } }
check("current workspace when none is focused", bring.focusedWorkspace(current).name == "1")

-- Why nothing was brought.
check("why: nothing opened elsewhere", bring.why("gone", nil) == "no window opened elsewhere")
check("why: closed since", bring.why("gone", "n1") == "that window has closed")
check("why: scratchpad", bring.why("scratchpad", "s1") == "it's in a scratchpad")
check("why: hidden", bring.why("hidden", "m1") == "it's minimized or its app is hidden")
check("why: no workspace", bring.why("no workspace", "n1") == "no focused workspace")

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: bring")
