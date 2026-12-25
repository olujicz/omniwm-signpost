-- Run: tests/run.sh (or: luau tests/shared.test.luau)
local shared = require("../shell/widgets/signpost/shared")
local context = require("../shell/widgets/signpost/context")

local failures = 0
local function check(name: string, cond: boolean)
    if not cond then
        failures += 1
        print("FAIL " .. name)
    end
end

-- Which island instance a trigger is for: the named display (id or name), else the one whose bar
-- holds the focused workspace, matched by id (the raw name; display names can repeat).
local phl = { display = "PHL", workspaces = { { id = "2", name = "🌐", focused = false }, { id = "3", name = "🤖", focused = true } } }
local dell = { display = "DELL", workspaces = { { id = "1", name = "🤖", focused = true } } }
local focused = "3"
check("target: named display", shared.isTarget("DELL", dell.display, dell.workspaces, focused))
check("target: named other display", not shared.isTarget("DELL", phl.display, phl.workspaces, focused))
check("target: focused display", shared.isTarget(nil, phl.display, phl.workspaces, focused))
check("target: same display name on the other bar", not shared.isTarget(nil, dell.display, dell.workspaces, focused))
check("target: by id", shared.isTarget("display:2", "LG", nil, focused, "display:2"))
check("target: same name, other id", not shared.isTarget("display:2", "LG", nil, focused, "display:3"))
check("target: by id without a workspace bar", shared.isTarget("display:3", "PHL", {}, focused, "display:3"))
check("target: no bar data", not shared.isTarget(nil, "PHL", nil, focused))

-- `sheet` trigger values: "<action>" or "<action> <display id>".
local action, display = shared.sheetCommand("toggle display:3")
check("sheet command with display", action == "toggle" and display == "display:3")
action, display = shared.sheetCommand("close")
check("sheet command alone", action == "close" and display == nil)
action = shared.sheetCommand("")
check("sheet command default", action == "toggle")

-- Width estimate when the shell can't measure: grows with the text, wider when bold, counts characters.
local plain, bold = shared.estimateWidth("Floating", 13), shared.estimateWidth("Floating", 13, "semibold")
check("estimate: about half the size per character", plain >= 50 and plain <= 70, plain)
check("estimate: bold is wider", bold > plain)
check("estimate: characters, not bytes", shared.estimateWidth("✦ G", 12) == shared.estimateWidth("x G", 12))
check("estimate: empty is zero", shared.estimateWidth("", 13) == 0)

-- Review fixes: targeting without a bar, the Dock.
check("target: no bar, navigation shows the focused workspace", shared.isTarget(nil, "PHL", {}, "3", nil, "3"))
check("target: no bar, another workspace", not shared.isTarget(nil, "PHL", {}, "3", nil, "4"))
check("showsFocused", shared.showsFocused("2", "2") and not shared.showsFocused("2", "3")
    and shared.showsFocused(nil, "3") and shared.showsFocused("2", nil))
check("usableBottom: from usableRect", context.usableBottom({ usableRect = { y = 33, h = 967 }, size = { h = 1080 } }) == 1000)
check("usableBottom: odd rect ignored", context.usableBottom({ usableRect = { y = 0, h = 2000 }, size = { h = 1080 } }) == 1080
    and context.usableBottom({ size = { h = 1080 } }) == 1080)

-- Lists the two halves can't share (the config half can't require widget files): they must stay the same.
local function sameList(a: { string }, b: { string }): boolean
    if #a ~= #b then return false end
    for i, v in a do
        if b[i] ~= v then return false end
    end
    return true
end
local options = require("../config/signpost/options")
local colors = require("../shell/widgets/signpost/colors")
local configStyles = table.clone(options.STYLES)
table.sort(configStyles)
check("styles: same in the config half", sameList(configStyles, colors.STYLE_NAMES))

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: shared")
