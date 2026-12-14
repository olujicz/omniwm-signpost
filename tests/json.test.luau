-- Run: tests/run.sh (or: luau tests/json.test.luau)
local json = require("../config/signpost/json")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local j = json.encode({ b = 1, a = "x" })
check("object with sorted keys", j == '{"a":"x","b":1}', j)
j = json.encode({ "x", 2, true })
check("array", j == '["x",2,true]', j)
j = json.encode({})
check("empty table is an array", j == "[]", j)
j = json.encode({ list = { { id = "a", binding = "Hyper+S" } }, n = 0.5 })
check("nested", j == '{"list":[{"binding":"Hyper+S","id":"a"}],"n":0.5}', j)
j = json.encode({ t = 'a"b\\c\n\1' })
check("escapes", j == '{"t":"a\\"b\\\\c\\n\\u0001"}', j)
j = json.encode({ t = "line\nbreak\t" })
check("escapes a tab", j == '{"t":"line\\nbreak\\t"}', j)
j = json.encode({ t = "a · b \u{85} 🤖" })
check("keeps UTF-8", j == '{"t":"a · b \u{85} 🤖"}', j)
j = json.encode({ f = false })
check("false", j == '{"f":false}', j)
j = json.encode(42)
check("integers without .0", j == "42", j)


check("non-finite numbers become null", json.encode({ a = math.huge, b = 0 / 0, c = -math.huge }) == '{"a":null,"b":null,"c":null}',
    json.encode({ a = math.huge, b = 0 / 0, c = -math.huge }))

-- Empty maps, clashing keys, cycles.
j = json.encode({ labels = json.object({}) })
check("marked empty table is an object", j == '{"labels":{}}', j)
j = json.encode(json.object({ a = 1 }))
check("marked table with keys still an object", j == '{"a":1}', j)
local mixed = { "x" }
mixed["1"] = "y"
local ok, err = pcall(json.encode, mixed)
check("1 and \"1\": an error, not a duplicate key", not ok and string.find(tostring(err), "twice", 1, true) ~= nil, err)
j = json.encode({ [2] = "b", a = "x" })
check("number keys spelled out in a sparse table", j == '{"2":"b","a":"x"}', j)
local loop: any = { name = "loop" }
loop.self = loop
ok, err = pcall(json.encode, loop)
check("a table that contains itself: an error", not ok and string.find(tostring(err), "contains itself", 1, true) ~= nil, err)
local deep: any = {}
local node = deep
for _ = 1, 100 do
    node.next = {}
    node = node.next
end
ok, err = pcall(json.encode, deep)
check("too deep: an error", not ok and string.find(tostring(err), "deeper", 1, true) ~= nil, err)
local shared = { 1 }
j = json.encode({ a = shared, b = shared })
check("one table twice (not a cycle) is fine", j == '{"a":[1],"b":[1]}', j)
ok = pcall(json.encode, { [true] = 1 })
check("boolean key: an error", not ok)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: json")
