-- Run: tests/run.sh (or: luau tests/layout-aware.test.luau)
-- Keys that only work in the other layout (niri or dwindle) are dimmed on the sheet.
local catalog = require("../shell/widgets/signpost/sheet/catalog")
local search = require("../shell/widgets/signpost/sheet/search")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

check("layoutOf: niri-only", catalog.layoutOf("centerColumn") == "niri")
check("layoutOf: alignColumn niri-only", catalog.layoutOf("alignColumn.center") == "niri")
check("layoutOf: niri-only with member", catalog.layoutOf("focusColumn.3") == "niri")
check("layoutOf: dwindle-only", catalog.layoutOf("toggleSplit") == "dwindle")
check("layoutOf: dwindle member", catalog.layoutOf("resizeGrow.horizontal") == "dwindle")
check("layoutOf: 0.9 dwindle resize", catalog.layoutOf("resizeInDirection.left") == "dwindle")

-- OmniWM 0.9 actions land on the right cards, with names.
local G = catalog.Group
check("group: undo", catalog.group("undo") == G.windows and catalog.group("redo") == G.windows)
check("group: columns on screen", catalog.group("setVisibleContainers") == G.columns)
check("group: dwindle resizes", catalog.group("resizeInDirection") == G.columns and catalog.group("resizeGrow") == G.columns)
check("group: settings", catalog.group("openSettings") == G.tools)
check("group: alignColumn", catalog.group("alignColumn") == G.columns)
check("group: setCenterFocusedColumn", catalog.group("setCenterFocusedColumn") == G.columns)
check("groupOf: mouse rows", catalog.groupOf("signpost.mouseMove") == G.windows
    and catalog.groupOf("signpost.mouseScroll") == G.navigate and catalog.groupOf("signpost.bring") == G.tools
    and catalog.groupOf("alignColumn.left") == G.columns)
check("layoutOf: wheel scrolls niri only", catalog.layoutOf("signpost.mouseScroll") == "niri"
    and catalog.layoutOf("signpost.mouseMove") == nil)
check("layoutOf: setCenterFocusedColumn shared", catalog.layoutOf("setCenterFocusedColumn.always") == nil)
check("names: 0.9", catalog.names["undo"] ~= nil and catalog.names["setVisibleContainers"] ~= nil
    and catalog.names["resizeInDirection.left"] ~= nil and catalog.names["openSettings"] ~= nil)
check("layoutOf: shared", catalog.layoutOf("focus.left") == nil)
check("layoutOf: empty", catalog.layoutOf("") == nil)

local function group(title: string, ids: { string }): any
    local rows = {}
    for _, id in ids do
        table.insert(rows, { modifiers = { "Hyper" }, key = "X", action = id, actionID = id, seriesKeys = { "X" } })
    end
    return { title = title, rows = rows }
end
local groups = { group("Columns", { "centerColumn", "focus.left" }), group("Dwindle", { "toggleSplit" }) }

local function inactive(gs: { any }): string
    local out = {}
    for _, g in gs do
        for _, r in g.rows do
            if r.inactive then table.insert(out, r.actionID) end
        end
    end
    return table.concat(out, ",")
end

check("dwindle workspace: niri keys dimmed", inactive(search.forLayout(groups, "dwindle")) == "centerColumn",
    inactive(search.forLayout(groups, "dwindle")))
check("niri workspace: dwindle keys dimmed", inactive(search.forLayout(groups, "niri")) == "toggleSplit",
    inactive(search.forLayout(groups, "niri")))
check("unknown layout: nothing dimmed", inactive(search.forLayout(groups, nil)) == "")
check("input untouched", groups[1].rows[1].inactive == nil)
check("same layout twice: same table (cache-friendly)", search.forLayout(groups, nil) == groups)

-- Folded entries keep the mark: a pair or family is dimmed when all its rows are.
local entries = require("../shell/widgets/signpost/sheet/entries")
local function r(id: string, key: string, inactive: boolean?): any
    return { modifiers = { "Hyper" }, key = key, action = id, actionID = id, seriesKeys = { key }, inactive = inactive }
end
local made = entries.make({ r("switchWorkspace.next", "Down", true), r("switchWorkspace.previous", "Up", true) })
check("pair dimmed", #made == 1 and made[1].kind == "pair" and made[1].inactive == true, made[1] and made[1].kind)
made = entries.make({ r("openCommandPalette.windows", "W", true), r("openCommandPalette.commands", "X", true) })
check("family members dimmed", made[1].kind == "family" and made[1].members[1].inactive == true and made[1].inactive == true)

if failures > 0 then
    error(failures .. " failure(s)")
end
print("ok: layout-aware")
