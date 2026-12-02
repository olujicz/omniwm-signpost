-- Run: tests/run.sh (or: luau tests/sheet-layout.test.luau)
local layout = require("../shell/widgets/signpost/sheet/layout")

local failures = 0
local function check(name: string, cond: boolean, got: any?)
    if not cond then
        failures += 1
        print("FAIL " .. name .. (if got ~= nil then ": " .. tostring(got) else ""))
    end
end

local function heights(sizes: { number }, cols: { number }, n: number): { number }
    local h = table.create(n, 0)
    for i, c in cols do
        h[c] += sizes[i]
    end
    return h
end

local function maxOf(t: { number }): number
    local m = 0
    for _, v in t do
        m = math.max(m, v)
    end
    return m
end

-- The live sheet: Navigate, Windows, Workspaces & monitors, Window mode, Columns, Tools, Workspaces.
local live = { 5, 9, 9, 26, 7, 19, 12 }
local cols = layout.columns(live, 3)
check("every card gets a column", #cols == #live, #cols)
check("tallest column at most 31 rows", maxOf(heights(live, cols, 3)) <= 31, maxOf(heights(live, cols, 3)))
check("first card stays in the first column", cols[1] == 1, cols[1])

-- Columns are numbered by their first card, so reading order holds left to right.
local firstIn = {}
for i, c in cols do
    if not firstIn[c] then firstIn[c] = i end
end
check("column 1 starts before column 2", (firstIn[1] or 99) < (firstIn[2] or 99))
check("column 2 starts before column 3", (firstIn[2] or 99) < (firstIn[3] or 99))

-- Equal cards spread evenly.
local even = layout.columns({ 4, 4, 4, 4, 4, 4 }, 3)
local h = heights({ 4, 4, 4, 4, 4, 4 }, even, 3)
check("equal cards: 8 rows each", h[1] == 8 and h[2] == 8 and h[3] == 8, table.concat(h, ","))

-- Fewer cards than columns, and no cards.
check("one card", layout.columns({ 3 }, 3)[1] == 1)
check("no cards", #layout.columns({}, 3) == 0)
check("one column", table.concat(layout.columns({ 2, 5, 1 }, 1), ",") == "1,1,1")

if failures > 0 then
    error(failures .. " failure(s)")
end
print("ok: sheet-layout")
