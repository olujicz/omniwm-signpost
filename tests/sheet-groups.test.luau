-- Run: tests/run.sh (or: luau tests/sheet-groups.test.luau)
-- Ported from TileCue's GroupBuilderTests.swift and BindingTests.swift.
local groups = require("../shell/widgets/signpost/sheet/groups")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function hotkeys(pairs: { { string } }): { any }
    local out = {}
    for _, p in pairs do
        table.insert(out, { id = p[1], binding = p[2] })
    end
    return out
end

local function keys(row: any): string
    local parts = table.clone(row.modifiers)
    table.insert(parts, row.key)
    return table.concat(parts, " ")
end

local function rows(gs: { any }, title: string): { string }
    for _, g in gs do
        if g.title == title then
            local out = {}
            for _, r in g.rows do
                table.insert(out, keys(r) .. " | " .. r.action)
            end
            return out
        end
    end
    return {}
end

local function same(a: { string }, b: { string }): boolean
    return table.concat(a, "\n") == table.concat(b, "\n")
end

local function show(list: { string }): string
    return "[" .. table.concat(list, "; ") .. "]"
end

local function build(hk: { { string } }, options: any?, mode: { { string } }?): { any }
    return groups.build(hotkeys(hk), hotkeys(mode or {}), options or {}, "Control+Option+Command")
end

-- BindingTests
local mods, key = groups.split("Hyper+Shift+Left Arrow")
check("splitsAndMapsGlyphs", same(mods, { "Hyper", "⇧" }) and key == "←")
-- Brackets show as their glyph, so their cap is a square like "," and ".".
local _, lb = groups.split("Hyper+Left Bracket")
local _, rb = groups.split("Hyper+Right Bracket")
check("split: brackets as glyphs", lb == "[" and rb == "]", lb)
local _, k = groups.split("Hyper+K")
check("unknownNamesPassThrough", k == "K")
check("modifierGlyphsUseMenuOrder", groups.modifierGlyphs("Command+Option+Control") == "⌃⌥⌘"
    and groups.modifierGlyphs("Shift+Control") == "⌃⇧")

-- GroupBuilderTests
local r = rows(build({ { "switchWorkspace.0", "Hyper+1" }, { "switchWorkspace.1", "Hyper+2" }, { "switchWorkspace.2", "Hyper+3" } }), "Workspaces & monitors")
check("collapsesZeroBasedNumberSeries", same(r, { "Hyper 1–3 | Go to workspace 1–3" }), show(r))

r = rows(build({ { "toggleScratchpad.1", "Hyper+S" }, { "toggleScratchpad.2", "Hyper+C" } }), "Windows")
check("seriesWithUnorderedKeysListsEachKey", same(r, { "Hyper S/C | Show scratchpad 1–2" }), show(r))

r = rows(build({ { "focus.up", "Hyper+K" }, { "focus.left", "Hyper+H" }, { "focus.down", "Hyper+J" }, { "focus.right", "Hyper+L" } }), "Navigate")
check("collapsesLetterDirectionsCompactly", same(r, { "Hyper H/J/K/L | Focus window left/down/up/right" }), show(r))

r = rows(build({
    { "move.left", "Hyper+Shift+Left Arrow" }, { "move.down", "Hyper+Shift+Down Arrow" },
    { "move.up", "Hyper+Shift+Up Arrow" }, { "move.right", "Hyper+Shift+Right Arrow" },
}), "Navigate")
check("collapsesArrowDirectionsWithoutSlashes", same(r, { "Hyper ⇧ ←↓↑→ | Move window left/down/up/right" }), show(r))

r = rows(build({ { "focusMonitorPrevious", "Hyper+Shift+Tab" }, { "closeFocusedWindow", "Hyper+Q" }, { "focusMonitorNext", "Hyper+Tab" } }), "Workspaces & monitors")
check("shiftVariantFollowsPlainShortcut", same(r, { "Hyper ⇥ | Next monitor", "Hyper ⇧ ⇥ | Previous monitor" }), show(r))

local gs = build({ { "toggleScratchpad.1", "Hyper+S" }, { "switchWorkspace.next", "Hyper+N" }, { "switchWorkspace.previous", "Hyper+P" } },
    { hide = { "toggleScratchpad", "switchWorkspace.next" } })
check("hidesByBaseAndByFullID", #rows(gs, "Windows") == 0 and same(rows(gs, "Workspaces & monitors"), { "Hyper P | Previous workspace" }))

gs = build({ { "switchWorkspace.next", "Hyper+N" }, { "toggleQuakeTerminal", "Hyper+Grave" } },
    { labels = { ["switchWorkspace.next"] = "Onwards", toggleQuakeTerminal = "Drop-down" } })
check("labelsOverrideFullIDThenBase", same(rows(gs, "Workspaces & monitors"), { "Hyper N | Onwards" })
    and rows(gs, "Tools")[1] == "Hyper ` | Drop-down", show(rows(gs, "Tools")))

gs = build({ { "resizeContainerPrimarySpan.shrink", "Hyper+Minus" }, { "openCommandPalette.applications", "Hyper+A" }, { "windowSwitcher.activeWorkspace", "Command+Tab" } })
local tools = rows(gs, "Tools")
check("namesOmniWM08Actions", same(rows(gs, "Columns & sizing"), { "Hyper − | Column narrower" })
    and tools[1] == "Hyper A | Palette: launcher" and tools[2] == "⌘ ⇥ | Window switcher: this workspace", show(tools))

r = rows(build({ { "doSomethingCool", "Hyper+D" } }), "Tools")
check("unknownActionIsHumanizedIntoTools", r[1] == "Hyper D | Do something cool", show(r))
r = rows(build({ { "fancyNewThing", "Hyper+F" } }), "Tools")
check("Review Focus 5: fancyNewThing", r[1] == "Hyper F | Fancy new thing", show(r))

gs = build({}, { hotkey = "Hyper+Shift+K" })
check("cheatSheetRowIsLastInTools", #gs == 1 and gs[1].title == "Tools" and same(rows(gs, "Tools"), { "Hyper ⇧ K | This cheat sheet" }), show(rows(gs, "Tools")))
gs = build({})
check("cheatSheetRow default Hyper+Slash", same(rows(gs, "Tools"), { "Hyper / | This cheat sheet" }), show(rows(gs, "Tools")))

gs = build({ { "closeFocusedWindow", "Hyper+Q" }, { "focus.left", "Hyper+H" }, { "balanceSizes", "Hyper+B" } })
local titles = {}
for _, g in gs do table.insert(titles, g.title) end
check("groupsFollowFixedOrder", same(titles, { "Navigate", "Columns & sizing", "Windows", "Tools" }), show(titles))

gs = build({ { "toggleWindowMode", "Hyper+Semicolon" }, { "resizeContainerPrimarySpan.shrink", "Hyper+Minus" } }, nil,
    { { "resizeContainerPrimarySpan.shrink", "H" }, { "cycleSizeBackward", "Shift+R" }, { "cycleSizeForward", "R" } })
r = rows(gs, "Window mode")
check("windowModeCardListsModeKeysAndEscape", same(r, {
    "Hyper ; | Enter / leave window mode",
    "Esc | Leave window mode",
}), show(r))
-- Its sizing keys get a card of their own, so neither is too long for the sheet.
check("windowModeSizingCard", same(rows(gs, "Window mode: sizing"), {
    "H | Column narrower",
    "R | Cycle column width",
    "⇧ R | Cycle column width back",
}) and same(rows(gs, "Columns & sizing"), { "Hyper − | Column narrower" }) and gs[#gs].title == "Window mode: sizing",
    show(rows(gs, "Window mode: sizing")))
gs = build({ { "toggleWindowMode", "Hyper+Semicolon" } }, nil,
    { { "focus.left", "H" }, { "toggleWindowFloating", "F" }, { "cycleSizeForward", "R" } })
check("windowModeKeepsMovingAround", #rows(gs, "Window mode") == 4 and #rows(gs, "Window mode: sizing") == 1,
    show(rows(gs, "Window mode")))

gs = build({}, nil, { { "balanceSizes", "B" } })
check("modeKeysHiddenWithoutAWayIntoTheMode", #rows(gs, "Window mode") == 0)

r = rows(build({ { "setWindowMark", "Hyper+U" }, { "removeWindowMark", "Hyper+Shift+U" } }), "Windows")
check("markActionsGoToWindows", same(r, { "Hyper U | Mark window", "Hyper ⇧ U | Remove window mark" }), show(r))

r = rows(build({ { "switchWorkspace.1", "Hyper+2" }, { "switchWorkspace.2", "Hyper+3" } }), "Workspaces & monitors")
check("numbersSeriesFromZeroEvenWhenTheFirstIsMissing", same(r, { "Hyper 2–3 | Go to workspace 2–3" }), show(r))

local five = {}
for i = 0, 4 do table.insert(five, { "switchWorkspace." .. i, "Hyper+" .. (i + 1) }) end
r = rows(build(five, { hide = { "switchWorkspace.2" } }), "Workspaces & monitors")
check("splitsSeriesAtAGap", same(r, { "Hyper 1–2, 4–5 | Go to workspace 1–2, 4–5" }), show(r))

r = rows(build({ { "switchWorkspace.next", "Hyper+Tab" }, { "switchWorkspace.0", "Hyper+1" }, { "switchWorkspace.1", "Hyper+2" } }), "Workspaces & monitors")
check("namedActionDoesNotSwallowANumberSeries", table.find(r, "Hyper 1–2 | Go to workspace 1–2") ~= nil, show(r))

-- seriesKeys: what search matches for a collapsed series.
gs = build({ { "switchWorkspace.0", "Hyper+1" }, { "switchWorkspace.1", "Hyper+2" } })
check("seriesKeys", same(gs[1].rows[1].seriesKeys, { "1", "2" }) and gs[1].rows[1].actionID == "switchWorkspace")

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: sheet-groups")
