-- Run: tests/run.sh (or: luau tests/ignored-props.test.luau)
-- Properties OmniShell ignores: names the element doesn't have, and align, dx and dy on a child of
-- a row, column or box. OmniWM after 0.9.7 reports them with an orange badge. Checked on the cheat
-- sheet and the column map, in every style.
local fake = require("./fakeshell")
local colors = require("../shell/widgets/signpost/colors")
local entries = require("../shell/widgets/signpost/sheet/entries")
local makeRoot = require("../shell/widgets/signpost/root")
local view = require("../shell/widgets/signpost/sheet/view")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

-- The properties each element has, from elementTypes in OmniWM's ShellRender.cpp; of those
-- common to all, the ones Signpost uses. A new one goes here once omniwm.d.luau has it.
local function set(...: string): { [string]: boolean }
    local out = {}
    for _, names in { ... } do
        for name in string.gmatch(names, "%S+") do out[name] = true end
    end
    return out
end
local COMMON = "kind key w h align dx dy grow opacity radius fill border borderWidth shadow shadowRadius shadowOffset "
    .. "material blurRadius saturation decorative animate appear exit hover cursor help scroll onClick focusable focusRing "
    .. "keys onKey onOutsidePress"
local TEXT = "text style font size weight color reserve filled lines maxWidth fontSmoothing"
local PROPS: { [string]: { [string]: boolean } } = {
    row = set(COMMON, "pad gap center"),
    column = set(COMMON, "pad gap center"),
    box = set(COMMON, "pad gap center"),
    stack = set(COMMON, "pad"),
    text = set(COMMON, TEXT),
    input = set(COMMON, TEXT, "placeholder multiline editable wrap maxLength focus onChange onCommit onCancel onFocus"),
    symbol = set(COMMON, "name size weight color"),
    icon = set(COMMON, "app window pid placeholder size weight color"),
    glass = set("kind key w h align dx dy grow pad scale rotate opacity animate appear exit fill blurRadius saturation "
        .. "shadow shadowRadius shadowOffset blend backdrop rim gradient light"),
    shape = set("kind key w h align dx dy radius shape thickness animate rotate follow followRadius hit"),
}
local LINEAR = { row = true, column = true, box = true }

local function ignored(tree: any): string
    local found, seen = {}, {}
    local function report(text: string)
        if not seen[text] then
            seen[text] = true
            table.insert(found, text)
        end
    end
    fake.walk(tree, function(node)
        local props = PROPS[node.kind]
        if not props then
            report("unknown element " .. tostring(node.kind))
            return
        end
        -- pairs, not ipairs: a nil child leaves a hole.
        for name, value in pairs(node) do
            if type(name) == "string" and not props[name] then
                report(name .. " on ui." .. node.kind .. " " .. tostring(node.key))
            elseif type(name) == "number" and LINEAR[node.kind] and type(value) == "table" then
                for _, offset in { "align", "dx", "dy" } do
                    if value[offset] ~= nil then
                        report(offset .. " on ui." .. value.kind .. " " .. tostring(value.key) .. " in ui." .. node.kind)
                    end
                end
            end
        end
    end)
    table.sort(found)
    return table.concat(found, ", ")
end

-- The walker itself.
local ui = fake.ui
check("walker: finds each kind", ignored(ui.stack{ gap = 1, ui.row{ nil :: any, ui.text{ key = "t", dx = 0 } } })
    == "dx on ui.text t in ui.row, gap on ui.stack nil")
check("walker: align in a stack is fine", ignored(ui.stack{ ui.row{ align = "top" } }) == "")

-- The cheat sheet: every kind of row and card, both tags, the row Return runs, wrapped icons.
local row = entries.row
local dimmed = row("Hyper C", "Center column", "centerColumn")
dimmed.inactive = true
local many = {}
for i = 1, 40 do many[i] = "com.example.app" .. i end
local groups = {
    { title = "Navigate", rows = {
        row("Hyper H/J/K/L", "Focus window", "focus"),
        row("Hyper ⇧ H/J/K/L", "Move window", "move"),
        row("Hyper .", "Focus next monitor", "focusMonitorNext"),
        row("Hyper ,", "Focus previous monitor", "focusMonitorPrevious"),
        dimmed,
    } },
    { title = "Tools", rows = {
        row("⌘ ⇥", "Window switcher: this workspace", "windowSwitcher.activeWorkspace"),
        row("⌥ ⇥", "Window switcher: all workspaces", "windowSwitcher.allWorkspaces"),
    } },
    { title = "Window mode", rows = { row("R", "Cycle column width", "cycleSizeForward") } },
}
local full = { hyperGlyphs = "⌃⌥⌘", groups = groups, floating = many, workspaces = {
    { name = "1", displayName = "Mail", display = "Main", apps = { "com.example.mail" } },
    { name = "2", displayName = "", display = "", apps = many },
} }
local none = { hyperGlyphs = "⌃⌥⌘", groups = {}, floating = {}, workspaces = {} }
local function nothing() end

for _, style in colors.STYLE_NAMES do
    for _, appearance in { "light", "dark" } do
        local C = colors.pick(nil, style, appearance)
        local function sheet(model: any, h: number, query: string): any
            return view.render(model, { w = 1920, h = h, query = query, inputKey = "q", colors = C, ui = ui,
                focus = "Window mode", layout = "niri", returnID = "centerColumn", returnCommand = "center-column",
                tag = { text = "Reinstall", symbol = "arrow.clockwise.circle", help = "Run it", accent = "amber" },
                onRun = nothing, onChange = nothing, onCancel = nothing, onKey = nothing, onOutside = nothing })
        end
        local name = "sheet, " .. style .. ", " .. appearance
        local fits, scrolls, empty = sheet(full, 2160, ""), sheet(full, 300, "win"), sheet(none, 1080, "zzz")
        local function has(tree: any, key: string): boolean
            return fake.find(tree, function(n) return n.key == key end) ~= nil
        end
        check(name .. ": scrolls only when short", has(scrolls, "gutter") and not has(fits, "gutter"))
        check(name, ignored(fits) == "", ignored(fits))
        check(name .. ", scrolling", ignored(scrolls) == "", ignored(scrolls))
        check(name .. ", empty", ignored(empty) == "", ignored(empty))
    end

    -- The whole island: the column map, then the sheet's layer.
    local root = makeRoot({ ui = ui, omniwm = fake.omniwm(), json = fake.json })
    local windows = { { id = "a", column = 1 }, { id = "b", column = 2 }, { id = "c", column = 2 } }
    local ctx: any = { state = {}, data = {
        vars = {},
        workspaces = { { id = "1", focused = true } },
        bar = { monitorId = "display:1", workspaces = { { id = "1" } } },
        island = { display = "PHL", size = { w = 1920, h = 1080 }, menuBar = 24, visible = true,
            usableRect = { x = 0, y = 24, w = 1920, h = 990 },
            navigation = { workspace = "1", layout = "niri", focused = "a", windows = windows } },
    } }
    root.trigger(ctx, { name = "style", value = style })
    root.render(ctx)
    ctx.data.island.navigation.focused = "b"
    local map = root.render(ctx)
    check("column map, " .. style .. ": shown", fake.find(map, function(n) return n.key == "columnMap" end) ~= nil)
    check("column map, " .. style, ignored(map) == "", ignored(map))
    root.trigger(ctx, { name = "sheet", value = "open" })
    local open = root.render(ctx)
    check("island, " .. style .. ": sheet shown", fake.find(open, function(n) return n.key == "sheetLayer" end) ~= nil)
    check("island, " .. style, ignored(open) == "", ignored(open))
end

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: ignored-props")
