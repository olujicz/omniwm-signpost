-- Run: tests/run.sh (or: luau tests/columnmap.test.luau)
local columnmap = require("../shell/widgets/signpost/columnmap")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local nav = { workspace = "2", layout = "niri", focused = "b",
    windows = { { id = "a", column = 1 }, { id = "b", column = 2 }, { id = "c", column = 2 }, { id = "d", column = 3 },
        { id = "f", column = 0 } } }
local m = columnmap.model(nav)
check("model: columns counted", m ~= nil and m.count == 3, m and m.count)
check("model: focused column", m ~= nil and m.focused == 2)
check("model: tabs per column", m ~= nil and m.tabs[2] == 2 and m.tabs[1] == 1)
check("model: key", m ~= nil and m.key == "2:2/3", m and m.key)
check("width: focused long", m ~= nil and columnmap.width(m, 2) > columnmap.width(m, 1))
check("dwindle: none", columnmap.model({ workspace = "2", layout = "dwindle", windows = nav.windows }) == nil)
check("one column: none", columnmap.model({ workspace = "2", layout = "niri", windows = { { id = "a", column = 1 } } }) == nil)
check("no navigation: none", columnmap.model(nil) == nil)
local floating = table.clone(nav); floating.focused = "f"
check("floating focus: no column lit", columnmap.model(floating).focused == 0)

-- Visible Containers: the run of columns that fits on screen, around the focused one.
local five = { workspace = "2", layout = "niri", focused = "c",
    windows = { { id = "a", column = 1 }, { id = "b", column = 2 }, { id = "c", column = 3 }, { id = "d", column = 4 },
        { id = "e", column = 5 } } }
check("off (nil): no run", columnmap.model(five).first == nil)
check("off (0): no run", columnmap.model(five, 0).first == nil)
check("off: key as before", columnmap.model(five, 0).key == "2:3/5", columnmap.model(five, 0).key)
local v = columnmap.model(five, 2)
check("fresh run ends at the focused column", v.first == 2 and v.last == 3, v.first)
check("key carries the run", v.key == "2:3/5@2-3", v.key)
check("run kept while focus stays inside", columnmap.model(five, 2, 3).first == 3)
check("focus right of the run scrolls it right", columnmap.model(five, 2, 1).first == 2)
local left = table.clone(five); left.focused = "a"
check("focus left of the run scrolls it left", columnmap.model(left, 2, 3).first == 1)
local last5 = table.clone(five); last5.focused = "e"
check("run clamped to the column count", columnmap.model(last5, 2, 5).first == 4 and columnmap.model(last5, 2, 5).last == 5)
check("columns removed: run pulled back", columnmap.model(five, 2, 9).first == 3, columnmap.model(five, 2, 9).first)
check("setting covers every column: no run", columnmap.model(five, 5).first == nil)
check("setting above the count: no run", columnmap.model(five, 9).first == nil)
check("in view", columnmap.inView(v, 2) and columnmap.inView(v, 3) and not columnmap.inView(v, 4))
check("off: nothing in view", not columnmap.inView(columnmap.model(five), 3))
check("width: in view between", columnmap.width(v, 2) > columnmap.width(v, 1) and columnmap.width(v, 2) < columnmap.width(v, 3))
local float5 = table.clone(five); float5.focused = "zz"
local fv = columnmap.model(float5, 2, 4)
check("floating focus keeps the last run", fv.first == 4 and fv.last == 5, fv.first)
check("floating focus, no run yet: start at 1", columnmap.model(float5, 2).first == 1)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: columnmap")
