-- Run: tests/run.sh (or: luau tests/colors.test.luau)
local colors = require("../shell/widgets/signpost/colors")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

check("default: themed", colors.pick(nil) == colors.themed)
check("var unset: themed", colors.pick({}) == colors.themed)
check("var dark: dark", colors.pick({ ["signpost.theme"] = "dark" }) == colors.dark)
check("themed text is a palette role", colors.themed.text == "foreground")
-- Both sets name the same colors, so a look can't miss one.
for name in colors.dark do
    check("themed has " .. name, (colors.themed :: any)[name] ~= nil)
end
for name in colors.themed do
    check("dark has " .. name, (colors.dark :: any)[name] ~= nil)
end

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: colors")
