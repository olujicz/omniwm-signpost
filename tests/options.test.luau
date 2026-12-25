-- Run: tests/run.sh (or: luau tests/options.test.luau)
-- setup() options: wrong types are dropped with a message, never an error that stops init.luau.
local options = require("../config/signpost/options")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local o, problems = options.normalize(nil)
check("nil: defaults", o.columnMap == true and o.cheatSheet == true and #problems == 0)

o, problems = options.normalize(true)
check("not a table: defaults + problem", o.cheatSheet == true and #problems == 1, problems[1])

o, problems = options.normalize({ columnMap = false, cheatSheet = false })
check("switches off", o.columnMap == false and o.cheatSheet == false and #problems == 0)

o, problems = options.normalize({ columnMap = "no" })
check("bad switch: default kept", o.columnMap == true and #problems == 1, problems[1])

o, problems = options.normalize({ hide = "x" })
check("hide string: dropped", o.hide == nil and #problems == 1)
o, problems = options.normalize({ hide = { "a", 3 } })
check("hide list: bad entry dropped", o.hide ~= nil and #o.hide == 1 and o.hide[1] == "a" and #problems == 1)

o, problems = options.normalize({ labels = { a = "b", c = 1 } })
check("labels: bad entry dropped", o.labels ~= nil and o.labels.a == "b" and o.labels.c == nil and #problems == 1)

o, problems = options.normalize({ style = "solid" })
check("style kept", o.style == "solid" and #problems == 0)
-- MIGRATION(drop in 0.7.0), with REMOVED in options.luau.
-- 0.5.0 took out tint and followAppearance: unknown, and the log says what Signpost does instead.
o, problems = options.normalize({ tint = 0.7 })
check("tint: removed, glass setting named", #problems == 1
    and string.find(problems[1], "unknown option tint (gone in 0.5.0: Signpost follows System Settings", 1, true) ~= nil,
    problems[1])
o, problems = options.normalize({ followAppearance = false })
check("followAppearance: removed, light and dark named", #problems == 1
    and string.find(problems[1], "unknown option followAppearance (gone in 0.5.0: Signpost follows your shell theme", 1, true)
        ~= nil, problems[1])

-- 0.6.0 took out the notices and what came with them, and the column map's spots.
for name, value in { notices = true, bringHere = false, positions = { columnMap = "top" } } :: { [string]: any } do
    o, problems = options.normalize({ [name] = value })
    check(name .. ": removed, and the log says so", (o :: any)[name] == nil and #problems == 1
        and string.find(problems[1], "unknown option " .. name .. " (gone in 0.6.0", 1, true) ~= nil, problems[1])
end
o, problems = options.normalize({ style = "neon" })
check("unknown style: dropped", o.style == nil and #problems == 1, problems[1])

o, problems = options.normalize({ hyper = {} })
check("hyper: must be a string", o.hyper == nil and #problems == 1)

o, problems = options.normalize({ keys = { cheatSheet = 5, other = "x" } })
check("keys: bad dropped", o.keys ~= nil and o.keys.cheatSheet == nil and #problems == 2,
    table.concat(problems, " | "))

o, problems = options.normalize({ componentsOnHover = true })
check("componentsOnHover: gone, and the log says so", #problems == 1 and string.find(problems[1], "island components", 1, true) ~= nil, problems[1])
o, problems = options.normalize({ meetingMode = true, meetingApps = { "us.zoom.xos" } })
check("meeting mode options: gone, so unknown", o.meetingMode == nil and o.meetingApps == nil and #problems == 2,
    table.concat(problems, " | "))
o, problems = options.normalize({ keys = { cheatSheet = "K" } })
check("keys: cheatSheet", o.keys ~= nil and o.keys.cheatSheet == "K" and #problems == 0)
o, problems = options.normalize({ keys = { bring = "Y" } })
check("keys: bring is gone", o.keys ~= nil and (o.keys :: any).bring == nil and #problems == 1, problems[1])

-- MIGRATION(drop in 0.7.0), with its message in options.luau.
o, problems = options.normalize({ cheatSheet = { runsActions = false } })
check("cheatSheet: the switches are gone, and the log says so", o.cheatSheet == true and #problems == 1
    and string.find(problems[1], "cheatSheet's switches are gone in 0.6.0", 1, true) ~= nil, problems[1])
o, problems = options.normalize({ cheatSheet = "no" })
check("cheatSheet: must be a boolean", o.cheatSheet == true and #problems == 1
    and string.find(problems[1], "cheatSheet must be a boolean", 1, true) ~= nil, problems[1])

o, problems = options.normalize({ settings = "x" })
check("settings: must be a table", o.settings == nil and #problems == 1)

o, problems = options.normalize({ fooBar = 1 })
check("unknown option reported", #problems == 1 and string.find(problems[1], "fooBar", 1, true) ~= nil, problems[1])

o, problems = options.normalize({ modeChip = true })
check("modeChip: gone, reported unknown", #problems == 1)

-- Review fixes: keys must be one key.
check("isKey: letters, symbols, names", options.isKey("G") and options.isKey("/") and options.isKey("F5") and options.isKey("Space")
    and options.isKey("§"))
check("isKey: not chords or blanks", not options.isKey("Shift+G") and not options.isKey("+") and not options.isKey(" ")
    and not options.isKey("") and not options.isKey("Page Up"))
local badKeys, badProblems = options.normalize({ keys = { cheatSheet = "Shift+G" } })
check("bad key dropped and described", (badKeys.keys :: any).cheatSheet == nil and #badProblems == 1, badProblems[1])

if failures > 0 then
    error(failures .. " failure(s)")
end
print("ok: options")
