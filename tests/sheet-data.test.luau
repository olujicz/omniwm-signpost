-- Run: tests/run.sh (or: luau tests/sheet-data.test.luau)
-- The widget reads the published chunks only when they form the set the version stamp names.
local data = require("../shell/widgets/signpost/sheet/data")
local cheatsheet = require("../config/signpost/cheatsheet")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function publish(text: string): { [string]: string }
    local vars = {}
    local chunks = cheatsheet.chunks(text, 4000)
    for i, c in chunks do vars["signpost.sheet." .. i] = c end
    vars["signpost.sheet.count"] = tostring(#chunks)
    vars["signpost.sheet.version"] = cheatsheet.version(text)
    return vars
end

local old = string.rep('{"a":"x·y"}', 600)
local new = string.rep('{"b":"z"}', 700)
check("same stamp as the publisher", data.version(old) == cheatsheet.version(old))
check("complete set", data.assemble(publish(old)) == old)

-- New chunk 1 landed, count and version still the old ones: a mixed set.
local vars = publish(old)
vars["signpost.sheet.1"] = publish(new)["signpost.sheet.1"]
check("mixed set is not read", data.assemble(vars) == nil)

vars = publish(old)
vars["signpost.sheet.2"] = nil
check("missing chunk", data.assemble(vars) == nil)
check("nothing published", data.assemble({}) == nil)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: sheet-data")
