-- Run: tests/run.sh (or: luau tests/meeting.test.luau)
-- Meeting mode: which window is the call, how it comes here and goes back.
local meeting = require("../config/signpost/meeting")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local apps = meeting.DEFAULT_APPS
local e = { windowId = "f1",
    windows = {
        { id = "home", bundleId = "us.zoom.xos", title = "Zoom Workplace", workspace = "5" },
        { id = "call", bundleId = "us.zoom.xos", title = "Zoom Meeting", workspace = "5" },
        { id = "f1", bundleId = "com.google.Chrome", title = "Meet", workspace = "1" },
    },
    workspaces = { { id = "ws1", name = "1", focused = true }, { id = "ws5", name = "5" } } }

check("find: the meeting window over the app's home window", meeting.find(e, apps).id == "call")
local focusedCall = table.clone(e); focusedCall.windowId = "home"
check("find: a focused call-app window wins", meeting.find(focusedCall, apps).id == "home")
local browser = table.clone(e); browser.windows = { e.windows[3] }
check("find: no call app, the focused window", meeting.find(browser, apps).id == "f1")
-- An idle call app elsewhere doesn't win over the browser call you're looking at.
local meet = { windowId = "tab",
    windows = { { id = "teams", bundleId = "com.microsoft.teams2", title = "Chat | Microsoft Teams", workspace = "4" },
        { id = "zoom", bundleId = "us.zoom.xos", title = "Zoom Workplace", workspace = "5" },
        { id = "tab", bundleId = "com.google.Chrome", title = "Meet - abc-defg-hij", workspace = "1" } },
    workspaces = e.workspaces }
check("find: focused browser call over idle call apps", meeting.find(meet, apps).id == "tab", meeting.find(meet, apps).id)
local teamsCall = table.clone(meet)
teamsCall.windows = table.clone(meet.windows)
teamsCall.windows[1] = { id = "teams", bundleId = "com.microsoft.teams2", title = "Call with Ana | Microsoft Teams", workspace = "4" }
check("find: a Teams call in progress over the focused window", meeting.find(teamsCall, apps).id == "teams")
local nothingFocused = table.clone(meet); nothingFocused.windowId = nil
check("find: nothing focused, any call-app window", meeting.find(nothingFocused, apps).id == "teams")
check("looksLive: Zoom Meeting, Teams meeting, not home windows",
    meeting.looksLive({ title = "Zoom Meeting" }) and meeting.looksLive({ title = "Meeting with Ana | Microsoft Teams" })
    and not meeting.looksLive({ title = "Zoom Workplace" }) and not meeting.looksLive({ title = "Calls | Microsoft Teams" })
    and not meeting.looksLive({}))
local minimized = table.clone(e)
minimized.windows = { { id = "m", bundleId = "us.zoom.xos", minimized = true, workspace = "5" } }
minimized.windowId = nil
check("find: minimized windows skipped, nothing left", meeting.find(minimized, apps) == nil)
check("find: bundle ids match in any case", meeting.find({ windows = { { id = "t", bundleId = "COM.microsoft.teams2" } } },
    apps).id == "t")

local started = meeting.start(e, e.windows[2])
check("start: elsewhere, brought and remembered", started.from == "5" and #started.dispatches == 2
    and started.dispatches[1][2] == "summon-right", started.from)
local here = meeting.start(e, e.windows[3])
check("start: already here, nothing moves", here.from == nil and #here.dispatches == 0)

local moved = table.clone(e)
moved.windows = { { id = "call", workspace = "1" } }
local back = meeting.stop(moved, "call", "5")
check("stop: sent back", #back == 1 and table.concat(back[1], " ") == "window move-to-workspace call 5")
check("stop: never moved, nothing", #meeting.stop(moved, "call", nil) == 0)
check("stop: closed, nothing", #meeting.stop(moved, "gone", "5") == 0)
local returned = table.clone(e)
check("stop: already back, nothing", #meeting.stop(returned, "call", "5") == 0)

local chip = meeting.chip(e.windows[2], "display:2")
check("chip: app, bundle and display", string.find(chip, '"bundle":"us.zoom.xos"', 1, true) ~= nil
    and string.find(chip, '"display":"display:2"', 1, true) ~= nil, chip)


-- A meeting saved before a reload.
local restored = meeting.restore({ id = "z1", from = "5", chip = "{}" })
check("restore: saved meeting", restored ~= nil and restored.id == "z1" and restored.from == "5" and restored.chip == "{}")
check("restore: no from", (meeting.restore({ id = "z1", chip = "{}" }) :: any).from == nil)
check("restore: nothing or junk", meeting.restore(nil) == nil and meeting.restore({ id = 3, chip = "{}" }) == nil
    and meeting.restore("z1") == nil)
check("restore: window still open", meeting.restore({ id = "z1", chip = "{}" }, { windows = { { id = "z1" } } }) ~= nil)
check("restore: window closed", meeting.restore({ id = "z1", chip = "{}" }, { windows = { { id = "a1" } } }) == nil)
check("restore: windows unknown, kept", meeting.restore({ id = "z1", chip = "{}" }, {}) ~= nil)

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: meeting")
