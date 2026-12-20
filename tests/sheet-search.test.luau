-- Run: tests/run.sh (or: luau tests/sheet-search.test.luau)
-- Ported from TileCue's SheetModelTests.swift. Apps are bundle ids here
-- (the payload carries ids; the sheet shows icons), so the app names below stand in for ids.
local search = require("../shell/widgets/signpost/sheet/search")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function list(t: { string }): string
    return table.concat(t, "; ")
end

local function hk(pairs: { { string } }): { any }
    local out = {}
    for _, p in pairs do table.insert(out, { id = p[1], binding = p[2] }) end
    return out
end

local function ws(name: string, apps: { string }?, displayName: string?, display: string?): any
    return { name = name, displayName = displayName or "", display = display or "", apps = apps or {} }
end

local function make(data: any, options: any?): any
    data.hyper = data.hyper or "Control+Option+Command"
    data.hotkeys = data.hotkeys or {}
    data.modeKeys = data.modeKeys or {}
    data.switcher = data.switcher or {}
    data.workspaces = data.workspaces or {}
    data.floating = data.floating or {}
    return search.make(data, options or {})
end

-- Keys of every row left after `query`, as shown ("Hyper ⇧ ←→"). The cheat-sheet row is dropped.
local function keys(model: any, query: string): { string }
    local out = {}
    for _, g in search.groups(model, query) do
        for _, r in g.rows do
            if r.actionID ~= "signpost.cheatSheet" then
                local parts = table.clone(r.modifiers)
                table.insert(parts, r.key)
                table.insert(out, table.concat(parts, " "))
            end
        end
    end
    return out
end
local function actions(model: any, query: string): { string }
    local out = {}
    for _, g in search.groups(model, query) do
        for _, r in g.rows do
            if r.actionID ~= "signpost.cheatSheet" then table.insert(out, r.action) end
        end
    end
    return out
end
local function names(list: { any }): string
    local out = {}
    for _, w in list do table.insert(out, w.name) end
    return table.concat(out, ",")
end

local base = {
    hotkeys = hk({ { "focus.left", "Hyper+H" }, { "move.left", "Hyper+Shift+H" } }),
    workspaces = { ws("1", { "Editor" }), ws("2") },
    floating = { "Calculator" },
}
local function baseData(): any
    return { hotkeys = base.hotkeys, workspaces = base.workspaces, floating = base.floating }
end

local m = make(baseData())
check("showsWorkspacesWithAppsAndFloating", names(m.workspaces) == "1" and list(m.floating) == "Calculator" and m.hyperGlyphs == "⌃⌥⌘")

m = make(baseData(), { showFloating = false })
local m2 = make(baseData(), { showFloating = false, showWorkspaces = false })
check("respectsShowWorkspacesAndShowFloating", #m.floating == 0 and #m2.workspaces == 0 and #m2.floating == 0)

m = make({ workspaces = { ws("1") }, floating = { "Calculator" } })
check("floatingShowsWithoutWorkspaceApps", list(m.floating) == "Calculator", list(m.floating))
m = make(baseData(), { showWorkspaces = false })
check("floatingShowsWithWorkspacesOff", #m.workspaces == 0 and list(m.floating) == "Calculator")

m = make(baseData(), { labels = { ["focus.left"] = "Jump to neighboring window" }, hide = { "move.left" } })
check("searchMatchesVisibleLabelsAndGroups: blank", search.groups(m, "  \n") == m.groups)
check("searchMatchesVisibleLabelsAndGroups: folded", list(actions(m, "NAVIGATE Néighbor")) == "Jump to neighboring window", list(actions(m, "NAVIGATE Néighbor")))
check("searchMatchesVisibleLabelsAndGroups: none", #actions(m, "move window") == 0)

m = make({ hotkeys = hk({
    { "switchWorkspace.0", "Hyper+1" }, { "switchWorkspace.1", "Hyper+2" }, { "switchWorkspace.2", "Hyper+3" },
    { "move.left", "Hyper+Shift+Left Arrow" }, { "move.right", "Hyper+Shift+Right Arrow" },
}) })
check("searchFindsIndividualBindingsInsideCollapsedRows: hyper+2", list(keys(m, "hyper+2")) == "Hyper 1–3", list(keys(m, "hyper+2")))
check("searchFindsIndividualBindingsInsideCollapsedRows: glyphs", list(keys(m, "Hyper ⇧←")) == "Hyper ⇧ ←→", list(keys(m, "Hyper ⇧←")))
check("searchFindsIndividualBindingsInsideCollapsedRows: names", list(keys(m, "shift left arrow")) == "Hyper ⇧ ←→", list(keys(m, "shift left arrow")))
check("searchFindsIndividualBindingsInsideCollapsedRows: 1+3", #keys(m, "hyper+1+3") == 0, list(keys(m, "hyper+1+3")))

m = make({ hotkeys = hk({ { "focus.left", "Hyper+H" }, { "move.left", "Control+Shift+J" } }) })
for _, q in { "hy", "hyp", "hype", "hyper" } do
    check("lastSearchTermMatchesKeyNamesByPrefix: " .. q, table.find(keys(m, q), "Hyper H") ~= nil, list(keys(m, q)))
end
check("lastSearchTermMatchesKeyNamesByPrefix: shi", list(keys(m, "shi")) == "⌃ ⇧ J", list(keys(m, "shi")))
check("lastSearchTermMatchesKeyNamesByPrefix: ct", list(keys(m, "ct")) == "⌃ ⇧ J", list(keys(m, "ct")))
check("lastSearchTermMatchesKeyNamesByPrefix: hy j", #keys(m, "hy j") == 0, list(keys(m, "hy j")))
check("lastSearchTermMatchesKeyNamesByPrefix: j", list(keys(m, "j")) == "⌃ ⇧ J", list(keys(m, "j")))

m = make({
    workspaces = { ws("1", { "Editor", "Terminal" }, "Code", "Studio Display"), ws("2", { "Safari" }, "", "main") },
    floating = { "Calculator", "System Settings" },
})
check("searchFiltersWorkspacesAndFloatingApps: all", names(search.workspaces(m, "")) == "1,2")
check("searchFiltersWorkspacesAndFloatingApps: termi", names(search.workspaces(m, "termi")) == "1")
check("searchFiltersWorkspacesAndFloatingApps: studio code", names(search.workspaces(m, "studio code")) == "1")
check("searchFiltersWorkspacesAndFloatingApps: 2", names(search.workspaces(m, "2")) == "2")
check("searchFiltersWorkspacesAndFloatingApps: chord", #search.workspaces(m, "hyper+2") == 0)
check("searchFiltersWorkspacesAndFloatingApps: workspace", names(search.workspaces(m, "workspace")) == "1,2")
check("searchFiltersWorkspacesAndFloatingApps: calc", list(search.floating(m, "calc")) == "Calculator")
check("searchFiltersWorkspacesAndFloatingApps: safari", #search.floating(m, "safari") == 0)
check("searchFiltersWorkspacesAndFloatingApps: workspaces", list(search.floating(m, "workspaces")) == "Calculator; System Settings")

local seriesHotkeys = {}
for i = 0, 9 do table.insert(seriesHotkeys, { "switchWorkspace." .. i, "Hyper+" .. ((i + 1) % 10) }) end
for i = 0, 2 do table.insert(seriesHotkeys, { "moveToWorkspace." .. i, "Control+F" .. (i + 1) }) end
m = make({ hotkeys = hk(seriesHotkeys) })
check("searchFindsKeysOfSeriesThatAreNotRisingNumbers: 5", list(keys(m, "hyper+5")) == "Hyper 1–0", list(keys(m, "hyper+5")))
check("searchFindsKeysOfSeriesThatAreNotRisingNumbers: 0", list(keys(m, "hyper+0")) == "Hyper 1–0", list(keys(m, "hyper+0")))
check("searchFindsKeysOfSeriesThatAreNotRisingNumbers: f2", list(keys(m, "ctrl+f2")) == "⌃ F1–F3", list(keys(m, "ctrl+f2")))

m = make({ hotkeys = hk({ { "switchWorkspace.0", "Hyper+1" }, { "switchWorkspace.1", "Hyper+2" }, { "switchWorkspace.2", "Hyper+3" } }) },
    { hide = { "switchWorkspace.1" } })
check("searchSkipsHiddenMembersOfASeries", #keys(m, "hyper+2") == 0 and #keys(m, "hyper+3") > 0, list(keys(m, "hyper+2")))

m = make({ hotkeys = hk({ { "switchWorkspace.0", "Hyper+2" }, { "moveToWorkspace.0", "Hyper+Shift+2" } }) })
check("chordSearchNeedsEveryModifierNamed: hyper+2", list(keys(m, "hyper+2")) == "Hyper 2", list(keys(m, "hyper+2")))
check("chordSearchNeedsEveryModifierNamed: shift", list(keys(m, "hyper+shift+2")) == "Hyper ⇧ 2", list(keys(m, "hyper+shift+2")))
check("chordSearchNeedsEveryModifierNamed: sh", list(keys(m, "hyper+sh")) == "Hyper ⇧ 2", list(keys(m, "hyper+sh")))
check("chordSearchNeedsEveryModifierNamed: plain", #keys(m, "hyper 2") == 2, list(keys(m, "hyper 2")))

m = make({ hotkeys = hk({ { "resizeColumn.shrink", "Hyper+Minus" }, { "switchWorkspace.0", "Hyper+1" }, { "focus.left", "Control+Option+Command+H" } }) })
check("searchReadsHyphenAsMinus", list(keys(m, "hyper+-")) == "Hyper −", list(keys(m, "hyper+-")))
check("searchReadsHyperGlyphsAsHyper: 1", list(keys(m, "⌃⌥⌘1")) == "Hyper 1", list(keys(m, "⌃⌥⌘1")))
check("searchReadsHyperGlyphsAsHyper: H", list(keys(m, "⌃⌥⌘H")) == "⌃ ⌥ ⌘ H", list(keys(m, "⌃⌥⌘H")))

m = make(baseData())
check("filteredModelKeepsOnlyMatches: blank", search.filter(m, " ") == m)
local f = search.filter(m, "calc")
check("filteredModelKeepsOnlyMatches: calc", #f.groups == 0 and #f.workspaces == 0 and list(f.floating) == "Calculator", #f.groups)
check("filteredModelKeepsOnlyMatches: workspaces", list(search.filter(m, "workspaces").floating) == "Calculator")

check("seriesKeysExpandToSingleKeys", list(search.keysIn("1–3")) == "1; 2; 3" and list(search.keysIn("H/J/K/L")) == "H; J; K; L"
    and list(search.keysIn("←↓↑→")) == "←; ↓; ↑; →" and list(search.keysIn("/")) == "/" and list(search.keysIn("PgUp")) == "PgUp")

-- Ruling (Task 4): folding is ASCII lower-case plus the accents TileCue's tests use.
check("fold", search.fold("ÁÉÍÓÚ áéíóú üñç Néighbor") == "aeiou aeiou unc neighbor", search.fold("ÁÉÍÓÚ áéíóú üñç Néighbor"))
check("fold keeps glyphs", search.fold("⌘⇧ − ✦") == "⌘⇧ − ✦")

-- The sheet's own row and Hyper+I come from the payload (init.luau binds them from the same list).
m = make({ sheetHotkey = "Hyper+Shift+K", hotkeys = hk({ { "signpost.windowState", "Hyper+I" } }) })
local tools = {}
for _, g in m.groups do
    if g.title == "Tools" then
        for _, r in g.rows do table.insert(tools, table.concat(r.modifiers, " ") .. " " .. r.key .. " | " .. r.action) end
    end
end
check("signpost keys on the sheet", list(tools) == "Hyper I | Window state & why; Hyper ⇧ K | This cheat sheet", list(tools))

-- The island has a CPU budget per callback: typing must stay cheap on a real-size sheet.
local big = {}
for i = 0, 9 do table.insert(big, { "switchWorkspace." .. i, "Hyper+" .. ((i + 1) % 10) }) end
for i = 1, 150 do table.insert(big, { "someAction" .. i .. ".thing", "Hyper+Shift+F" .. (i % 12 + 1) }) end
m = make({ hotkeys = hk(big) })
local started = os.clock()
for _, q in { "c", "co", "col", "colu", "colum", "column", "hyper+2", "⌃⌥⌘1", "shift f3", "Néighbor" } do
    search.filter(m, q)
end
local perQuery = (os.clock() - started) / 10
check("search stays fast (" .. string.format("%.1f", perQuery * 1000) .. " ms/query)", perQuery < 0.01)


-- Loose search: letters in order from a word start, only when nothing matches as typed.
local function shown(model: any, query: string): { string }
    local out = {}
    for _, g in search.filter(model, query).groups do
        for _, r in g.rows do
            if r.actionID ~= "signpost.cheatSheet" then table.insert(out, r.action) end
        end
    end
    return out
end
m = make({ hotkeys = hk({ { "alignColumn.center", "Hyper+C" }, { "toggleFocusedWindowFloating", "Hyper+F" },
    { "closeFocusedWindow", "Hyper+W" } }), workspaces = { ws("Chat", { "Slack" }) } })
check("loose: skipped letters", list(shown(m, "cntr")) == "Center column", list(shown(m, "cntr")))
check("loose: across words", list(shown(m, "fl tile")) == "Float / tile window", list(shown(m, "fl tile")))
check("loose: skipped words", list(shown(m, "flwin")) == "Float / tile window", list(shown(m, "flwin")))
check("loose: only after direct matches", list(shown(m, "close")) == "Close window", list(shown(m, "close")))
check("loose: from a word start only", #shown(m, "ntr") == 0, list(shown(m, "ntr")))
check("loose: one letter never", #shown(m, "q") == 0, list(shown(m, "q")))
check("loose: workspaces too", names(search.filter(m, "slck").workspaces) == "Chat", names(search.filter(m, "slck").workspaces))
check("loose: not in direct search", #search.groups(m, "cntr") == 0)

-- Review fixes: folding beyond Latin-1.
check("fold: Latin Extended-A", search.fold("Čet Šđž Łódź") == "cet sdz lodz", search.fold("Čet Šđž Łódź"))
check("fold: Cyrillic and Greek capitals", search.fold("ПОЧТА Ωμέγα") == "почта ωμέγα", search.fold("ПОЧТА Ωμέγα"))
check("fold: glyphs untouched", search.fold("⌘⇧K →") == "⌘⇧k →", search.fold("⌘⇧K →"))
local cz = make({ workspaces = { ws("Čet", { "com.apple.mail" }) } })
check("workspace found without its accent", #search.workspaces(cz, "cet") == 1)
check("workspace found in lower case", #search.workspaces(cz, "čet") == 1)
check("keysIn: non-numeric range as is", list(search.keysIn("F1–F3")) == "F1–F3", list(search.keysIn("F1–F3")))

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: sheet-search")
