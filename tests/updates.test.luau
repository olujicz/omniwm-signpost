-- Run: tests/run.sh (or: luau tests/updates.test.luau)
-- A newer version and the version match (shell/widgets/signpost/updates.luau), alone and through
-- the whole widget (root.luau) with fake globals. The config half publishes the newer version in
-- signpost.updateAvailable (tests/updatecheck.test.luau).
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
check("same: with or without v", updates.same("0.6.0", "v0.6.0"))
check("same: numbers, not text", updates.same("0.10.0", "0.10.00") and not updates.same("0.10.0", "0.1.0"))
check("same: unreadable is not", not updates.same("nope", "nope"))
check("available: newer", updates.available({ ["signpost.updateAvailable"] = NEXT }) == NEXT)
-- Versions start over with tag releases (0.1.0 after 0.8.0): the config half publishes a version
-- only when an update is due, so a lower one is shown too.
check("available: lower, after a restart of the numbers", updates.available({ ["signpost.updateAvailable"] = "0.0.1" }) == "0.0.1")
check("available: v prefix", updates.available({ ["signpost.updateAvailable"] = "v" .. NEXT }) == "v" .. NEXT)
-- This same version: not an update (right after one, the old config's announcement of it).
check("available: same or none", updates.available({ ["signpost.updateAvailable"] = VERSION }) == nil
    and updates.available({ ["signpost.updateAvailable"] = "v" .. VERSION }) == nil and updates.available({}) == nil)
-- The install's state, only for this version.
check("install: broken", updates.install({ ["signpost.install"] = "broken " .. VERSION }) == "broken")
check("install: complete", updates.install({ ["signpost.install"] = "complete v" .. VERSION }) == "complete")
check("install: another version's is unknown", updates.install({ ["signpost.install"] = "broken " .. NEXT }) == nil)
check("install: junk or none", updates.install({ ["signpost.install"] = "broken" }) == nil and updates.install({}) == nil)
check("available: malformed", updates.available({ ["signpost.updateAvailable"] = "latest" }) == nil
    and updates.available({ ["signpost.updateAvailable"] = "1.2.3-beta" }) == nil)

-- The sheet's tag.
check("tag: none", updates.tag(VERSION, nil) == nil)
check("tag: newer version", (updates.tag(nil, NEXT) :: any).text == NEXT .. " is out")
check("tag: mismatch wins", (updates.tag("0.0.1", NEXT) :: any).text == "Reinstall")
check("tag: repair", (updates.tag(nil, nil, true) :: any).text == "Repair" and (updates.tag(nil, nil, true) :: any).command == updates.COMMAND)
check("tag: an update wins over a repair", (updates.tag(nil, NEXT, true) :: any).text == NEXT .. " is out")

-- The widget: a display whose workspace is the focused one.
local omniwm, root
local function fresh()
    omniwm = fake.omniwm()
    root = makeRoot({ ui = fake.ui, omniwm = omniwm, json = fake.json })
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
local function tagIn(c): any
    c.state.sheet = true
    local t = fake.find(root.render(c), function(n) return n.key == "update" end)
    c.state.sheet = false
    return t
end

-- Nothing published: no notice, no tag, no timers.
fresh()
local c = context()
root.render(c)
check("none: no timer", #omniwm.timers == 0, #omniwm.timers)
check("none: no tag", tagIn(c) == nil)

-- A newer version: a notice a moment later, once; kept so a restart doesn't repeat it.
c.data.vars["signpost.updateAvailable"] = NEXT
root.render(c)
root.render(c)
check("newer: one timer", #omniwm.timers == 1, #omniwm.timers)
omniwm.fire()
check("newer: notice", c.state.notice ~= nil and string.find(c.state.notice.title, NEXT, 1, true) ~= nil)
check("newer: kept", omniwm.stored.updateNotified == NEXT)
local shown = fake.find(root.render(c), function(n) return n.onClick ~= nil and n.cursor == "pointer" end)
check("newer: notice is clickable", shown ~= nil)
if shown then
    shown.onClick(c)
    check("newer: click runs the update command", omniwm.invoked[1] == updates.COMMAND, omniwm.invoked[1])
    check("newer: click hides it", c.state.notice == nil)
end
local stored = omniwm.stored
fresh()
omniwm.stored = stored
local again = context({ ["signpost.updateAvailable"] = NEXT })
root.render(again)
check("restart: no second notice", #omniwm.timers == 0, #omniwm.timers)

-- The sheet's tag, clickable; where OmniWM refuses the command from the island, the palette.
local tag = tagIn(again)
check("sheet: update tag", tag ~= nil and string.find(tag.help, "Signpost: Update", 1, true) ~= nil)
tag.onClick(again)
check("sheet: tag click runs the update command", omniwm.invoked[1] == updates.COMMAND, omniwm.invoked[1])
omniwm.invokeFlexCommand = function() error("omniwm.invokeFlexCommand requires a mouse click on a bar, popout or drawer") end
tag.onClick(again)
check("sheet: refused, palette instead", omniwm.ran[#omniwm.ran] == "open-command-palette commands", omniwm.ran[#omniwm.ran])

-- Updated: the var is gone, and so is the tag.
again.data.vars["signpost.updateAvailable"] = nil
check("updated: no tag", tagIn(again) == nil)

-- Halves from different versions: one notice, a log line, and the sheet's tag.
fresh()
c = context({ ["signpost.configVersion"] = "0.0.1" })
root.render(c)
root.render(c)
check("mismatch: logged once", #omniwm.logs == 1 and string.find(omniwm.logs[1], "0.0.1", 1, true) ~= nil)
omniwm.fire()
check("mismatch: notice", c.state.notice ~= nil and string.find(c.state.notice.title, "reinstall", 1, true) ~= nil)
local reinstall = tagIn(c)
check("mismatch: tag", reinstall ~= nil and string.find(reinstall.help, "install.sh", 1, true) ~= nil)
fresh()
c = context({ ["signpost.configVersion"] = VERSION })
root.render(c)
check("match: quiet", #omniwm.logs == 0 and #omniwm.timers == 0)

-- A hidden island (a fullscreen app): nothing counts as shown, so the notice waits for a display
-- that can be seen, and only then is kept.
fresh()
c = context({ ["signpost.updateAvailable"] = NEXT, ["signpost.configVersion"] = "0.0.1" })
c.data.island.visible = false
root.render(c)
omniwm.fire()
check("hidden: no notice", c.state.notice == nil)
check("hidden: not kept as shown", omniwm.stored.updateNotified == nil)
c.data.island.visible = true
root.render(c)
omniwm.fire()
check("visible again: notice shown", c.state.notice ~= nil)
check("visible again: kept", omniwm.stored.updateNotified == NEXT)
-- Both were due at once: the mismatch notice waits for the update notice instead of replacing it.
check("both due: update notice stays up", c.state.notice ~= nil and string.find(c.state.notice.title, NEXT, 1, true) ~= nil)
root.render(c)
omniwm.advance(1)
check("both due: mismatch waits while it is up", string.find(c.state.notice.title, NEXT, 1, true) ~= nil)
omniwm.advance(15) -- the update notice's time is up
root.render(c)
omniwm.advance(1)
check("both due: mismatch after it", c.state.notice ~= nil and string.find(c.state.notice.title, "reinstall", 1, true) ~= nil)
check("mismatch: logged once while it waited", #omniwm.logs == 1, #omniwm.logs)
local timersAfter = 0
root.render(c)
for _, t in omniwm.timers do if not t.cancelled and t.seconds == 1 then timersAfter += 1 end end
check("both shown: no more tries", timersAfter == 0, timersAfter)

-- Replaced by another notice before its time is up: not kept as shown, and shown again later.
fresh()
c = context({ ["signpost.updateAvailable"] = NEXT })
root.render(c)
omniwm.advance(1)
check("replaced: update notice up", c.state.notice ~= nil and omniwm.stored.updateNotified == NEXT)
root.trigger(c, { name = "show", value = '{"title":"Hello","seconds":3}' })
check("replaced: the new notice shows", c.state.notice.title == "Hello")
check("replaced: update not kept as shown", omniwm.stored.updateNotified == nil, omniwm.stored.updateNotified)
root.render(c)
omniwm.advance(1)
check("replaced: waits while the other is up", c.state.notice.title == "Hello")
omniwm.advance(3)
root.render(c)
omniwm.advance(1)
check("replaced: shown again after", c.state.notice ~= nil and string.find(c.state.notice.title, NEXT, 1, true) ~= nil)
check("replaced: kept the second time", omniwm.stored.updateNotified == NEXT)
-- Closed by a click (or the hide trigger): that counts as seen.
root.trigger(c, { name = "hide" })
root.render(c)
local retries = 0
for _, t in omniwm.timers do if not t.cancelled and t.seconds == 1 then retries += 1 end end
check("closed: kept, no retry", omniwm.stored.updateNotified == NEXT and retries == 0, retries)

-- Two displays: each arms its own timer and shows the notice only on itself, and only the one
-- the notice is for (the focused workspace's) shows it. OmniShell lets no instance read
-- another display's ctx, so nothing is shown across displays.
fresh()
local main = context({ ["signpost.updateAvailable"] = NEXT })
local other = context({ ["signpost.updateAvailable"] = NEXT })
other.data.island.display = "DELL"
other.data.island.navigation.workspace = "2"
other.data.bar = { monitorId = "display:2", workspaces = { { id = "2" } } }
root.render(main)
root.render(other)
local armed = 0
for _, t in omniwm.timers do if not t.cancelled and t.seconds == 1 then armed += 1 end end
check("two displays: a timer each", armed == 2, armed)
omniwm.fire()
check("two displays: shown once, where it is for", (main.state.notice ~= nil) ~= (other.state.notice ~= nil))
check("two displays: kept", omniwm.stored.updateNotified == NEXT)

-- A repair: its own notice, shown even after this version's update notice was, and kept apart.
fresh()
omniwm.stored.updateNotified = VERSION
c = context({ ["signpost.install"] = "broken " .. VERSION })
root.render(c)
omniwm.advance(1)
check("repair: notice", c.state.notice ~= nil and string.find(c.state.notice.title, "repair", 1, true) ~= nil
    and c.state.notice.command == updates.COMMAND)
check("repair: kept apart", omniwm.stored.repairNotified == VERSION and omniwm.stored.updateNotified == VERSION)
local repairTag = tagIn(c)
check("repair: tag", repairTag ~= nil and string.find(repairTag.help, "broke off", 1, true) ~= nil)
omniwm.advance(15)
root.render(c)
omniwm.advance(1)
check("repair: once", c.state.notice == nil)
-- Whole again, then broken again: shown again.
c.data.vars["signpost.install"] = "complete " .. VERSION
root.render(c)
check("repair: whole again forgets it", omniwm.stored.repairNotified == nil)
c.data.vars["signpost.install"] = "broken " .. VERSION
root.render(c)
omniwm.advance(1)
check("repair: a later break shows again", c.state.notice ~= nil and string.find(c.state.notice.title, "repair", 1, true) ~= nil)

-- Right after an update: the new widget sees the old config's announcement of its own version,
-- and the old config's install state. Neither is a repair, nor an update.
fresh()
c = context({ ["signpost.updateAvailable"] = VERSION, ["signpost.install"] = "broken 0.0.1" })
root.render(c)
omniwm.advance(1)
check("after an update: no notice", c.state.notice == nil and #omniwm.timers == 0, #omniwm.timers)
check("after an update: no tag", tagIn(c) == nil)

-- Gone before its timer fired (the check answered again): no notice.
fresh()
c = context({ ["signpost.updateAvailable"] = NEXT, ["signpost.install"] = "broken " .. VERSION })
root.render(c)
c.data.vars["signpost.updateAvailable"] = nil
c.data.vars["signpost.install"] = "complete " .. VERSION
omniwm.advance(1)
check("withdrawn: no notice", c.state.notice == nil)
check("withdrawn: nothing kept", omniwm.stored.updateNotified == nil and omniwm.stored.repairNotified == nil)

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: updates")
