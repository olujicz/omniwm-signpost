-- Run: tests/run.sh (or: luau tests/versionmatch.test.luau)
-- The version match (shell/widgets/signpost/versionmatch.luau), alone and through the whole
-- widget (root.luau) with fake globals. The config half publishes its version in
-- signpost.configVersion (tests/setup.test.luau).
local fake = require("./fakeshell")
local versionmatch = require("../shell/widgets/signpost/versionmatch")
local makeRoot = require("../shell/widgets/signpost/root")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local VERSION = versionmatch.VERSION

-- The sheet's tag.
check("tag: none", versionmatch.tag(VERSION) == nil and versionmatch.tag(nil) == nil)
check("tag: mismatch", (versionmatch.tag("0.0.1") :: any).text == "Reinstall")
check("tag: says what to run", string.find((versionmatch.tag("0.0.1") :: any).help, "install.sh", 1, true) ~= nil)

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
    local t = fake.find(root.render(c), function(n) return n.key == "version" end)
    c.state.sheet = false
    return t
end
local function armed(): number
    local n = 0
    for _, t in omniwm.timers do if not t.cancelled and t.seconds == versionmatch.WAIT then n += 1 end end
    return n
end

-- Nothing published: no notice, no tag, no timers.
fresh()
local c = context()
root.render(c)
check("none: no timer", #omniwm.timers == 0, #omniwm.timers)
check("none: no tag", tagIn(c) == nil)

-- An old updater's var is ignored.
fresh()
c = context({ ["signpost.updateAvailable"] = "99.0.0" })
root.render(c)
check("old update var: ignored", #omniwm.timers == 0 and tagIn(c) == nil)

-- Halves from different versions: one notice, a log line, and the sheet's tag.
fresh()
c = context({ ["signpost.configVersion"] = "0.0.1" })
root.render(c)
root.render(c)
check("mismatch: one timer", armed() == 1, armed())
omniwm.fire()
check("mismatch: logged once", #omniwm.logs == 1 and string.find(omniwm.logs[1], "0.0.1", 1, true) ~= nil)
check("mismatch: notice", c.state.notice ~= nil and string.find(c.state.notice.title, "reinstall", 1, true) ~= nil)
local reinstall = tagIn(c)
check("mismatch: tag", reinstall ~= nil and string.find(reinstall.help, "install.sh", 1, true) ~= nil and reinstall.onClick == nil)
root.render(c)
check("mismatch: shown once", armed() == 0, armed())
fresh()
c = context({ ["signpost.configVersion"] = VERSION })
root.render(c)
check("match: quiet", #omniwm.logs == 0 and #omniwm.timers == 0)

-- Right after an install the new widget still sees the old config's version, until the config
-- half republishes its own: no notice and no log.
fresh()
c = context({ ["signpost.configVersion"] = "0.0.1" })
root.render(c)
omniwm.advance(1)
c.data.vars["signpost.configVersion"] = VERSION
root.render(c)
omniwm.advance(versionmatch.WAIT)
check("upgrade race: no notice, no log", c.state.notice == nil and #omniwm.logs == 0, #omniwm.logs)
check("upgrade race: no tag", tagIn(c) == nil)

-- A hidden island (a fullscreen app): the notice waits for a display that can be seen.
fresh()
c = context({ ["signpost.configVersion"] = "0.0.1" })
c.data.island.visible = false
root.render(c)
omniwm.fire()
check("hidden: no notice", c.state.notice == nil)
c.data.island.visible = true
root.render(c)
omniwm.fire()
check("visible again: notice shown", c.state.notice ~= nil)

-- Replaced by another notice before its time is up: shown again later.
fresh()
c = context({ ["signpost.configVersion"] = "0.0.1" })
root.render(c)
omniwm.advance(versionmatch.WAIT)
check("replaced: notice up", c.state.notice ~= nil and string.find(c.state.notice.title, "reinstall", 1, true) ~= nil)
root.trigger(c, { name = "show", value = '{"title":"Hello","seconds":10}' })
check("replaced: the new notice shows", c.state.notice.title == "Hello")
root.render(c)
omniwm.advance(versionmatch.WAIT)
check("replaced: waits while the other is up", c.state.notice.title == "Hello")
omniwm.advance(10)
root.render(c)
omniwm.advance(versionmatch.WAIT)
check("replaced: shown again after", c.state.notice ~= nil and string.find(c.state.notice.title, "reinstall", 1, true) ~= nil)
-- Closed by a click (or the hide trigger): that counts as seen.
root.trigger(c, { name = "hide" })
root.render(c)
check("closed: no retry", armed() == 0, armed())

-- Two displays: each arms its own timer, and only the one the notice is for shows it.
fresh()
local main = context({ ["signpost.configVersion"] = "0.0.1" })
local other = context({ ["signpost.configVersion"] = "0.0.1" })
other.data.island.display = "DELL"
other.data.island.navigation.workspace = "2"
other.data.bar = { monitorId = "display:2", workspaces = { { id = "2" } } }
root.render(main)
root.render(other)
check("two displays: a timer each", armed() == 2, armed())
omniwm.fire()
check("two displays: shown once, where it is for", (main.state.notice ~= nil) ~= (other.state.notice ~= nil))

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: versionmatch")
