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

-- data.key: cheap identity of the published set, so a broken set isn't re-hashed every render.
local v1 = { ["signpost.sheet.count"] = "2", ["signpost.sheet.version"] = "9-1", ["signpost.sheet.1"] = "abc", ["signpost.sheet.2"] = "de" }
local k1 = data.key(v1)
check("key: stable", data.key(table.clone(v1)) == k1)
local v2 = table.clone(v1); v2["signpost.sheet.2"] = "def"
check("key: changes with a chunk", data.key(v2) ~= k1)
local v3 = table.clone(v1); v3["signpost.sheet.version"] = "9-2"
check("key: changes with the stamp", data.key(v3) ~= k1)
check("key: no data", data.key({}) == data.key({}))
-- A huge count (a stray or hostile var) is not looped over.
local huge = { ["signpost.sheet.count"] = "1e12", ["signpost.sheet.version"] = "9-1", ["signpost.sheet.1"] = "abc" }
local started = os.clock()
check("huge count: not read", data.assemble(huge) == nil)
local hugeKey = data.key(huge)
check("huge count: key stops at the first missing chunk", select(2, string.gsub(hugeKey, "|", "")) == 3, hugeKey)
check("huge count: quick", os.clock() - started < 0.5)
local many = publish(string.rep("x", 4000 * (data.MAX_CHUNKS + 1)))
check("past the most chunks: not read", data.assemble(many) == nil)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: sheet-data")
