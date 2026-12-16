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
-- Nothing published: no tag, no log.
fresh()
local c = context()
check("none: quiet", tagIn(c) == nil and #omniwm.logs == 0)

-- Halves from different versions: one log line and the sheet's tag.
fresh()
c = context({ ["signpost.configVersion"] = "0.0.1" })
root.render(c)
local reinstall = tagIn(c)
check("mismatch: tag", reinstall ~= nil and string.find(reinstall.help, "install.sh", 1, true) ~= nil and reinstall.onClick == nil)
check("mismatch: logged once", #omniwm.logs == 1 and string.find(omniwm.logs[1], "0.0.1", 1, true) ~= nil, #omniwm.logs)
check("mismatch: no notice", c.state.notice == nil and #omniwm.timers == 0)
-- The config half catches up after an upgrade: the tag goes.
c.data.vars["signpost.configVersion"] = VERSION
check("match: no tag", tagIn(c) == nil and #omniwm.logs == 1)

if failures > 0 then error(failures .. " test(s) failed") end
print("ok: versionmatch")
