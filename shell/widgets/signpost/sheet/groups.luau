--!strict
-- Turns OmniWM hotkeys into the sheet's groups: numbered and directional series collapse
-- into one row. Port of TileCue's GroupBuilder.swift and Binding.swift.

local catalog = require("./catalog")

local groups = {}

export type Hotkey = { id: string, binding: string }
-- `seriesIDs`: the action id behind each of `seriesKeys`, for a row that stands for several
-- (its own actionID is then the series' base, which runs nothing by itself).
export type Row = { modifiers: { string }, key: string, action: string, actionID: string, seriesKeys: { string },
    seriesIDs: { string }?, seriesWords: { string }? }
export type Group = { title: string, rows: { Row } }
export type Options = { hide: { string }?, labels: { [string]: string }?, hotkey: string? }

local GLYPHS: { [string]: string } = {
    Shift = "⇧", Option = "⌥", Command = "⌘", Control = "⌃",
    ["Left Arrow"] = "←", ["Right Arrow"] = "→", ["Up Arrow"] = "↑", ["Down Arrow"] = "↓",
    Grave = "`", Comma = ",", Period = ".", Minus = "−", Equal = "=", Slash = "/",
    Backslash = "\\", Semicolon = ";", Quote = "'", Return = "↩", Tab = "⇥",
    ["Left Bracket"] = "[", ["Right Bracket"] = "]",
    ["Page Up"] = "PgUp", ["Page Down"] = "PgDn", Escape = "Esc", Delete = "⌫",
}
groups.glyphs = GLYPHS

local DIRECTIONS = { "left", "down", "up", "right" }
local DEFAULT_HOTKEY = "Hyper+Slash"

-- "Hyper+Shift+Left Arrow" -> ({"Hyper", "⇧"}, "←")
function groups.split(binding: string): ({ string }, string)
    local parts = string.split(binding, "+")
    local key = table.remove(parts) or binding
    local mods: { string } = {}
    for _, p in parts do
        table.insert(mods, GLYPHS[p] or p)
    end
    return mods, GLYPHS[key] or key
end

-- "Control+Option+Command" -> "⌃⌥⌘", in the order macOS menus use.
function groups.modifierGlyphs(modifiers: string): string
    local present: { [string]: boolean } = {}
    for _, p in string.split(modifiers, "+") do
        present[p] = true
    end
    local out = ""
    for _, name in { "Control", "Option", "Shift", "Command" } do
        if present[name] then out ..= GLYPHS[name] end
    end
    return out
end

local function number(suffix: string): number?
    return if string.match(suffix, "^[0-9]+$") then tonumber(suffix) else nil
end

local function isLetter(key: string): boolean
    return string.match(key, "^[A-Za-z]$") ~= nil
end

type Item = { suffix: string, key: string, id: string }
type Bucket = { base: string, mods: { string }, items: { Item } }

local function buckets(hotkeys: { Hotkey }, hide: { [string]: boolean }): { Bucket }
    local list: { Bucket } = {}
    for _, hotkey in hotkeys do
        local mods, key = groups.split(hotkey.binding)
        local dot = string.find(hotkey.id, ".", 1, true)
        local base = if dot then string.sub(hotkey.id, 1, dot - 1) else hotkey.id
        local suffix = if dot then string.sub(hotkey.id, dot + 1) else ""
        if hide[hotkey.id] or hide[base] then continue end
        local item: Item = { suffix = suffix, key = key, id = hotkey.id }
        local isNumber = number(suffix) ~= nil
        local isDirection = table.find(DIRECTIONS, suffix) ~= nil
        local joined = false
        if isNumber or isDirection then
            -- Join only a series of the same kind: `switchWorkspace.next` must not swallow `.0…8`.
            local modsKey = table.concat(mods, "\0")
            for _, b in list do
                local s = b.items[1].suffix
                if b.base == base and table.concat(b.mods, "\0") == modsKey
                    and (number(s) ~= nil) == isNumber and (table.find(DIRECTIONS, s) ~= nil) == isDirection then
                    table.insert(b.items, item)
                    joined = true
                    break
                end
            end
        end
        if not joined then
            table.insert(list, { base = base, mods = mods, items = { item } })
        end
    end
    -- Stable sort: known bases by priority, then everything else in OmniWM's order.
    local order: { [Bucket]: number } = {}
    local function rank(b: Bucket): number
        return table.find(catalog.priority, b.base) or #catalog.priority + 1
    end
    for i, b in list do
        order[b] = i
    end
    table.sort(list, function(a: Bucket, b: Bucket): boolean
        local ra, rb = rank(a), rank(b)
        if ra ~= rb then return ra < rb end
        return order[a] < order[b]
    end)
    return list
end

-- The numbered items in order of their number, cut where a number is missing.
local function numberedRuns(items: { Item }): { { Item } }
    local sorted = table.clone(items)
    table.sort(sorted, function(a: Item, b: Item): boolean
        return (number(a.suffix) or 0) < (number(b.suffix) or 0)
    end)
    local runs: { { Item } } = {}
    for _, item in sorted do
        local last = runs[#runs]
        local previous = last and last[#last]
        if previous and number(previous.suffix) == (number(item.suffix) or 0) - 1 then
            table.insert(last, item)
        else
            table.insert(runs, { item })
        end
    end
    return runs
end

-- "1–9" or "F1–F3" for a run; letters out of alphabetical order are listed instead ("S/C").
local function runKeys(run: { Item }): string
    local keys: { string } = {}
    for _, item in run do
        table.insert(keys, item.key)
    end
    if #keys == 1 then return keys[1] end
    local allLetters, consecutive = true, true
    for i, key in keys do
        if not isLetter(key) then allLetters = false end
        if i > 1 and string.byte(key) ~= string.byte(keys[i - 1]) + 1 then consecutive = false end
    end
    if allLetters and not consecutive then
        return table.concat(keys, "/")
    end
    return keys[1] .. "–" .. keys[#keys]
end

local function row(bucket: Bucket, labels: { [string]: string }): Row
    local function label(id: string): string?
        return labels[id] or catalog.names[id]
    end
    local first = bucket.items[1]
    local baseName = label(bucket.base) or catalog.humanize(bucket.base)
    local key: string
    local action: string
    local seriesKeys: { string } = {}
    local seriesIDs: { string } = {}
    local seriesWords: { string } = {}
    for _, item in bucket.items do
        table.insert(seriesKeys, item.key)
        table.insert(seriesIDs, item.id)
    end
    if #bucket.items > 1 and number(first.suffix) then
        -- Shown numbers start at 1. Gaps (a hidden or unassigned item) split the range: "1–3, 5–9".
        local offset = 0
        if catalog.zeroBasedSeries[bucket.base] then offset = 1 end
        for _, item in bucket.items do
            if item.suffix == "0" then offset = 1 end
        end
        local runs = numberedRuns(bucket.items)
        seriesKeys, seriesIDs, seriesWords = {}, {}, {}
        local keyParts: { string }, numberParts: { string } = {}, {}
        for _, run in runs do
            for _, item in run do
                table.insert(seriesKeys, item.key)
                table.insert(seriesIDs, item.id)
                table.insert(seriesWords, tostring((number(item.suffix) or 0) + offset))
            end
            table.insert(keyParts, runKeys(run))
            local a = (number(run[1].suffix) or 0) + offset
            local b = (number(run[#run].suffix) or 0) + offset
            table.insert(numberParts, if #run > 1 then string.format("%d–%d", a, b) else string.format("%d", a))
        end
        key = table.concat(keyParts, ", ")
        action = baseName .. " " .. table.concat(numberParts, ", ")
    elseif #bucket.items > 1 and table.find(DIRECTIONS, first.suffix) then
        local sorted = table.clone(bucket.items)
        table.sort(sorted, function(a: Item, b: Item): boolean
            return (table.find(DIRECTIONS, a.suffix) or 5) < (table.find(DIRECTIONS, b.suffix) or 5)
        end)
        seriesKeys, seriesIDs, seriesWords = {}, {}, {}
        local suffixes: { string } = {}
        local compact = true
        for _, item in sorted do
            table.insert(seriesKeys, item.key)
            table.insert(seriesIDs, item.id)
            table.insert(suffixes, item.suffix)
            table.insert(seriesWords, item.suffix)
            if not isLetter(item.key) then compact = false end
        end
        key = table.concat(seriesKeys, if compact then "/" else "")
        action = baseName .. " " .. table.concat(suffixes, "/")
    else
        key = first.key
        local byBase = label(bucket.base)
        action = label(first.id)
            or (byBase and (if first.suffix == "" then byBase else byBase .. " " .. first.suffix))
            or catalog.humanize(first.id)
    end
    return {
        modifiers = bucket.mods,
        key = key,
        action = action,
        actionID = if #bucket.items > 1 then bucket.base else first.id,
        seriesKeys = seriesKeys,
        seriesIDs = if #bucket.items > 1 then seriesIDs else nil,
        seriesWords = if #bucket.items > 1 and #seriesWords == #seriesKeys then seriesWords else nil,
    }
end

local function keysOf(r: Row, withoutShift: boolean): string
    local parts: { string } = {}
    for _, m in r.modifiers do
        if not (withoutShift and m == "⇧") then table.insert(parts, m) end
    end
    table.insert(parts, r.key)
    return table.concat(parts, " ")
end

-- Keep each ⇧ variant directly under its plain shortcut (Hyper Tab, then Hyper ⇧ Tab).
local function shiftVariantsBelowPlain(rows: { Row }): { Row }
    local firstSeen: { [string]: number } = {}
    for i, r in rows do
        local plain = keysOf(r, true)
        if firstSeen[plain] == nil then firstSeen[plain] = i end
    end
    local indexed: { { any } } = {}
    for i, r in rows do
        local shifted = if table.find(r.modifiers, "⇧") or r.key == "⇧" then 1 else 0
        table.insert(indexed, { firstSeen[keysOf(r, true)] or i, shifted, i, r })
    end
    table.sort(indexed, function(a: { any }, b: { any }): boolean
        for j = 1, 3 do
            if a[j] ~= b[j] then return a[j] < b[j] end
        end
        return false
    end)
    local out: { Row } = {}
    for _, e in indexed do
        table.insert(out, e[4])
    end
    return out
end

local function setOf(list: { string }?): { [string]: boolean }
    local s: { [string]: boolean } = {}
    for _, v in list or {} do
        s[v] = true
    end
    return s
end

-- modeKeys: single keys for Window / Prefix mode, shown only while a mode can be entered.
function groups.build(hotkeys: { Hotkey }, modeKeys: { Hotkey }, options: Options): { Group }
    local hide = setOf(options.hide)
    local labels = options.labels or {}
    local grouped: { [string]: { Row } } = {}
    local function add(title: string, r: Row)
        grouped[title] = grouped[title] or {}
        table.insert(grouped[title], r)
    end
    for _, bucket in buckets(hotkeys, hide) do
        add(catalog.groupOf(bucket.items[1].id), row(bucket, labels))
    end
    local canEnterMode = false
    for _, h in hotkeys do
        if h.id == "toggleWindowMode" or h.id == "beginPrefix" then canEnterMode = true end
    end
    if canEnterMode then
        local any = false
        for _, bucket in buckets(modeKeys, hide) do
            -- Sizing keys get a card of their own; the rest stay on the Window mode card.
            local sizes = catalog.group(bucket.base) == catalog.Group.columns
            add(if sizes then catalog.Group.windowModeSizing else catalog.Group.windowMode, row(bucket, labels))
            any = true
        end
        if any then
            add(catalog.Group.windowMode, {
                modifiers = {}, key = "Esc", action = "Leave window mode",
                actionID = catalog.modeEscapeID, seriesKeys = { "Esc" },
            })
        end
    end
    local mods, key = groups.split(options.hotkey or DEFAULT_HOTKEY)
    add(catalog.Group.tools, {
        modifiers = mods, key = key, action = "This cheat sheet",
        actionID = catalog.cheatSheetID, seriesKeys = { key },
    })
    local out: { Group } = {}
    for _, title in catalog.groupOrder do
        local rows = grouped[title]
        if rows then
            table.insert(out, { title = title, rows = shiftVariantsBelowPlain(rows) })
        end
    end
    return out
end

return groups
