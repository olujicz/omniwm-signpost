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

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: columnmap")
