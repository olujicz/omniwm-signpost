-- Run: tests/run.sh (or: luau tests/updates.test.luau)
-- The update check and version match (shell/widgets/signpost/updates.luau), alone and through
-- the whole widget (root.luau) with fake globals.
local fake = require("./fakeshell")
local updates = require("../shell/widgets/signpost/updates")
local makeRoot = require("../shell/widgets/signpost/root")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local VERSION = updates.VERSION
local p = updates.parse(VERSION) :: { number }
local NEXT = string.format("%d.%d.%d", p[1], p[2] + 1, 0)

-- Versions.
check("parse: plain", updates.parse("1.2.3") ~= nil and (updates.parse("1.2.3") :: any)[2] == 2)
check("parse: v prefix", updates.parse("v10.0.1") ~= nil)
check("parse: pre-release refused", updates.parse("1.2.3-beta") == nil)
check("parse: junk refused", updates.parse("latest") == nil and updates.parse(nil) == nil)
check("newer: minor", updates.newer("0.7.0", "0.6.9"))
check("newer: numeric, not text", updates.newer("0.10.0", "0.9.0"))
check("newer: same is not", not updates.newer("0.6.0", "v0.6.0"))
check("newer: older is not", not updates.newer("0.5.9", "0.6.0"))
check("newer: unreadable is not", not updates.newer("nope", "0.6.0"))
check("newest: from tags", updates.newest({ { name = "v0.5.0" }, { name = "v0.10.1" }, { name = "v0.9.0" },
    { name = "nightly" } }) == "0.10.1")
check("newest: none", updates.newest({}) == nil and updates.newest("x") == nil)

-- The sheet's tag.
check("tag: none when current", updates.tag(VERSION, VERSION, true) == nil)
check("tag: newer version", (updates.tag(nil, NEXT, true) :: any).text == NEXT .. " is out")
check("tag: none with the check off", updates.tag(nil, NEXT, false) == nil)
check("tag: mismatch wins", (updates.tag("0.0.1", NEXT, true) :: any).text == "Reinstall")

-- The widget: a display whose workspace is the focused one.
local clock = 1000000
local omniwm, root
local function fresh()
    omniwm = fake.omniwm()
    root = makeRoot({ ui = fake.ui, omniwm = omniwm, json = fake.json, now = function() return clock end })
end
local function context(vars: any?): any
    return {
        state = {},
        data = {
            vars = vars or {},
            workspaces = { { id = "1", focused = true } },
            bar = { monitorId = "display:1", workspaces = { { id = "1" } } },
            island = { display = "PHL", size = { w = 1920, h = 1080 }, menuBar = 24, visible = true,
                usableRect = { x = 0, y = 24, w = 1920, h = 990 },
                navigation = { workspace = "1", layout = "niri", focused = "a", windows = {} } },
        },
    }
end
local function notice(c): any
    root.render(c)
    return c.state.notice
end
local function tags(names: { string }): any
    local out = {}
    for _, n in names do table.insert(out, { name = n }) end
    return out
end

-- Nothing at load: a quiet minute first, then one request.
fresh()
local c = context()
root.render(c)
root.render(c)
check("start: no request at load", #omniwm.requests == 0)
check("start: one timer", #omniwm.timers == 1, #omniwm.timers)
omniwm.fire()
check("start: one request after the quiet minute", #omniwm.requests == 1, #omniwm.requests)
check("start: GitHub tags", string.find(omniwm.requests[1].request.url, "api.github.com", 1, true) ~= nil)
check("start: hourly timer next", #omniwm.timers == 1, #omniwm.timers)

-- A newer version: a notice, once; the time and version are kept.
omniwm.requests[1].callback({ ok = true, status = 200, json = tags({ "v" .. VERSION, "v" .. NEXT }) })
check("newer: notice", c.state.notice ~= nil and string.find(c.state.notice.title, NEXT, 1, true) ~= nil)
local shown = fake.find(root.render(c), function(n) return n.onClick ~= nil and n.cursor == "pointer" end)
check("newer: notice is clickable", shown ~= nil)
if shown then
    shown.onClick(c)
    check("newer: click runs the update command", omniwm.invoked[1] == updates.COMMAND, omniwm.invoked[1])
    check("newer: click hides it", c.state.notice == nil)
    omniwm.invoked = {}
end
c.state.notice = updates.updateNotice(NEXT)
check("newer: kept", omniwm.stored.updateLatest == NEXT and omniwm.stored.updateCheckedAt == clock
    and omniwm.stored.updateNotified == NEXT)
c.state.notice = nil
omniwm.fire() -- an hour later: not a day yet, no request
check("hourly: no request before a day", #omniwm.requests == 1, #omniwm.requests)
clock += updates.DAY
omniwm.fire()
check("daily: a second request", #omniwm.requests == 2, #omniwm.requests)
omniwm.requests[2].callback({ ok = true, status = 200, json = tags({ "v" .. NEXT }) })
check("daily: same version, no second notice", c.state.notice == nil)

-- The sheet shows the tag while it's open.
c.state.sheet = true
local tree = root.render(c)
local tag = fake.find(tree, function(n) return n.key == "update" end)
check("sheet: update tag", tag ~= nil and tag.help ~= nil and string.find(tag.help, "Signpost: Update", 1, true) ~= nil)
tag.onClick(c)
check("sheet: tag click runs the update command", omniwm.invoked[1] == updates.COMMAND, omniwm.invoked[1])
-- Where OmniWM refuses a command from the island (0.9 does), the click opens the palette.
omniwm.invokeFlexCommand = function() error("omniwm.invokeFlexCommand requires a mouse click on a bar, popout or drawer") end
tag.onClick(c)
check("sheet: refused, palette instead", omniwm.ran[#omniwm.ran] == "open-command-palette commands", omniwm.ran[#omniwm.ran])
c.state.sheet = false

-- A widget that loads later remembers the newer version from the store.
local stored = omniwm.stored
fresh()
omniwm.stored = stored
local c2 = context()
c2.state.sheet = true
check("store: tag after a reload", fake.find(root.render(c2), function(n) return n.key == "update" end) ~= nil)

-- Current version: no notice, no tag.
fresh()
c = context()
root.render(c)
omniwm.fire()
omniwm.requests[1].callback({ ok = true, status = 200, json = tags({ "v" .. VERSION }) })
check("current: no notice", notice(c) == nil)
c.state.sheet = true
check("current: no tag", fake.find(root.render(c), function(n) return n.key == "update" end) == nil)

-- A failure (not approved yet, offline): logged once, tried again on the next hourly tick,
-- and the check time isn't kept.
fresh()
c = context()
root.render(c)
omniwm.fire()
omniwm.requests[1].callback({ ok = false, status = 0, error = "network_not_approved" })
check("failure: logged", #omniwm.logs == 1 and string.find(omniwm.logs[1], "network_not_approved", 1, true) ~= nil)
check("failure: no check time", omniwm.stored.updateCheckedAt == nil)
check("failure: asking, sooner retry", #omniwm.timers == 2 and omniwm.timers[1].cancelled, #omniwm.timers)
omniwm.fire()
check("failure: retried", #omniwm.requests == 2, #omniwm.requests)
omniwm.requests[2].callback({ ok = false, status = 0, error = "offline" })
check("failure: logged only once", #omniwm.logs == 1, #omniwm.logs)
check("failure: offline, back to hourly", #omniwm.timers == 1 and not omniwm.timers[1].cancelled, #omniwm.timers)
-- Asking: a few quick retries, then hourly.
for _ = 1, updates.ASKING_TRIES + 2 do
    omniwm.fire()
    local last = omniwm.requests[#omniwm.requests]
    if last.callback then last.callback({ ok = false, status = 0, error = "network_not_approved" }) end
end
local live = 0
for _, t in omniwm.timers do if not t.cancelled then live += 1 end end
check("asking: one timer left", live == 1, live)

-- Turned off: no timer, no request; turning it off later cancels what is pending.
fresh()
c = context({ ["signpost.updateCheck"] = "off" })
root.render(c)
check("off: no timer", #omniwm.timers == 0, #omniwm.timers)
fresh()
c = context()
root.render(c)
omniwm.fire()
c.data.vars["signpost.updateCheck"] = "off"
root.render(c)
check("off later: request cancelled", omniwm.requests[1].cancelled)
check("off later: timer cancelled", omniwm.timers[1].cancelled)
omniwm.stored.updateLatest = NEXT
local c3 = context({ ["signpost.updateCheck"] = "off" })
c3.state.sheet = true
check("off: no tag", fake.find(root.render(c3), function(n) return n.key == "update" end) == nil)

-- Halves from different versions: one notice, a log line, and the sheet's tag.
fresh()
c = context({ ["signpost.configVersion"] = "0.0.1", ["signpost.updateCheck"] = "off" })
root.render(c)
root.render(c)
check("mismatch: logged once", #omniwm.logs == 1 and string.find(omniwm.logs[1], "0.0.1", 1, true) ~= nil)
omniwm.fire()
check("mismatch: notice", c.state.notice ~= nil and string.find(c.state.notice.title, "reinstall", 1, true) ~= nil)
c.state.sheet = true
local reinstall = fake.find(root.render(c), function(n) return n.key == "update" end)
check("mismatch: tag", reinstall ~= nil and string.find(reinstall.help, "install.sh", 1, true) ~= nil)
fresh()
c = context({ ["signpost.configVersion"] = VERSION, ["signpost.updateCheck"] = "off" })
root.render(c)
check("match: quiet", #omniwm.logs == 0 and #omniwm.timers == 0)

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: updates")
