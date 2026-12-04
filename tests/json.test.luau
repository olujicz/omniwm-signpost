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
j = json.encode({ t = "a · b \u{85} 🤖" })
check("keeps UTF-8", j == '{"t":"a · b \u{85} 🤖"}', j)
j = json.encode({ f = false })
check("false", j == '{"f":false}', j)
j = json.encode(42)
check("integers without .0", j == "42", j)


check("non-finite numbers become null", json.encode({ a = math.huge, b = 0 / 0, c = -math.huge }) == '{"a":null,"b":null,"c":null}',
    json.encode({ a = math.huge, b = 0 / 0, c = -math.huge }))

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: json")
