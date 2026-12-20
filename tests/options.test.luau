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
check("nil: defaults", o.notices == true and o.cheatSheet == true and #problems == 0)

o, problems = options.normalize(true)
check("not a table: defaults + problem", o.notices == true and #problems == 1, problems[1])

o, problems = options.normalize({ notices = false, cheatSheet = false })
check("switches off", o.notices == false and o.cheatSheet == false and #problems == 0)

o, problems = options.normalize({ notices = "no" })
check("bad switch: default kept", o.notices == true and #problems == 1, problems[1])

o, problems = options.normalize({ hide = "x" })
check("hide string: dropped", o.hide == nil and #problems == 1)
o, problems = options.normalize({ hide = { "a", 3 } })
check("hide list: bad entry dropped", o.hide ~= nil and #o.hide == 1 and o.hide[1] == "a" and #problems == 1)

o, problems = options.normalize({ labels = { a = "b", c = 1 } })
check("labels: bad entry dropped", o.labels ~= nil and o.labels.a == "b" and o.labels.c == nil and #problems == 1)

for _, bad in { math.huge, -math.huge, 0 / 0 } do
    o, problems = options.normalize({ positions = { notice = { at = "top", x = bad, y = 0 }, columnMap = { at = "top", x = 0, y = bad } } })
    check("positions: non-finite nudge dropped (" .. tostring(bad) .. ")",
        o.positions ~= nil and o.positions.notice == nil and o.positions.columnMap == nil and #problems == 2, #problems)
end
check("finite", options.finite(1.5) and not options.finite(math.huge) and not options.finite(0 / 0) and not options.finite("1"))

o, problems = options.normalize({ style = "solid" })
check("style kept", o.style == "solid" and #problems == 0)
o, problems = options.normalize({ positions = { window = "top" } })
check("positions.window kept", o.noticePosition == "top" and #problems == 0, problems[1])
o, problems = options.normalize({ positions = { window = "left" } })
check("unknown positions.window: bottom", o.noticePosition == "bottom" and #problems == 1, problems[1])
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

-- positions: a spot name or { at, x, y }; plain names map to OmniShell aligns.
o, problems = options.normalize({ positions = { notice = "topRight", columnMap = { at = "middle", x = 3, y = -8 } } })
check("positions: spots", o.positions ~= nil and o.positions.notice.at == "topTrailing" and o.positions.notice.x == 0
    and o.positions.columnMap.at == "center" and o.positions.columnMap.y == -8 and #problems == 0, problems[1])
o, problems = options.normalize({ positions = { sheet = "top", notice = "upperLeft", columnMap = { at = "top", x = "1" } } })
check("positions: unknown piece, spot and nudge dropped", o.positions ~= nil and next(o.positions) == nil and #problems == 3,
    problems[1])
o, problems = options.normalize({ positions = "top" })
check("positions: not a table", o.positions == nil and #problems == 1)
o, problems = options.normalize({ style = "neon" })
check("unknown style: dropped", o.style == nil and #problems == 1, problems[1])

o, problems = options.normalize({ hyper = {} })
check("hyper: must be a string", o.hyper == nil and #problems == 1)

o, problems = options.normalize({ keys = { windowState = "W", cheatSheet = 5, other = "x" } })
check("keys: good kept, bad dropped", o.keys ~= nil and o.keys.windowState == "W" and o.keys.cheatSheet == nil and #problems == 2,
    table.concat(problems, " | "))

o, problems = options.normalize(nil)
check("new switches default on", o.columnMap == true and o.bringHere == true)
o, problems = options.normalize({ columnMap = false, bringHere = false })
check("new switches off", o.columnMap == false and o.bringHere == false and #problems == 0)
o, problems = options.normalize({ componentsOnHover = true })
check("componentsOnHover: gone, and the log says so", #problems == 1 and string.find(problems[1], "island components", 1, true) ~= nil, problems[1])
o, problems = options.normalize({ meetingMode = true, meetingApps = { "us.zoom.xos" } })
check("meeting mode options: gone, so unknown", o.meetingMode == nil and o.meetingApps == nil and #problems == 2,
    table.concat(problems, " | "))
o, problems = options.normalize({ keys = { bring = "B", windowState = "Y" } })
check("keys: bring and windowState", o.keys ~= nil and o.keys.bring == "B" and o.keys.windowState == "Y" and #problems == 0)
o, problems = options.normalize({ keys = { meeting = "Y" } })
check("keys: meeting is gone", o.keys ~= nil and o.keys.meeting == nil and #problems == 1, problems[1])

o, problems = options.normalize({ cheatSheet = { workspaces = 1 } })
check("cheatSheet.workspaces: must be boolean", o.showWorkspaces == nil and o.cheatSheet == true and #problems == 1, problems[1])
o, problems = options.normalize({ cheatSheet = { workspaces = false, floating = false } })
check("cheatSheet: workspaces and floating off", o.showWorkspaces == false and o.showFloating == false and #problems == 0)
o, problems = options.normalize({ cheatSheet = false })
check("cheatSheet: off", o.cheatSheet == false and #problems == 0)
o, problems = options.normalize({ cheatSheet = { sound = true } })
check("cheatSheet: unknown switch lists the known ones", #problems == 1
    and string.find(problems[1], "unknown cheatSheet.sound (", 1, true) ~= nil
    and string.find(problems[1], "runsActions", 1, true) ~= nil, problems[1])

o, problems = options.normalize({ settings = "x" })
check("settings: must be a table", o.settings == nil and #problems == 1)

o, problems = options.normalize({ fooBar = 1 })
check("unknown option reported", #problems == 1 and string.find(problems[1], "fooBar", 1, true) ~= nil, problems[1])

o, problems = options.normalize({ cheatSheet = { followsMode = false }, notices = { openedElsewhere = false } })
check("switches off", o.sheetFollowsMode == false and o.noticeOpenedElsewhere == false and o.notices == true and #problems == 0,
    problems[1])
o, problems = options.normalize(nil)
check("switches default on", o.sheetFollowsMode == true and o.noticeOpenedElsewhere == true)
o, problems = options.normalize({ notices = { openedElsewhere = "yes", sound = true } })
check("notices table: bad and unknown switches dropped", o.notices == true and o.noticeOpenedElsewhere == true and #problems == 2,
    table.concat(problems, " | "))
-- MIGRATION(drop in 0.7.0), with REMOVED in options.luau.
o, problems = options.normalize({ notices = { ownToggles = false } })
check("notices.ownToggles: gone, and the log says so", o.notices == true and #problems == 1
    and string.find(problems[1], "gone in 0.5.0", 1, true) ~= nil, problems[1])
o, problems = options.normalize({ notices = "on" })
check("notices: boolean or table", o.notices == true and #problems == 1
    and string.find(problems[1], "boolean or a table", 1, true) ~= nil, problems[1])
o, problems = options.normalize({ notices = { openedElsewhere = false }, cheatSheet = { followsLayout = false } })
check("elsewhere/layout switches off", o.noticeOpenedElsewhere == false and o.sheetFollowsLayout == false and #problems == 0)
o, problems = options.normalize(nil)
check("elsewhere/layout default on", o.noticeOpenedElsewhere == true and o.sheetFollowsLayout == true)
o, problems = options.normalize({ cheatSheet = { runsActions = false } })
check("runs actions switches off", o.sheetRunsActions == false and #problems == 0)
o = options.normalize(nil)
check("runs actions default on", o.sheetRunsActions == true)
o, problems = options.normalize({ modeChip = true })
check("modeChip: gone, reported unknown", #problems == 1)


-- Review fixes: keys must be one key.
check("isKey: letters, symbols, names", options.isKey("G") and options.isKey("/") and options.isKey("F5") and options.isKey("Space")
    and options.isKey("§"))
check("isKey: not chords or blanks", not options.isKey("Shift+G") and not options.isKey("+") and not options.isKey(" ")
    and not options.isKey("") and not options.isKey("Page Up"))
local badKeys, badProblems = options.normalize({ keys = { bring = "Shift+G", windowState = "K" } })
check("bad key dropped and described", (badKeys.keys :: any).bring == nil and (badKeys.keys :: any).windowState == "K"
    and #badProblems == 1, badProblems[1])

if failures > 0 then
    error(failures .. " failure(s)")
end
print("ok: options")
