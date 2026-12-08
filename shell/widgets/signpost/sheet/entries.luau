--!strict
-- One line on the sheet, after folding repeated shortcuts together (port of TileCue's
-- SheetEntry.swift). Folding goes by action id, so it survives user labels.
--   { kind = "shortcut", row, shifted? }       a shortcut, with its ⇧ variant underneath
--   { kind = "family", name, modifiers, members } "Palette" + W windows, X commands, …
--   { kind = "pair", action, modifiers, next, previous, nextID, previousID } "Next / previous workspace" ✦ ↓ / ↑

local catalog = require("./catalog")

local entries = {}

-- `inactive`: the key only works in the other layout (search.forLayout); the sheet dims it.
type Row = { modifiers: { string }, key: string, action: string, actionID: string, seriesKeys: { string },
    seriesIDs: { string }?, seriesWords: { string }?, inactive: boolean? }

-- A row from shown keys: "Hyper ⇧ R" -> modifiers {"Hyper", "⇧"}, key "R".
function entries.row(keys: string, action: string, actionID: string?): Row
    local tokens: { string } = {}
    for token in string.gmatch(keys, "[^ ]+") do
        table.insert(tokens, token)
    end
    local key = table.remove(tokens) or ""
    return { modifiers = tokens, key = key, action = action, actionID = actionID or "", seriesKeys = { key } }
end

local function base(r: Row): string
    return string.match(r.actionID, "^[^.]*") or r.actionID
end

local function member(r: Row): string?
    return string.match(r.actionID, "^[^.]*%.(.*)$")
end

-- "Hyper ⇧ R" is the ⇧ variant of "Hyper R".
local function isShiftVariant(r: Row, plain: Row): boolean
    if r.key ~= plain.key or table.find(plain.modifiers, "⇧") then return false end
    local want: { [string]: boolean } = { ["⇧"] = true }
    for _, m in plain.modifiers do want[m] = true end
    local have: { [string]: boolean } = {}
    for _, m in r.modifiers do have[m] = true end
    for m in want do
        if not have[m] then return false end
    end
    for m in have do
        if not want[m] then return false end
    end
    return true
end

local function pair(first: Row, second: Row): any?
    for _, match in catalog.pairs do
        local ids = { [first.actionID] = true, [second.actionID] = true }
        if first.actionID ~= second.actionID and ids[match.next] and ids[match.previous] then
            local nx, pv = first, second
            if first.actionID ~= match.next then nx, pv = second, first end
            if table.concat(nx.modifiers, " ") ~= table.concat(pv.modifiers, " ") then return nil end
            local relabelled = nx.action ~= catalog.names[nx.actionID] or pv.action ~= catalog.names[pv.actionID]
            return {
                kind = "pair",
                action = if relabelled then nx.action .. " / " .. pv.action else match.name,
                modifiers = table.concat(nx.modifiers, " "),
                next = nx.key,
                previous = pv.key,
                nextID = nx.actionID,
                previousID = pv.actionID,
                nextInactive = nx.inactive,
                previousInactive = pv.inactive,
                inactive = (nx.inactive and pv.inactive) or nil,
            }
        end
    end
    return nil
end

local function family(name: string, rows: { Row }): any
    -- Modifiers every member shares, in the same position.
    local shared = 0
    local first = rows[1].modifiers
    while shared < #first do
        local ok = true
        for _, r in rows do
            if r.modifiers[shared + 1] ~= first[shared + 1] then ok = false end
        end
        if not ok then break end
        shared += 1
    end
    local prefix = name .. ": "
    local members: { Row } = {}
    local allInactive = true
    for _, r in rows do
        if not r.inactive then allInactive = false end
        local mods = table.move(r.modifiers, shared + 1, #r.modifiers, 1, {})
        local action = if string.sub(r.action, 1, #prefix) == prefix then string.sub(r.action, #prefix + 1) else r.action
        table.insert(members, { modifiers = mods, key = r.key, action = action, actionID = r.actionID,
            seriesKeys = r.seriesKeys, seriesIDs = r.seriesIDs, seriesWords = r.seriesWords, inactive = r.inactive })
    end
    return { kind = "family", name = name, modifiers = table.concat(first, " ", 1, shared), members = members,
        inactive = allInactive or nil }
end

function entries.make(rows: { Row }): { any }
    local out: { any } = {}
    local i = 1
    while rows[i] do
        local current = rows[i]
        local name = catalog.families[base(current)]
        if name and member(current) then
            local stop = i
            while rows[stop + 1] and base(rows[stop + 1]) == base(current) and member(rows[stop + 1]) do
                stop += 1
            end
            if stop > i then
                table.insert(out, family(name, table.move(rows, i, stop, 1, {})))
                i = stop + 1
                continue
            end
        end
        local nx = rows[i + 1]
        local p = nx and pair(current, nx)
        if nx and isShiftVariant(nx, current) then
            table.insert(out, { kind = "shortcut", row = current, shifted = nx })
            i += 2
        elseif nx and p and not (rows[i + 2] and isShiftVariant(rows[i + 2], nx)) then
            table.insert(out, p)
            i += 2
        else
            table.insert(out, { kind = "shortcut", row = current })
            i += 1
        end
    end
    return out
end

return entries
