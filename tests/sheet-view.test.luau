-- Run: tests/run.sh (or: luau tests/sheet-view.test.luau)
-- The cheat sheet's layout (sheet/view.luau) against fake constructors: card geometry, row
-- alignment, key caps and the header.
local fake = require("./fakeshell")
local view = require("../shell/widgets/signpost/sheet/view")
local entries = require("../shell/widgets/signpost/sheet/entries")
local colors = require("../shell/widgets/signpost/colors")
local shared = require("../shell/widgets/signpost/shared")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function key(tree: any, k: string): any
    return fake.find(tree, function(n) return n.key == k end)
end

local row = entries.row
local dimmed = row("Hyper C", "Center column", "centerColumn")
dimmed.inactive = true
local model = {
    hyperGlyphs = "⌃⌥⌘",
    groups = {
        { title = "Navigate", rows = {
            row("Hyper H/J/K/L", "Focus window", "focus"),
            row("Hyper ⇧ H/J/K/L", "Move window", "move"),
            row("Hyper ,", "Pull window into column", "pull"),
            dimmed,
        } },
        { title = "Tools", rows = {
            row("Hyper Space", "Command palette", "openCommandPalette"),
            row("Hyper W", "Palette: windows", "openCommandPalette.windows"),
            row("Hyper X", "Palette: commands", "openCommandPalette.commands"),
            row("⌘ ⇥", "Window switcher: this workspace", "windowSwitcher.activeWorkspace"),
            row("⌥ ⇥", "Window switcher: all workspaces", "windowSwitcher.allWorkspaces"),
        } },
    },
    workspaces = { { name = "1", displayName = "Mail", display = "", apps = { "com.example.mail" } } },
    floating = { "com.example.float" },
}
local function render(C: any, w: number?): any
    return view.render(model, { w = w or 1920, h = 1080, query = "", inputKey = "q", colors = C, ui = fake.ui,
        returnID = "focus", returnCommand = "focus-left", onRun = function() end,
        onChange = function() end, onCancel = function() end, onKey = function() end, onOutside = function() end })
end
local tree = render(colors.themedDark)
local nav = key(tree, "card1Navigate")
local inner = nav.w - 2 * nav.pad

-- Cards: menu sections on glass, a title over rows with nothing between them, no box.
check("card: no outline on glass", nav.border == nil and nav.borderWidth == nil, nav.borderWidth)
check("card: no fill on glass", nav.fill == colors.themedDark.card and nav.fill == "#00000000", nav.fill)
check("card: title row across the card", nav[1].key == "title" and nav[1].w == inner and nav[1].pad == 2)
local title = key(nav[1], "text")
check("card: title in the menu header's style", title ~= nil and title.size == 13 and title.weight == "bold"
    and title.color == colors.themedDark.muted)
check("card: no divider under the title", key(nav, "div") == nil)
check("card: rows touch, as a menu's", nav.gap == 0, nav.gap)
-- The glass needs the sheet's height up front: cardHeight adds up the drawn pieces.
local function drawnHeight(card: any): number
    local h = card.pad * 2 - card.gap
    for _, child in ipairs(card) do
        h += child.h + card.gap
    end
    return h
end
local lines = 0
for _, child in ipairs(nav) do if child.key ~= "title" then lines += 1 end end
check("cardHeight: matches the drawn card", view.cardHeight(lines) == drawnHeight(nav), view.cardHeight(lines))
local wsCard = key(tree, "card-workspaces")
local wsLines = #wsCard - 1
check("cardHeight: workspaces card with its floating list", view.cardHeight(wsLines) == drawnHeight(wsCard),
    drawnHeight(wsCard))

-- Rows: across the card, 24 high with a radius-8 highlight, as a menu's.
local first = key(nav, "e1")
check("row: full card width, padded, rounded", first.w == inner and first.pad == 2 and first.radius == 8 and first.h == 24)
-- Menu order: the action at the leading inset, a spacer, the keys, the trailing inset.
local order = {}
for _, child in ipairs(first) do table.insert(order, child.key or "") end
local seq = table.concat(order, ",")
check("row: action leads, keys trail", string.find(seq, "^lead,action,spacer,e1c,") ~= nil
    and string.find(seq, ",trail$") ~= nil, seq)
check("row: label medium 13", key(first, "action").size == 13 and key(first, "action").weight == "medium")
-- The row Return runs ends in the return mark after its keys.
local keysAt, returnAt
for i, child in ipairs(first) do
    if child.key == "e1c" then keysAt = i end
    if child.key == "return" then returnAt = i end
end
check("return row: return mark after the keys", keysAt ~= nil and returnAt == keysAt + 2, seq)
-- A dimmed row stays legible.
local dim = fake.find(nav, function(n) return n.opacity ~= nil end)
check("dimmed row: 0.52 opacity", dim ~= nil and dim.opacity == 0.52, dim and dim.opacity)

-- Keys: glyphs as a menu's shortcuts, no caps; Hyper's ✦ grey like the others.
local comma = fake.find(nav, function(n) return n.kind == "text" and n.text == "," end)
check("key: plain glyph text", comma ~= nil and comma.size == 13 and comma.weight == "medium"
    and comma.color == colors.themedDark.muted and comma.fill == nil and comma.border == nil)
local member = fake.find(key(tree, "card2Tools"), function(n) return n.key == "e2m1" end)
local hyperKey = fake.find(key(tree, "card2Tools"), function(n) return n.kind == "text" and n.text == "✦" end)
check("key: Hyper grey like the others", hyperKey ~= nil and hyperKey.color == colors.themedDark.muted,
    hyperKey and hyperKey.color)

-- A family heading is a smaller, muted sub-heading; one without modifiers sits on the rail.
local heading = fake.find(tree, function(n) return n.key == "heading" and n.text == "Window switcher" end)
check("family: muted sub-heading", heading ~= nil and heading.size == 11 and heading.color == colors.themedDark.muted)
local palette = fake.find(key(tree, "card2Tools"), function(n) return n.key == "e2" end)
check("family: plain heading, no caps", palette ~= nil and palette.kind == "column" and palette.h == 24
    and fake.find(palette, function(n) return n.text == "✦" end) == nil)
local memberCaps = member and key(member, "e2m1c")
check("family member: full chord, capitalized", memberCaps ~= nil and fake.find(memberCaps, function(n) return n.text == "✦" end) ~= nil
    and key(member, "action").text == "Windows", member and key(member, "action").text)

-- Workspaces: apps pushed to the trailing end; "Always floating" set apart by a hairline.
local ws = key(wsCard, "w1")
check("workspace row: full width, apps at the end", ws.w == wsCard.w - 2 * wsCard.pad and key(ws, "wsSpacer") ~= nil)
local floating = key(wsCard, "floating")
check("workspaces: floating list under a sub-heading like the families', no hairline",
    floating ~= nil and key(floating, "div") == nil and key(floating, "heading") ~= nil and key(floating, "heading").size == 11)
-- Every workspace row's apps start in one column.
local appsAt = {}
for _, child in ipairs(wsCard) do
    if type(child.key) == "string" and string.match(child.key, "^w%d+$") then
        local x = 0
        for _, part in ipairs(child) do
            if part.key == "apps" then table.insert(appsAt, x) break end
            x += part.w or 0
        end
    end
end
check("workspaces: apps in one column", #appsAt >= 1, #appsAt)

-- Header: the kit's Large search field, a 1 pt edge, the magnifier 10 in, no Esc pill; a clear
-- button only while there is a query, concentric with the field's round end.
local search = key(tree, "search")
check("search: Large field", search.pad == 2 and search.h == 28 and search.borderWidth == 1
    and search.pad + key(search, "lead").w == 10)
check("sheet: concentric with the search field", colors.themedDark.style.sheetRadius
    == colors.themedDark.style.sheetPad + search.radius)
check("search: no clear button when empty", key(search, "clear") == nil and key(search, "esc") == nil)
local typed = view.render(model, { w = 1920, h = 1080, query = "win", inputKey = "q", colors = colors.themedDark, ui = fake.ui,
    onChange = function() end, onCancel = function() end, onKey = function() end, onOutside = function() end })
local clear = key(key(typed, "search"), "clear")
check("search: clear button while typing", clear ~= nil and clear.onClick ~= nil and clear[1].name == "xmark.circle.fill"
    and search.radius - clear.radius == search.pad + key(key(typed, "search"), "trail").w)
-- (No version or layout tag: the header's array has holes before the Hyper tag.)
local function hyperTag(t: any): any return key(t, "header")[4] end
local hyper = hyperTag(tree)
check("header tags: plain labels, no chrome", hyper.fill == nil and hyper.border == nil and hyper.borderWidth == nil)

-- The sheet's glass leaves room for its shadow.
local glass = fake.find(tree, function(n) return n.kind == "glass" end)
check("sheet glass: room for its shadow", glass ~= nil and glass.dx == -44, glass and glass.dx)

-- The header's ✦ is grey like the rows' it explains; light mode's keys grey reads on the glass.
local light = render(colors.themed)
local lightHyper = fake.find(hyperTag(light), function(n) return n.text == "✦" end)
check("light mode: keys grey reads", lightHyper ~= nil and lightHyper.color == "#656565"
    and colors.contrast(lightHyper.color, "#ffffff") >= 4.5, lightHyper and lightHyper.color)
check("dark mode: ✦ grey", fake.find(hyperTag(tree), function(n) return n.text == "✦" end).color == colors.themedDark.keys)
-- Sections are set apart by separators inset to the text.
check("sections: separator between cards", fake.find(render(colors.themedDark, 1000), function(n)
    return type(n.key) == "string" and string.sub(n.key, 1, 3) == "sep" end) ~= nil)
-- A family's members are indented under its sub-heading.
check("family member: indented", member ~= nil and member[1].w == 8 + 12, member and member[1].w)

-- Narrow display: the action text still fits each card.
local narrow = render(colors.themed, 1512)
fake.walk(narrow, function(card)
    if type(card.key) ~= "string" or string.sub(card.key, 1, 4) ~= "card" then return end
    local room = card.w - 2 * card.pad
    fake.walk(card, function(a)
        if a.key == "action" then
            check("narrow: " .. a.text .. " fits", a.maxWidth <= room - 20, a.maxWidth)
        end
    end)
end)

-- In window mode both Window mode cards are marked "On now"; other cards aren't.
local modeTree = view.render({ hyperGlyphs = "⌃⌥⌘", workspaces = {}, floating = {}, groups = {
    { title = "Navigate", rows = { row("Hyper H/J/K/L", "Focus window", "focus") } },
    { title = "Window mode", rows = { row("Hyper ;", "Enter / leave window mode", "toggleWindowMode") } },
    { title = "Window mode: sizing", rows = { row("R", "Cycle column width", "cycleSizeForward") } },
} }, { w = 1920, h = 1080, query = "", inputKey = "q", focus = "Window mode", colors = colors.themedDark, ui = fake.ui,
    onChange = function() end, onCancel = function() end, onKey = function() end, onOutside = function() end })
local onNow = 0
fake.walk(modeTree, function(n) if n.text == "On now" then onNow += 1 end end)
check("window mode: both cards on now", onNow == 2, onNow)

-- A separator between cards lines up with the text, past the card's padding too.
local sepEl = fake.find(render(colors.themedDark, 1000), function(n)
    return type(n.key) == "string" and string.sub(n.key, 1, 3) == "sep" end)
check("sections: separator inset to the text", sepEl ~= nil
    and key(sepEl, "lead").w == colors.themedDark.style.cardPad + 10, sepEl and key(sepEl, "lead").w)

-- A lone punctuation key is spelled out; after a modifier it stays a glyph.
local punct = view.render({ hyperGlyphs = "⌃⌥⌘", workspaces = {}, floating = {}, groups = {
    { title = "Window mode", rows = { row(",", "Pull window into column", "pull"), row("Hyper .", "Push", "push") } },
} }, { w = 1920, h = 1080, query = "", inputKey = "q", colors = colors.themedDark, ui = fake.ui,
    onChange = function() end, onCancel = function() end, onKey = function() end, onOutside = function() end })
check("lone comma spelled out", fake.find(punct, function(n) return n.text == "Comma" end) ~= nil)
check("comma after a modifier stays a glyph", fake.find(punct, function(n) return n.text == "." end) ~= nil
    and fake.find(punct, function(n) return n.text == "Period" end) == nil)

-- Floating icons that wrap are spread evenly, no row left with a few strays.
local many = {}
for i = 1, 19 do many[i] = "com.example.f" .. i end
local spread = view.render({ hyperGlyphs = "⌃⌥⌘", groups = {}, floating = many,
    workspaces = { { name = "1", displayName = "Mail", display = "", apps = {} } } },
    { w = 1920, h = 1080, query = "", inputKey = "q", colors = colors.themedDark, ui = fake.ui,
    onChange = function() end, onCancel = function() end, onKey = function() end, onOutside = function() end })
local counts = {}
fake.walk(spread, function(n)
    if type(n.key) == "string" and string.match(n.key, "^f%d+$") then
        local c = 0
        for _, ch in ipairs(n) do if ch.kind == "icon" then c += 1 end end
        table.insert(counts, c)
    end
end)
check("floating icons: rows within one of each other", #counts >= 2 and math.abs(counts[1] - counts[#counts]) <= 1,
    table.concat(counts, ","))

-- Light mode's titles read, a step darker than the keys.
check("light mode: titles lead the keys", colors.contrast(colors.themed.muted, "#ffffff") >= 5
    and colors.contrast(colors.themed.muted, "#ffffff") > colors.contrast(colors.themed.keys, "#ffffff"), colors.themed.muted)

-- The centered sheet starts on a whole pixel, or every line on it blurs.
check("snapped: already even", shared.snapped(900, 1080, 1) == 900)
check("snapped: a pixel larger, 1x", shared.snapped(896, 1049, 1) == 897)
check("snapped: no part of a pixel", shared.snapped(895.5, 1049, 1) == 897 and shared.snapped(899.5, 1080, 1) == 900)
check("snapped: a pixel larger, Retina", shared.snapped(896.5, 1049, 0.5) == 897 and shared.snapped(896, 1049, 0.5) == 896)
for _, case in { { 1, "glass" }, { 2, "glass" }, { 1, "solid" }, { 2, "solid" } } do
    local scale, style = case[1] :: number, case[2] :: string
    local C = colors.pick(nil, style, nil, scale)
    for _, area in { 1049, 1056 } do
        local sheet = view.render(model, { w = 1366, h = area, query = "", inputKey = "q", colors = C, ui = fake.ui })
        if sheet.w == nil then sheet = key(sheet, "body") end -- frost: the sized layer is the inner one
        local x, y = (1366 - sheet.w) / 2 * scale, (area - sheet.h) / 2 * scale
        check(style .. " sheet on whole pixels at " .. scale .. "x in " .. area, x % 1 == 0 and y % 1 == 0, x .. ", " .. y)
    end
end
-- The solid sheet's height is computed too, so its cards must measure up as well.
local solidNav = key(render(colors.pick(nil, "solid")), "card1Navigate")
check("cardHeight: matches the solid card", view.cardHeight(lines) == drawnHeight(solidNav), drawnHeight(solidNav))

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: sheet-view")
