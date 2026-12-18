-- Run: tests/run.sh (or: luau tests/sheet-view.test.luau)
-- The cheat sheet's layout (sheet/view.luau) against fake constructors: card geometry, row
-- alignment, key caps and the header.
local fake = require("./fakeshell")
local view = require("../shell/widgets/signpost/sheet/view")
local entries = require("../shell/widgets/signpost/sheet/entries")
local colors = require("../shell/widgets/signpost/colors")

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
        runs = true, returnID = "focus", returnCommand = "focus-left", onRun = function() end,
        onChange = function() end, onCancel = function() end, onKey = function() end, onOutside = function() end })
end
local tree = render(colors.themedDark)
local nav = key(tree, "card1Navigate")
local inner = nav.w - 2 * nav.pad

-- Cards: a title on a hairline, rows close together under it.
check("card: hairline outline on glass", nav.borderWidth == colors.HAIRLINE and nav.border == colors.themedDark.cardBorder,
    nav.borderWidth)
check("card: title row across the card", nav[1].key == "title" and nav[1].w == inner and nav[1].pad == 2)
check("card: hairline divider under the title", nav[2].key == "div" and nav[2].h == colors.HAIRLINE and nav[2].w == inner)
check("card: rows close together", nav.gap == 2, nav.gap)
-- The glass needs the sheet's height up front: cardHeight adds up the drawn pieces.
local function drawnHeight(card: any): number
    local h = card.pad * 2 - card.gap
    for _, child in ipairs(card) do
        h += child.h + card.gap
    end
    return h
end
local lines = 0
for _, child in ipairs(nav) do if child.key ~= "title" and child.key ~= "div" then lines += 1 end end
check("cardHeight: matches the drawn card", view.cardHeight(lines) == drawnHeight(nav), view.cardHeight(lines))
local wsCard = key(tree, "card-workspaces")
local wsLines = #wsCard - 2
check("cardHeight: workspaces card with its floating list", view.cardHeight(wsLines) == drawnHeight(wsCard),
    drawnHeight(wsCard))

-- Rows: across the card, padded round the caps, no stray indent box.
local first = key(nav, "e1")
check("row: full card width, padded, rounded", first.w == inner and first.pad == 2 and first.radius == 6 and first.h == 24)
check("row: no indent box at the top level", key(first, "indent") == nil)
-- Action text starts on one rail down the card.
local slots = {}
fake.walk(nav, function(n) if n.key == "slot" then table.insert(slots, n.w) end end)
check("row: keys in one slot width", #slots >= 3 and slots[1] == slots[2] and slots[2] == slots[3], #slots)
-- The row Return runs ends in the return mark at the card's trailing edge.
local spacerAt, returnAt
for i, child in ipairs(first) do
    if child.key == "spacer" then spacerAt = i end
    if child.key == "return" then returnAt = i end
end
check("return row: spacer before the return mark", spacerAt ~= nil and returnAt == spacerAt + 1 and first[spacerAt].grow == 1)
-- A dimmed row stays legible.
local dim = fake.find(nav, function(n) return n.opacity ~= nil end)
check("dimmed row: 0.52 opacity", dim ~= nil and dim.opacity == 0.52, dim and dim.opacity)

-- Caps: one glyph is a square, longer labels grow; all have a hairline edge.
local comma = fake.find(nav, function(n) return n[1] and n[1].text == "," end)
check("cap: one glyph is square", comma ~= nil and comma.w == 20 and comma.h == 20 and comma.pad == 0)
-- A box puts its child at the start of a fixed frame; a stack centers it.
check("cap: square glyph centered", comma ~= nil and comma.kind == "stack" and comma.align == "center", comma and comma.kind)
local member = fake.find(key(tree, "card2Tools"), function(n) return n.key == "e2m1" end)
local memberSlot = member and key(member, "slot")
check("family member: action on the card's rail", memberSlot ~= nil and memberSlot.w == key(key(key(tree, "card2Tools"), "e1"), "slot").w - 8 - 10,
    memberSlot and memberSlot.w)
local long = fake.find(nav, function(n) return n.kind == "box" and n[1] and n[1].text == "H/J/K/L" end)
check("cap: a longer label grows", long ~= nil and long.w == nil and long.pad == 5)
local plainCap = fake.find(key(tree, "card2Tools"), function(n) return n[1] and n[1].text == "W" end)
check("cap: hairline edge", plainCap ~= nil and plainCap.border == colors.themedDark.capBorder
    and plainCap.borderWidth == colors.HAIRLINE and plainCap[1].style == "rounded")
local hyperCap = fake.find(key(tree, "card2Tools"), function(n) return n[1] and n[1].text == "✦" end)
check("cap: Hyper tinted with the accent", hyperCap ~= nil and hyperCap.fill ~= colors.themedDark.cap
    and string.find(hyperCap.fill, "accent", 1, true) ~= nil, hyperCap and hyperCap.fill)

-- A family heading is a smaller, muted sub-heading; one without modifiers sits on the rail.
local heading = fake.find(tree, function(n) return n.key == "heading" and n.text == "Window switcher" end)
check("family: muted sub-heading", heading ~= nil and heading.size == 11 and heading.color == colors.themedDark.muted)
local palette = fake.find(key(tree, "card2Tools"), function(n) return n.key == "e2" end)
check("family: plain heading, no caps", palette ~= nil and palette.kind == "column" and palette.h == 24
    and fake.find(palette, function(n) return n.text == "✦" end) == nil)
local memberCaps = member and key(member, "slot")
check("family member: full chord, capitalized", memberCaps ~= nil and fake.find(memberCaps, function(n) return n.text == "✦" end) ~= nil
    and key(member, "action").text == "Windows", member and key(member, "action").text)

-- Workspaces: apps pushed to the trailing end; "Always floating" set apart by a hairline.
local ws = key(wsCard, "w1")
check("workspace row: full width, apps at the end", ws.w == wsCard.w - 2 * wsCard.pad and key(ws, "wsSpacer") ~= nil)
local floating = key(wsCard, "floating")
check("workspaces: floating list under a hairline", floating ~= nil and floating[1].key == "div"
    and floating[1].h == colors.HAIRLINE)

-- Header: the search field's Esc capsule is concentric with its round end; tags have hairlines.
local search = key(tree, "search")
check("search: padded 8", search.pad == 8 and search.h == 36 and search.radius - search.pad == key(search, "esc").radius)
-- (No version or layout tag: the header's array has holes before the Hyper tag.)
local function hyperTag(t: any): any return key(t, "header")[4] end
local hyper = hyperTag(tree)
check("header tags: plain labels, no chrome", hyper.fill == nil and hyper.border == nil and hyper.borderWidth == nil)

-- The sheet's glass leaves room for its shadow.
local glass = fake.find(tree, function(n) return n.kind == "glass" end)
check("sheet glass: room for its shadow", glass ~= nil and glass.dx == -36, glass and glass.dx)

-- Light mode: the ✦ and accent titles take a darker ink that reads on light glass.
local light = render(colors.themed)
local lightHyper = fake.find(hyperTag(light), function(n) return n.text == "✦" end)
check("light mode: ✦ in a darker ink", lightHyper ~= nil and string.sub(lightHyper.color, 1, 1) == "#"
    and colors.contrast(lightHyper.color, "#ffffff") >= colors.TEXT_CONTRAST, lightHyper and lightHyper.color)
check("dark mode: ✦ in the accent", fake.find(hyperTag(tree), function(n) return n.text == "✦" end).color == "accent")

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

if failures > 0 then
    error(failures .. " test(s) failed")
end
print("ok: sheet-view")
